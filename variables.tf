###############################################################################
# Keystone - azurerm_servicebus_queue_authorization_rule
#
#   A SAS authorization rule scoped to ONE Service Bus queue. It grants some
#   combination of listen / send / manage on that queue and produces the keys
#   and connection strings a client uses to connect.
#
#   Every constraint below mirrors one the provider actually enforces, read
#   from its source. Where the provider enforces nothing, the description says
#   so rather than inventing a check that could reject legal input - a failed
#   validation blocks `terraform destroy` as well as apply, so an over-strict
#   rule can strand a resource somebody already owns.
###############################################################################

variable "name" {
  description = <<-EOT
    Name of the authorization rule. Immutable - changing it forces a new rule, which issues NEW KEYS,
    so every client still using the old rule's connection string stops working at that moment.

    The provider enforces `^[a-zA-Z0-9][-._a-zA-Z0-9]{0,48}([a-zA-Z0-9])?$` as a schema validator, so
    it is applied offline, before any Azure call.

    TWO WAYS THE PROVIDER'S OWN MESSAGE OVERSTATES THAT PATTERN. Its message reads "The name can
    contain only letters, numbers, periods, hyphens and underscores. The name must start and end with
    a letter or number and be less the 50 characters long." Neither of the last two clauses is true of
    the pattern:

      * The trailing alphanumeric group is OPTIONAL, so a name may END in punctuation. `a-`, `x.` and
        `x_` all match and are accepted. Only the FIRST character is required to be alphanumeric.
      * The maximum is 50 characters, not fewer than 50 - one leading character, up to 48 in the
        middle, one optional trailing character.

    This module mirrors the PATTERN, not the message. A validation demanding an alphanumeric final
    character would refuse names the provider accepts, and would then also block destroying any rule
    already carrying one.

    This is a SAS credential holder. Where the client can authenticate with Entra ID and an RBAC role
    (Azure Service Bus Data Sender / Data Receiver), prefer that: it removes the secret rather than
    protecting it better.
  EOT
  type        = string

  validation {
    condition     = can(regex("^[a-zA-Z0-9][-._a-zA-Z0-9]{0,48}([a-zA-Z0-9])?$", var.name))
    error_message = "name must be 1-50 characters of letters, digits, periods, hyphens and underscores, and must START with a letter or digit. It may end with punctuation - the provider's own message says otherwise, but its pattern permits it, so this check follows the pattern."
  }

  validation {
    condition     = !startswith(lower(trimspace(var.name)), "/subscriptions/")
    error_message = "name is the rule's short name, not a Resource ID. A value beginning with \"/subscriptions/\" is the whole rule ID; pass only its last segment."
  }
}

variable "queue_id" {
  description = <<-EOT
    The Resource ID of the Service Bus queue this rule is scoped to. Immutable - changing it forces a
    new rule.

    Shape:
      /subscriptions/{sub}/resourceGroups/{rg}/providers/Microsoft.ServiceBus/namespaces/{ns}/queues/{queue}

    This takes the queue's Resource ID, not its name, so the reference creates a real Terraform
    dependency and ordering is implicit. Wire it from `terraform-azurerm-servicebus-namespace`'s queue
    outputs - a queue is a child of that composite, not a module of its own.

    THE CHECK BELOW IS ANCHORED WITH `$` ON PURPOSE. A queue ID and this rule's own ID share the same
    path prefix, the rule ID merely appending `/authorizationRules/{name}`. An unanchored pattern would
    accept the rule ID here and build a nonsensical nested ID from it.

    Segment names are matched CASE-INSENSITIVELY by the provider's ID parser, so `/resourcegroups/` is
    as legal as `/resourceGroups/`; the check below is case-insensitive for that reason rather than by
    oversight.

    WHAT THE PROVIDER DOES NOT CHECK: the subscription segment is not validated as a GUID. Any
    non-empty value parses. A mistyped subscription therefore reaches Azure and fails there, not here.
  EOT
  type        = string

  validation {
    condition = can(regex(
      "(?i)^/subscriptions/[^/]+/resourceGroups/[^/]+/providers/Microsoft[.]ServiceBus/namespaces/[^/]+/queues/[^/]+$",
    var.queue_id))
    error_message = "queue_id must be a Service Bus QUEUE Resource ID ending at the queue, e.g. \"/subscriptions/<sub>/resourceGroups/<rg>/providers/Microsoft.ServiceBus/namespaces/<ns>/queues/<queue>\". A namespace ID, a topic ID, or this rule's own ID (which appends /authorizationRules/<name>) are all refused."
  }

  validation {
    condition     = startswith(lower(trimspace(var.queue_id)), "/subscriptions/")
    error_message = "queue_id is a full Resource ID, not a queue name. Pass the queue's id output, not its name."
  }
}

###############################################################################
# Permissions - all three default CLOSED
#
#   Note the empty call is REJECTED rather than safe: the provider requires at
#   least one of the three. Secure-by-default here therefore means making the
#   caller name the single permission they need, not defaulting to a broad set.
###############################################################################

variable "listen" {
  description = <<-EOT
    Grant receive access on this queue. Defaults to false.

    Grant this to a consumer. Scoped to one queue, which is the whole advantage over a namespace-wide
    rule: a leaked key reaches this queue and nothing else, including queues created later.

    On a queue, receiving is destructive by default - a consumer holding this permission removes
    messages from the queue rather than copying them, so `listen` on a queue is a stronger grant in
    practice than the same word on a topic.
  EOT
  type        = bool
  default     = false
}

variable "send" {
  description = <<-EOT
    Grant send access on this queue. Defaults to false.

    Grant this to a producer. A producer needs `send` alone; adding `listen` lets the same credential
    drain the queue it is meant only to fill, which is the most common over-grant on this resource.
  EOT
  type        = bool
  default     = false
}

variable "manage" {
  description = <<-EOT
    Grant manage access on this queue. Defaults to false. When true, both `listen` and `send` must
    also be true.

    Manage permits administering the queue itself, including creating, reading and deleting that
    queue's own authorization rules - so a client holding a manage key can mint further credentials
    for itself. It is narrower than a namespace-scoped manage grant, which reaches the whole messaging
    topology, but it is still an administrative credential rather than an application one.

    WHERE EACH CHECK FIRES, WHICH IS NOT THE SAME PLACE.
      * The name and ID patterns above are provider SCHEMA validators - evaluated offline, no
        credentials.
      * The provider's two permission rules live in its CustomizeDiff, which runs inside the provider
        during `terraform plan` and therefore needs provider credentials.
      * The two validations below are module validations, evaluated with no credentials configured.
        They exist to move both refusals offline, not to add a rule the provider lacks.

    The provider's own permission check here refuses exactly what its message describes: it rejects
    `manage` whenever EITHER `listen` or `send` is false. Do not assume that of every family - the
    same-shaped guard is not always as strong as the sentence printed beside it.
  EOT
  type        = bool
  default     = false

  # Both cross-field checks live on this single variable because a validation condition may only
  # reference its own variable - two variables validating each other is rejected as a cycle. The
  # messages therefore name fields the caller may not have been editing.
  validation {
    condition     = var.listen || var.send || var.manage
    error_message = "At least one of listen, send or manage must be true. The provider refuses a rule with no permissions (\"one of the `listen`, `send` or `manage` properties needs to be set\"), and Azure has no concept of a zero-permission SAS rule."
  }

  validation {
    condition     = !var.manage || (var.listen && var.send)
    error_message = "When manage is true, both listen and send must also be true. This mirrors the provider's own rule, which refuses manage whenever either of the other two is false."
  }
}

###############################################################################
# Universal tail
#   This resource supports no tags - confirmed against the provider schema,
#   which declares no tags attribute for it. Tag the parent namespace instead.
###############################################################################

variable "timeouts" {
  type = object({
    create = optional(string)
    read   = optional(string)
    update = optional(string)
    delete = optional(string)
  })
  default     = null
  description = <<-EOT
    Optional per-operation timeouts as Go duration strings such as "30m" or "1h30m". Leave null to
    take the provider defaults: create 30m, read 5m, update 30m, delete 30m.

    RAISING `delete` DOES NOT EXTEND THE SLOWEST PART OF A DESTROY. After deleting the rule the
    provider waits for the parent namespace's geo-disaster-recovery replication to settle, and that
    wait is bounded by the UPDATE timeout - on create, on update and on delete alike. So the knob that
    governs how long an apply or a destroy may wait on a paired namespace is `update`, whatever the
    operation is. Raising `create` or `delete` alone changes nothing about that wait.

    THAT WAIT ONLY HAPPENS UNDER TWO CONDITIONS, neither of which this module can see: the parent
    namespace must be on the PREMIUM tier, and it must have EXACTLY ONE disaster-recovery config. A
    Standard or Basic namespace returns immediately, and so does a Premium namespace with none or with
    more than one. The same configuration can therefore be fast in one environment and slow in another
    for reasons no plan shows.

    Terraform's object-type conversion SILENTLY DISCARDS a key this type does not declare. A
    misspelled key such as `delete_timeout` produces no error and no warning - it is dropped on the
    way in.

    Deleting the rule invalidates its keys immediately, so a teardown is a client-visible event rather
    than a quiet cleanup.
  EOT

  validation {
    condition = var.timeouts == null || alltrue([
      for d in [
        try(var.timeouts.create, null),
        try(var.timeouts.read, null),
        try(var.timeouts.update, null),
        try(var.timeouts.delete, null),
      ] : d == null || can(regex("^[0-9]+([.][0-9]+)?[a-z]+([0-9]+([.][0-9]+)?[a-z]+)*$", d))
    ])
    error_message = "Each timeout must be an unsigned Go duration string built from number+unit pairs using the ASCII units ns, us, ms, s, m or h - for example \"30m\", \"90s\" or \"1h30m\". A bare number (\"30\") or a spelled-out unit (\"30 minutes\") is not a duration."
  }
}
