output "id" {
  description = "The Azure Resource ID of the authorization rule. Shape: the queue ID with /authorizationRules/{name} appended."
  value       = azurerm_servicebus_queue_authorization_rule.this.id
}

output "name" {
  description = "The authorization rule name."
  value       = azurerm_servicebus_queue_authorization_rule.this.name
}

output "queue_id" {
  description = "The Service Bus queue this rule is scoped to."
  value       = azurerm_servicebus_queue_authorization_rule.this.queue_id
}

# --- Parent coordinates, parsed from the queue ID ----------------------------------------------------------------------
#
# Parsed by segment position rather than by regex, so they are unaffected by the casing of the path segments - the
# provider's ID parser matches those case-insensitively, and a caller who wrote /resourcegroups/ is passing a legal ID.

output "namespace_id" {
  description = "Resource ID of the parent Service Bus namespace, derived from `queue_id`. Useful for wiring a namespace-scoped resource (a disaster-recovery config, a diagnostic setting) alongside this rule without threading the namespace through separately."
  value       = join("/", slice(split("/", var.queue_id), 0, 9))
}

output "namespace_name" {
  description = "Short name of the parent Service Bus namespace, derived from `queue_id`."
  value       = element(split("/", var.queue_id), 8)
}

output "queue_name" {
  description = "Short name of the queue this rule is scoped to, derived from `queue_id`."
  value       = element(split("/", var.queue_id), 10)
}

# --- Permission posture, emitted so a security review reads the grant from state -----------------------------------
#
# This rule reaches only its own queue, which is the point of using it over a namespace-scoped rule. `manage` still
# permits administering that queue, so it is worth asserting false.

output "listen" {
  description = "Whether the rule grants receive access on this queue. Note that receiving from a queue is destructive by default - a consumer removes messages rather than copying them."
  value       = azurerm_servicebus_queue_authorization_rule.this.listen
}

output "send" {
  description = "Whether the rule grants send access on this queue."
  value       = azurerm_servicebus_queue_authorization_rule.this.send
}

output "manage" {
  description = "Whether the rule grants manage access on this queue. Narrower than a namespace-scoped manage grant, but still administrative - worth asserting false in a review."
  value       = azurerm_servicebus_queue_authorization_rule.this.manage
}

output "permissions" {
  description = "The granted rights as a sorted list, e.g. [\"listen\", \"send\"]. Never empty: the provider refuses a rule with no permissions, and this module refuses it offline."
  value = sort(compact([
    azurerm_servicebus_queue_authorization_rule.this.listen ? "listen" : "",
    azurerm_servicebus_queue_authorization_rule.this.manage ? "manage" : "",
    azurerm_servicebus_queue_authorization_rule.this.send ? "send" : "",
  ]))
}

output "grants_namespace_wide_access" {
  description = "Always false for this module. A rule created here reaches ONE queue; the namespace-scoped sibling reaches every queue and topic in the namespace, including entities created after the rule exists. Emitted as a constant so a composition can assert the narrow form was used without inspecting which module produced the rule."
  value       = false
}

# --- Facts that are consequential, invisible in state, and inferable from nothing else -------------------------------

output "geo_dr_replication_wait_uses_the_update_timeout" {
  description = "Always true. After creating, updating OR deleting this rule the provider waits for the parent namespace's geo-disaster-recovery replication to settle, and that wait is bounded by `timeouts.update` in every one of the three cases. Raising `timeouts.create` or `timeouts.delete` does not extend it. Nothing in the plan or the state shows which timeout governs the wait, which is why it is emitted here."
  value       = true
}

output "geo_dr_replication_wait_is_conditional_on_the_namespace" {
  description = "Always true. That replication wait happens only when the parent namespace is on the PREMIUM tier AND has exactly one disaster-recovery config; a Standard or Basic namespace, or a Premium one with none or with more than one config, returns immediately. This module cannot see either condition, so an identical configuration can apply quickly in one environment and slowly in another with no visible difference."
  value       = true
}

output "renaming_reissues_keys" {
  description = "Always true. `name` is force-new, so changing it destroys and recreates the rule with NEW keys and connection strings. Every client still holding the old values fails on its next call. A rename is a credential rotation event, not a cosmetic change."
  value       = true
}

output "has_geo_dr_alias_connection_strings" {
  description = "Whether the alias connection strings came back populated, which is the case only when the parent namespace participates in a geo-disaster-recovery pairing. Emitted as a plain boolean so a composition can branch on it: the alias strings themselves are sensitive, and a comparison against a sensitive value is itself sensitive unless explicitly unwrapped."
  value = nonsensitive(
    azurerm_servicebus_queue_authorization_rule.this.primary_connection_string_alias != null &&
    azurerm_servicebus_queue_authorization_rule.this.primary_connection_string_alias != ""
  )
}

# --- Keys and connection strings - every one is a credential -------------------------------------------------------
#
# The provider marks all six sensitive and so does this module. `sensitive = true` redacts plan output; it does NOT
# encrypt state. Every value below sits in the state file in plaintext whether or not a consumer reads it, so the
# control that actually matters is an encrypted, access-controlled backend - never a local state file in a repository.
# That is also the honest reason to prefer Entra ID over SAS where a client can use it.

output "primary_key" {
  description = "Primary SAS key. Treat as a credential. Present in Terraform state in plaintext; `sensitive` redacts plan output only."
  value       = azurerm_servicebus_queue_authorization_rule.this.primary_key
  sensitive   = true
}

output "secondary_key" {
  description = "Secondary SAS key - the standby half of a rotation pair. Rotate by moving clients to this key, regenerating the primary, then moving back."
  value       = azurerm_servicebus_queue_authorization_rule.this.secondary_key
  sensitive   = true
}

output "primary_connection_string" {
  description = "Primary connection string. Carries the key inline, so it is a credential in full and not merely a locator."
  value       = azurerm_servicebus_queue_authorization_rule.this.primary_connection_string
  sensitive   = true
}

output "secondary_connection_string" {
  description = "Secondary connection string, carrying the secondary key inline."
  value       = azurerm_servicebus_queue_authorization_rule.this.secondary_connection_string
  sensitive   = true
}

# The alias forms are populated only when the namespace participates in a geo-disaster-recovery pairing; they address
# the alias rather than the namespace, so a client using them survives a failover.
output "primary_connection_string_alias" {
  description = "Primary connection string via the geo-DR alias, or empty when the namespace is not paired. A client using this survives a failover; one using the namespace-specific string does not. Check `has_geo_dr_alias_connection_strings` before wiring it."
  value       = azurerm_servicebus_queue_authorization_rule.this.primary_connection_string_alias
  sensitive   = true
}

output "secondary_connection_string_alias" {
  description = "Secondary connection string via the geo-DR alias, or empty when the namespace is not paired."
  value       = azurerm_servicebus_queue_authorization_rule.this.secondary_connection_string_alias
  sensitive   = true
}

output "sas_keys_are_stored_in_terraform_state" {
  description = "Always true. This resource's keys and connection strings are read on every refresh and written to state in plaintext, so anyone who can read the state file holds the credential. Two consequences worth stating: plan access is credential access on this resource, and the meaningful control is the state backend rather than the `sensitive` flag. Where the client supports it, an Entra ID role assignment (Azure Service Bus Data Sender / Data Receiver) removes the secret instead of protecting it."
  value       = true
}
