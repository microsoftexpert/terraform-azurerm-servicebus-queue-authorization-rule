# SCOPE — terraform-azurerm-servicebus-queue-authorization-rule

## Design intent
Declares one SAS authorization rule scoped to a single Service Bus **queue**. The single resource `azurerm_servicebus_queue_authorization_rule` is named `this`. This is the least-privilege shape of a Service Bus SAS rule: a namespace-scoped rule reaches every queue and topic in the namespace including ones created later, whereas this one reaches exactly one queue, so a leaked key has a bounded blast radius. The other thing the module says plainly is that SAS is the weaker of the two access mechanisms — where a client can authenticate with a managed identity and an RBAC role, no key exists to leak or rotate. This module exists for the clients that cannot.

## In scope
- `azurerm_servicebus_queue_authorization_rule` — a single resource named `this`, with its optional `timeouts` block.

## Out of scope / consumed by id
- The Service Bus queue (`queue_id`) — a `for_each` child of `terraform-azurerm-servicebus-namespace`, consumed **by Resource ID**, so the reference creates a real Terraform dependency. The parent namespace is not consumed separately: its ID and name are derived from `queue_id` and emitted.
- **The namespace-scoped rule.** `terraform-azurerm-servicebus-namespace-authorization-rule` covers every entity in the namespace; reach for it only when a client genuinely needs that breadth.
- **Entra ID / RBAC access.** The stronger alternative to SAS — `Azure Service Bus Data Sender` / `Data Receiver` / `Data Owner`, assigned via `terraform-azurerm-role-assignments`. This module does not create role assignments.
- The namespace's built-in `RootManageSharedAccessKey` rule, which the service creates and this module neither manages nor replaces.
- Key rotation. The service maintains a primary/secondary key pair; regenerating a key is a data-plane operation, not a Terraform one.
- Queues, topics and subscriptions — all owned by `terraform-azurerm-servicebus-namespace` as `for_each` children.

## Consumes
| Input | Type | Source module |
|---|---|---|
| `queue_id` | `string` | `terraform-azurerm-servicebus-namespace` (`queue_ids`) |

## 🔑 Required Azure RBAC Roles / Permissions
- `Contributor` on the namespace's resource group, or a custom role covering `Microsoft.ServiceBus/namespaces/queues/authorizationRules/*`.
- `Microsoft.ServiceBus/namespaces/queues/authorizationRules/listKeys/action` to read the keys and connection strings this module emits.

> Note the operational consequence: whoever can apply this configuration can mint a credential for this queue — and if they set `manage`, one that can administer the queue itself. Narrower than the namespace-scoped equivalent, but still worth scoping the role.

## Azure Prerequisites
- An existing Service Bus queue — created by `terraform-azurerm-servicebus-namespace` as one of its `for_each` children.
- A decision about whether SAS is needed at all. If the client can use Entra ID with an RBAC role, that is the stronger option and this module is unnecessary.
- The caller configures the `provider "azurerm" { features {} }` block, auth, and subscription; the module declares none of these.

## Emits
| Output | Description | Kind |
|---|---|---|
| `id` | The Azure Resource ID of the authorization rule | Passthrough |
| `name` | The authorization rule name | Passthrough |
| `queue_id` | The Service Bus queue this rule is scoped to | Passthrough |
| `namespace_id` | Resource ID of the parent Service Bus namespace, derived from `queue_id` | Derived |
| `namespace_name` | Short name of the parent Service Bus namespace, derived from `queue_id` | Derived |
| `queue_name` | Short name of the queue this rule is scoped to, derived from `queue_id` | Derived |
| `listen` | Whether the rule grants receive access on this queue | Passthrough |
| `send` | Whether the rule grants send access on this queue | Passthrough |
| `manage` | Whether the rule grants manage access on this queue | Passthrough |
| `permissions` | The granted rights as a sorted list, e.g | Passthrough |
| `grants_namespace_wide_access` | Always false for this module | Constant |
| `geo_dr_replication_wait_uses_the_update_timeout` | Always true | Constant |
| `geo_dr_replication_wait_is_conditional_on_the_namespace` | Always true | Constant |
| `renaming_reissues_keys` | Always true | Constant |
| `has_geo_dr_alias_connection_strings` | Whether the alias connection strings came back populated, which is the case only when the parent namespace participates in a geo-disaster-recovery pairing | Passthrough |
| `primary_key` | Primary SAS key | Passthrough |
| `secondary_key` | Secondary SAS key - the standby half of a rotation pair | Passthrough |
| `primary_connection_string` | Primary connection string | Passthrough |
| `secondary_connection_string` | Secondary connection string, carrying the secondary key inline | Passthrough |
| `primary_connection_string_alias` | Primary connection string via the geo-DR alias, or empty when the namespace is not paired | Passthrough |
| `secondary_connection_string_alias` | Secondary connection string via the geo-DR alias, or empty when the namespace is not paired | Passthrough |
| `sas_keys_are_stored_in_terraform_state` | Always true | Constant |

> Six of the outputs are credentials and every one is marked `sensitive = true`. They are in Terraform state whether or not a consumer reads them, which is the honest reason to prefer Entra ID where a client can use it.

## Provider gotchas
- `name` and `queue_id` are both force-new. Replacing the rule **issues new keys**, so every client using the old connection string stops working at that moment.
- The `name` validator is **weaker than its own message**: the pattern `^[a-zA-Z0-9][-._a-zA-Z0-9]{0,48}([a-zA-Z0-9])?$` has an optional trailing group, so a name may end in punctuation despite the message saying otherwise, and the true maximum is 50 rather than "less the 50". This module mirrors the pattern, not the message.
- The `queue_id` check is **anchored with `$`**: a namespace ID, a topic ID and this rule's own ID all share the queue ID's prefix. It is also case-insensitive, because the provider's ID parser matches path segments case-insensitively.
- The geo-DR replication wait after create, update **and delete** is bounded by `timeouts.update` in all three cases, and only occurs on a **Premium** namespace with **exactly one** disaster-recovery config.
- All three permission booleans are optional to the provider, so a rule granting **nothing** is accepted. This module rejects that at plan.
- The service requires `listen` and `send` whenever `manage` is true; validated at plan here.
- **`manage` is not "read-write plus"** — it permits administering the queue, not merely reading and writing its messages.
- The scope is exactly this queue and does **not** widen as the namespace grows — which is the advantage over a namespace-scoped rule.
- The `*_connection_string_alias` outputs are empty unless the namespace participates in a geo-DR pairing. A client using the non-alias string does **not** survive a failover.
- Deleting the rule invalidates its keys immediately — a client-visible event.
- This resource type does not support `tags`.
- The provider will not initialize without a caller-side `features {}` block; that belongs to the root module, not here.

## Design decisions
- Per this module suite's single-primary-resource convention, the resource is named `this`.
- Per this suite's secure-by-default convention, **all three permissions default to `false`**, so the empty call grants nothing and the caller must name the access needed. This follows the pattern established by `terraform-azurerm-eventhub-namespace-authorization-rule`.
- Per this suite's fail-at-plan convention, two cross-field checks are enforced: at-least-one-permission, and `manage` requiring `listen` and `send`. **Both live on the `manage` variable** and read the other two one-directionally, because Terraform rejects validations that reference each other — the same trap hit on the Event Hubs authorization rules and on `kusto-script`.
- **The module documents Entra ID as the preferred alternative rather than presenting SAS as neutral.** A SAS key is a bearer credential that lands in Terraform state; an RBAC role assignment is not. Saying so is more useful than silently offering the weaker mechanism.
- **The module exists so a namespace-scoped rule is not the default choice.** A namespace rule silently widens as entities are added; this one cannot, which makes it the right shape for an ordinary messaging client and worth pointing at explicitly.
- `listen`, `send`, and `manage` are **emitted as outputs** so a security review reads the grant from state rather than from configuration, the same reasoning this suite applies to emitting posture elsewhere. `manage` in particular is meant to be asserted false.
- The alias connection strings are emitted with an explicit note that they are empty absent a geo-DR pairing, because an empty credential output otherwise looks like a bug rather than a configuration fact.
- This resource type does not support `tags`, so the universal tail carries `timeouts` only.
- These are this module suite's conventions; all argument facts are confirmed against the live provider schema.
