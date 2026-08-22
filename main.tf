# A SAS authorization rule scoped to a SINGLE queue — the least-privilege alternative to a namespace-wide rule, which
# would reach every entity in the namespace. Prefer this shape wherever a client only needs one queue, and prefer Entra
# ID with an RBAC role over SAS wherever the client can manage it.
#
# All three permissions default to false at the variable, so an empty call grants nothing.
resource "azurerm_servicebus_queue_authorization_rule" "this" {
  name     = var.name
  queue_id = var.queue_id

  listen = var.listen
  send   = var.send

  # Permits managing the queue itself, not just its messages. Requires listen + send, checked at plan.
  manage = var.manage

  dynamic "timeouts" {
    for_each = var.timeouts != null ? [var.timeouts] : []
    content {
      create = try(timeouts.value.create, null)
      read   = try(timeouts.value.read, null)
      update = try(timeouts.value.update, null)
      delete = try(timeouts.value.delete, null)
    }
  }
}
