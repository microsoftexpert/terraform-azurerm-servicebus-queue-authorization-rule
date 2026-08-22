# ☁️ Azure **Service Bus Queue Authorization Rule** Terraform Module

> One SAS authorization rule scoped to a single Service Bus queue (`azurerm_servicebus_queue_authorization_rule`) — the least-privilege shape, with all three permissions closed by default. Targets `hashicorp/azurerm ~> 4.0`.

[![Terraform](https://img.shields.io/badge/Terraform-%3E%3D1.12.0-7B42BC?logo=terraform)](https://developer.hashicorp.com/terraform)
[![Provider](https://img.shields.io/badge/azurerm-~%3E%204.0-0078D4?logo=microsoftazure)](https://registry.terraform.io/providers/hashicorp/azurerm/latest)
[![Module](https://img.shields.io/badge/module-v1.0.0-1F6FEB)](https://github.com/microsoftexpert/terraform-azurerm-servicebus-queue-authorization-rule)
[![Type](https://img.shields.io/badge/type-standalone-8957E5)](https://github.com/microsoftexpert/terraform-azurerm-servicebus-queue-authorization-rule)
[![Resources](https://img.shields.io/badge/1%20resource%20%2F%201%20block-2E7D32)](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/servicebus_queue_authorization_rule)

---

## 🧩 Overview

- 🔑 Declares one SAS authorization rule scoped to a single Service Bus **queue**, as a keystone resource named `this`.
- 🔒 **All three permissions default to `false`**, so the empty call grants nothing and the caller must name the access needed.
- 🎯 **This is the least-privilege shape.** The rule reaches exactly one queue and — unlike a namespace-scoped rule — does **not** widen as the namespace grows.
- 🧭 Still points at the better option first: **Entra ID with an RBAC role** where the client can use it at all, since then no key exists to leak.
- ✅ Mirrors every constraint the provider actually enforces, read from its source: the rule-name pattern, an **anchored** queue-ID pattern, at-least-one-permission, and the `manage`-requires-`listen`-and-`send` rule — the last two on one variable, to avoid Terraform's validation cycle.
- 📤 Emits `listen` / `send` / `manage` so a security review reads the grant from state; `manage` in particular is meant to be asserted false.

> 💡 **Why it matters:** If SAS is unavoidable, this is the shape to reach for. A namespace-scoped rule reaches every queue and topic in the namespace *including ones created later*, so it quietly becomes over-privileged as the namespace grows; this one cannot. What it shares with the wider form is that every key it produces is a bearer credential sitting in Terraform state whether or not anyone reads the output — which is still the argument for Entra ID wherever a client can use it.

## ❤️ Support this project

If this module saves you time, please consider supporting its continued development:

- ⭐ **Star** the repository on GitHub.
- 🤝 Connect on **LinkedIn**: [linkedin.com/in/microsoftexpert](https://linkedin.com/in/microsoftexpert)
- ☕ **Buy me a coffee**: [buymeacoffee.com/microsoftexpert](https://buymeacoffee.com/microsoftexpert)

---

## 🗺️ Where this fits in the family

```mermaid
flowchart LR
  rg["terraform-azurerm-resource-group"]
  kv["terraform-azurerm-key-vault"]
  ra["terraform-azurerm-role-assignments: the Entra ID alternative to SAS"]
  ns["terraform-azurerm-servicebus-namespace: composite, owns queues topics subscriptions rules"]
  nsar["terraform-azurerm-servicebus-namespace-authorization-rule: WHOLE namespace"]
  qar["terraform-azurerm-servicebus-queue-authorization-rule: one queue"]
  tar["terraform-azurerm-servicebus-topic-authorization-rule: one topic"]
  cmk["terraform-azurerm-servicebus-namespace-customer-managed-key: system-assigned identity path"]
  dr["terraform-azurerm-servicebus-namespace-disaster-recovery-config: creates the ALIAS"]
  pe["terraform-azurerm-private-endpoint: private connectivity to the namespace"]
  ns2["a SECOND namespace in another region, Premium and EMPTY"]
  clients["clients: prefer the alias endpoint so a failover needs no reconfiguration"]

  rg -->|"resource_group_name, location"| ns
  kv -->|"key_vault_key_id, BY ID"| cmk
  ns -->|"id, BY ID"| nsar
  ns -->|"id, BY ID"| cmk
  ns -->|"id, BY ID"| pe
  ns -->|"id as primary_namespace_id"| dr
  ns2 -->|"id as partner_namespace_id, updatable"| dr
  ns -->|"queue_ids, BY ID"| qar
  ns -->|"topic_ids, BY ID"| tar
  nsar -->|"id as alias_authorization_rule_id, else ROOT key is used"| dr
  dr -->|"alias connection strings"| clients
  qar -->|"least-privilege connection string"| clients
  tar -->|"least-privilege connection string"| clients
  ra -->|"Data Sender or Data Receiver: no key to leak"| ns

  classDef me fill:#0078D4,stroke:#004578,color:#fff;
  classDef keystone fill:#004578,stroke:#001f3f,color:#fff;
  classDef sib fill:#eef2f7,stroke:#b8c4d0,color:#1b1b1b;
  class ns keystone;
  class nsar,qar,tar,cmk,dr me;
  class rg,kv,ra,ns2,clients,pe sib;
```

## 🧬 What this module builds

```mermaid
flowchart TB
  scope["scope: exactly ONE queue, and it does NOT widen as the namespace grows"]
  why["this is the least-privilege shape: a leaked key reaches one queue and nothing else"]
  entra["prefer Entra ID plus an RBAC role over SAS entirely: no key exists to leak"]
  addr["name and queue_id: both force-new"]
  newkeys["replacing the rule ISSUES NEW KEYS, so every client on the old string breaks"]
  parent["queue_id comes from the namespace module's queue_ids output: the queue is a for_each CHILD, not a module"]
  listen["listen: default FALSE"]
  send["send: default FALSE"]
  manage["manage: default FALSE, and it administers the queue itself"]
  guards["both cross-field checks live on manage: at-least-one, and manage requires listen plus send"]
  this["terraform-azurerm-servicebus-queue-authorization-rule"]
  res["azurerm_servicebus_queue_authorization_rule.this"]
  posture["outputs listen, send, manage so a review reads the grant from state"]
  creds["6 SENSITIVE outputs: primary and secondary key, connection string, and the alias forms"]

  scope -->|"read this first"| this
  why -->|"why prefer it"| scope
  entra -->|"stronger alternative"| this
  addr -->|"identity"| this
  parent -->|"wiring"| addr
  newkeys -->|"cost of replacement"| addr
  listen -->|"closed by default"| this
  send -->|"closed by default"| this
  manage -->|"administrative"| this
  guards -->|"enforced at plan"| manage
  this -->|"creates"| res
  res -->|"emits"| posture
  res -->|"emits"| creds

  classDef me fill:#0078D4,stroke:#004578,color:#fff;
  classDef keystone fill:#004578,stroke:#001f3f,color:#fff;
  classDef sib fill:#eef2f7,stroke:#b8c4d0,color:#1b1b1b;
  class this me;
  class res keystone;
  class scope,why,entra,addr,newkeys,parent,listen,send,manage,guards,posture,creds sib;
```

**Resource inventory**

| Resource | Count | Role |
|---|---|---|
| `azurerm_servicebus_queue_authorization_rule.this` | 1 | The keystone authorization rule, with its optional `timeouts` block. No tags. |

---

## ✅ Provider / Versions

| Requirement | Value |
|---|---|
| Terraform | `>= 1.12.0` |
| `hashicorp/azurerm` | `~> 4.0` |
| Provider block | **None in this module** — the caller configures `provider "azurerm" { features {} }`, auth, and subscription. |

**Schema notes that bite** (verified against the live provider schema):

- `name` and `queue_id` are both **force-new**. Replacing the rule **issues new keys**, so every client using the old connection string stops working at that moment.
- **The provider's `name` validator is weaker than its own error message.** The pattern is `^[a-zA-Z0-9][-._a-zA-Z0-9]{0,48}([a-zA-Z0-9])?$`, whose trailing alphanumeric group is optional — so `a-`, `x.` and `x_` are all accepted, although the message says a name "must start and end with a letter or number". The true maximum is 50 characters, not "less the 50". This module mirrors the **pattern**, because a check written from the message would refuse names the provider accepts — and a failed `validation {}` blocks `terraform destroy` as well as apply.
- **The geo-DR replication wait is bounded by `timeouts.update` on create, update AND delete.** Raising `timeouts.delete` does not extend the slowest part of a destroy. That wait happens only when the parent namespace is **Premium** and has **exactly one** disaster-recovery config; otherwise it returns immediately.
- The provider's permission rules live in its **`CustomizeDiff`**, which runs inside the provider during plan and needs credentials; the module's own `validation {}` blocks move both refusals offline.
- All three permission booleans are optional to the provider, so a rule granting **nothing** is accepted. This module rejects that at plan.
- The service requires `listen` **and** `send` whenever `manage` is true; validated at plan here.
- **`manage` permits creating and deleting queues, topics and subscriptions** — not merely message access.
- The scope is exactly this queue and does **not** widen as the namespace grows — the advantage over a namespace-scoped rule.
- The `*_connection_string_alias` outputs are **empty unless the namespace participates in a geo-DR pairing**. A client using the non-alias string does not survive a failover.
- The queue is addressed **by Resource ID**, so the reference creates a real Terraform dependency (unlike the Event Hubs equivalents, which take names). The module's check on it is **anchored with `$`**, because a namespace ID, a topic ID and this rule's own ID all share the same path prefix.
- Deleting the rule invalidates its keys immediately — a client-visible event.
- This resource type has **no `tags`** surface.

## 🔑 Required Azure RBAC Roles / Permissions

- `Contributor` on the namespace's resource group, or a custom role covering `Microsoft.ServiceBus/namespaces/authorizationRules/*`.
- `Microsoft.ServiceBus/namespaces/authorizationRules/listKeys/action` to read the keys and connection strings this module emits.

> ⚠️ Note the operational consequence: whoever can apply this configuration can mint a credential for this queue — and if they set `manage`, one that can administer the queue itself. Narrower than the namespace-scoped equivalent, but still worth scoping the role.

## Azure Prerequisites

- An existing Service Bus namespace.
- **A decision about whether SAS is needed at all.** If the client can use Entra ID with an RBAC role (`Azure Service Bus Data Sender` / `Data Receiver`), that is the stronger option and this module is unnecessary.
- The caller configures the `provider "azurerm" { features {} }` block, auth, and subscription.

---

## 📁 Module Structure

```text
terraform-azurerm-servicebus-queue-authorization-rule/
├── providers.tf   # required_version >= 1.12.0; azurerm ~> 4.0; no provider block
├── variables.tf   # three permissions closed by default; both guards on `manage`; timeouts tail
├── main.tf        # keystone azurerm_servicebus_queue_authorization_rule.this
├── outputs.tf     # id, name, the permission trio, and 6 sensitive credentials
├── README.md      # this document
├── SCOPE.md       # cross-module contract
├── LICENSE        # MIT
└── .gitignore     # canonical library ignore set
```

## ⚙️ Quick Start

```hcl
provider "azurerm" {
  features {}
}

# A producer that publishes across the namespace.
module "sb_publisher_rule" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-servicebus-queue-authorization-rule.git?ref=v1.0.0"

  name         = "publisher"
  queue_id     = module.sb_namespace.queue_ids["orders"] # BY ID — a real dependency

  send = true
  # listen and manage stay false.
}
```

> 🔒 Nothing is granted unless you type it. And consider whether this client could use Entra ID instead — see example 3.

> ℹ️ The caller owns the provider, its authentication, and the mandatory `features {}` block. This module never declares them.

---

## 🔌 Cross-Module Contract

**Consumes**

| Input | Type | Source module |
|---|---|---|
| `queue_id` | `string` | `terraform-azurerm-servicebus-namespace` (`queue_ids`) |

**Emits**

| Output | Description | Consumed by |
|---|---|---|
| `id` | Rule Resource ID (first) | `terraform-azurerm-servicebus-namespace-disaster-recovery-config` (`alias_authorization_rule_id`), audit inventories |
| `name` | Rule name | operational review |
| `queue_id` | The queue the rule is scoped to | composition wiring |
| `namespace_id` / `namespace_name` / `queue_name` | Parent coordinates parsed from `queue_id` by segment position | wiring a namespace-scoped sibling without threading the namespace through separately |
| `listen` / `send` | Whether receive / send access is granted | governance review |
| `manage` | Whether manage access is granted | **security review — assert false** |
| `primary_key` / `secondary_key` | **Sensitive.** The SAS key pair | client configuration |
| `primary_connection_string` / `secondary_connection_string` | **Sensitive.** Connection strings, key inline | client configuration |
| `primary_connection_string_alias` / `secondary_connection_string_alias` | **Sensitive.** Alias forms, empty unless geo-DR paired | clients that must survive a failover |

---

## 📚 Example Library

The examples take the consuming application's identity as an input, because this module grants access to an
entity and does not build the workload that uses it.

```hcl
variable "app_principal_id" {
  description = "Object ID of the managed identity that will read from or write to the entity."
  type        = string
}
```

<details><summary><strong>1 · A send-only producer</strong></summary>

```hcl
module "sb_publisher_rule" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-servicebus-queue-authorization-rule.git?ref=v1.0.0"

  name         = "publisher"
  queue_id     = module.sb_namespace.queue_ids["orders"]

  send = true
}
```

> 🔒 The narrowest useful rule in Service Bus SAS: send access, on one queue, and nothing else. A leaked key reaches this queue only.

</details>

<details><summary><strong>2 · A listen-only consumer</strong></summary>

```hcl
module "sb_consumer_rule" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-servicebus-queue-authorization-rule.git?ref=v1.0.0"

  name         = "consumer"
  queue_id     = module.sb_namespace.queue_ids["orders"]

  listen = true
}
```

> 💡 A consumer that can drain exactly the queue it was written for. Compare a namespace-wide listen rule, which can drain *every* queue in the namespace — rarely what a single consumer needs.

</details>

<details><summary><strong>3 · The option to reach for first</strong></summary>

```hcl
module "sb_data_sender" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-role-assignments.git?ref=v1.0.0"

  scope = module.sb_namespace.id

  role_assignments = {
    app_sender = {
      role_definition_name = "Azure Service Bus Data Sender"
      principal_id         = var.app_principal_id
    }
  }
}
```

> 🔒 **No key exists to leak, rotate, or land in Terraform state.** Where a client can authenticate with a managed identity, an RBAC role is strictly better than SAS. This module exists for clients that cannot — a device, a third party, or a library with no Entra support — and saying so is more useful than presenting the two as equivalent.

</details>

<details><summary><strong>4 · Where the queue ID comes from</strong></summary>

```hcl
module "sb_namespace" {
  source              = "git::https://github.com/microsoftexpert/terraform-azurerm-servicebus-namespace.git?ref=v1.0.0"
  name                = "sb-orders-prod"
  resource_group_name = "rg-messaging"
  location            = "eastus2"
  queues = {
    orders = {
      name               = "orders"
      max_delivery_count = 10
    }
  }
}
```

```hcl
queue_id = module.sb_namespace.queue_ids["orders"] # BY ID, from the composite's map
```

> ℹ️ There is no `terraform-azurerm-servicebus-queue` module — a queue is a **`for_each` child** of the namespace composite, so its ID arrives from that module's `queue_ids` map rather than from a module of its own. Taking it from the output makes the dependency real, so ordering is implicit and a queue rename surfaces as a plan diff rather than a failed apply.

</details>

<details><summary><strong>5 · A rule granting nothing is rejected</strong></summary>

```hcl
module "sb_rule" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-servicebus-queue-authorization-rule.git?ref=v1.0.0"

  name         = "useless"
  queue_id     = module.sb_namespace.queue_ids["orders"]
  # ❌ no permissions
}
```

```text
Error: Invalid value for variable

  At least one of listen, send, or manage must be true — a rule with no permissions is
  accepted by neither the service nor any useful client.
```

> 💡 The provider treats all three booleans as optional, so a rule granting nothing applies cleanly and produces a connection string that fails on first use. Caught at plan instead.

</details>

<details><summary><strong>6 · `manage` requires `listen` and `send`</strong></summary>

```hcl
manage = true # ❌ on its own
```

```text
Error: Invalid value for variable

  When manage is true, both listen and send must also be true — the service requires it.
```

```hcl
# ✅ The shape the service accepts:
listen = true
send   = true
manage = true
```

> ℹ️ Both checks live on the **`manage`** variable, reading `listen` and `send` one-directionally — Terraform rejects validations that reference each other, so splitting them across the three booleans would create a cycle. The same trap appears on the Event Hubs authorization rules and on `kusto-script`.

</details>

<details><summary><strong>7 · What `manage` actually permits</strong></summary>

```hcl
listen = true
send   = true
manage = true # 🔒 can DELETE queues, topics and subscriptions
```

> 🔒 This is the one to be careful with. `manage` is not "read-write plus a bit" — a holder can create and **destroy the messaging topology** across the whole namespace. Grant it only to tooling that genuinely administers the namespace, and prefer Entra ID with `Azure Service Bus Data Owner` even then. `manage` is emitted as an output so a review can assert it is false.

</details>

<details><summary><strong>8 · Reviewing the grants from state</strong></summary>

```hcl
output "sb_rule_grants" {
  description = "Any manage = true here is a rule that can delete the messaging topology."
  value = {
    for k, m in module.sb_rules : k => {
      listen = m.listen
      send   = m.send
      manage = m.manage
    }
  }
}
```

> 💡 The three booleans are emitted precisely so this table can be built from state rather than by reading configuration — the same reasoning this library applies to emitting posture on the NetApp volume and the Logic Apps assembly.

</details>

<details><summary><strong>9 · The keys are credentials, and they are in state</strong></summary>

```hcl
# All six are marked sensitive = true.
module.sb_publisher_rule.primary_connection_string
module.sb_publisher_rule.primary_key
```

> 🔒 Marking them sensitive keeps them out of console output and CI logs; it does **not** keep them out of Terraform state, where they sit in plaintext. Anyone with read access to the state file holds the credential. That is the honest argument for Entra ID (example 3) rather than a reason to avoid the outputs.

</details>

<details><summary><strong>10 · Rotation uses the key pair, not Terraform</strong></summary>

```text
primary_key    ← in use
secondary_key  ← standby
```

> ℹ️ The service maintains two keys so a client can be moved from one to the other while both are valid. Regenerating a key is a **data-plane** operation (portal, CLI, SDK), not a Terraform one — this module has no "rotate" input, and adding one would misrepresent where the operation lives. What Terraform *can* do is destroy and recreate the rule, which issues an entirely new pair and breaks every client at once.

</details>

<details><summary><strong>11 · The alias outputs are empty unless paired</strong></summary>

```hcl
output "publisher_endpoint" {
  # Empty string unless the namespace is in a geo-DR pairing.
  value     = module.sb_publisher_rule.primary_connection_string_alias
  sensitive = true
}
```

> ℹ️ An empty credential output looks like a bug and is not: the alias forms only populate once the namespace participates in a geo-DR pairing. ⚠️ The corollary matters more — a client wired to the **non-alias** string does **not** survive a failover, so for a paired namespace the alias form is the one to hand out.

</details>

<details><summary><strong>12 · Backing a geo-DR alias with a scoped rule</strong></summary>

```hcl
module "sb_namespace_dr" {
  source              = "git::https://github.com/microsoftexpert/terraform-azurerm-servicebus-namespace.git?ref=v1.0.0"
  name                = "sb-orders-dr"
  resource_group_name = "rg-messaging-dr"
  location            = "westus2"
  sku                 = "Premium"
}

module "sb_dr" {
  source                      = "git::https://github.com/microsoftexpert/terraform-azurerm-servicebus-namespace-disaster-recovery-config.git?ref=v1.0.0"

  name                        = "orders-alias"
  primary_namespace_id        = module.sb_namespace.id
  partner_namespace_id        = module.sb_namespace_dr.id
  alias_authorization_rule_id = module.sb_publisher_rule.id # ← this module's id
}
```

> 🔒 Supply this. Left null, the alias connection strings carry **`RootManageSharedAccessKey`** — a credential that can delete every entity in the namespace. Pointing the alias at a scoped rule instead is the single highest-value use of this module's `id` output.

</details>

<details><summary><strong>13 · Several rules from a keyed map</strong></summary>

```hcl
locals {
  rules = {
    publisher = { listen = false, send = true }
    consumer  = { listen = true, send = false }
  }
}

module "sb_rules" {
  source   = "git::https://github.com/microsoftexpert/terraform-azurerm-servicebus-queue-authorization-rule.git?ref=v1.0.0"
  for_each = local.rules

  name         = each.key
  queue_id     = module.sb_namespace.queue_ids["orders"]

  listen = each.value.listen
  send   = each.value.send
}
```

> 💡 One rule per client role, rather than one shared rule with both permissions — that way revoking a producer does not also revoke every consumer, and a leaked key tells you which client leaked it.

</details>

<details><summary><strong>14 · Renaming or deleting breaks clients</strong></summary>

```hcl
name = "publisher-v2" # forces replacement → NEW KEYS
```

> ⚠️ Both fields are force-new, and replacing the rule issues a fresh key pair — so every client on the old connection string fails at that moment. Deletion is the same event without the replacement. Neither is a quiet change: treat a plan that replaces an authorization rule as a coordinated client rollout.

</details>

<details><summary><strong>15 · 🏗️ End-to-end composition</strong></summary>

```hcl
provider "azurerm" {
  features {}
}

# 1 · The resource group.
module "sb_rg" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-resource-group.git?ref=v1.0.0"

  name     = "rg-messaging-eastus2"
  location = "eastus2"
}

# 2 · The namespace, with its queues. Premium so geo-DR is available later.
module "sb_namespace" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-servicebus-namespace.git?ref=v1.0.0"

  name                = "sbns-orders-eastus2"
  resource_group_name = module.sb_rg.name
  location            = module.sb_rg.location
  sku                 = "Premium"

  queues = {
    orders = {
      name               = "orders"
      max_delivery_count = 10
    }
  }
}

# 3 · The PREFERRED path for anything that can use it: Entra ID, no key at all.
module "sb_app_sender" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-role-assignments.git?ref=v1.0.0"

  scope = module.sb_namespace.id

  role_assignments = {
    app_sender = {
      role_definition_name = "Azure Service Bus Data Sender"
      principal_id         = var.app_principal_id
    }
  }
}

# 4 · SAS for the client that cannot use Entra ID — scoped to ONE queue, not the namespace.
module "orders_queue_rule" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-servicebus-queue-authorization-rule.git?ref=v1.0.0"

  name     = "partner-feed"
  queue_id = module.sb_namespace.queue_ids["orders"]

  send = true
}

# 5 · A namespace-scoped rule — this module — used where it is genuinely warranted:
#     backing the geo-DR alias in step 6 with something other than the root manage key.
module "sb_alias_rule" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-servicebus-queue-authorization-rule.git?ref=v1.0.0"

  name         = "alias-endpoint"
  queue_id     = module.sb_namespace.queue_ids["orders"]

  listen = true
  send   = true
  # manage stays FALSE — the alias needs message access, not the power to delete queues.
}

# 6 · The pairing. Without step 5's id, these alias strings would carry the ROOT manage key.
module "sb_dr" {
  source                      = "git::https://github.com/microsoftexpert/terraform-azurerm-servicebus-namespace-disaster-recovery-config.git?ref=v1.0.0"

  name                        = "orders-alias"
  primary_namespace_id        = module.sb_namespace.id
  partner_namespace_id        = module.sb_namespace_dr.id
  alias_authorization_rule_id = module.sb_alias_rule.id
}

output "messaging_access_review" {
  description = "Every SAS grant in one place. manage should be false throughout."
  value = {
    alias_rule = {
      listen = module.sb_alias_rule.listen
      send   = module.sb_alias_rule.send
      manage = module.sb_alias_rule.manage # expect false
    }
    alias_uses_root_key = module.sb_dr.uses_root_manage_key # expect false
  }
}
```

> 💡 The ordering here is an argument, not just wiring. Step 3 is the preferred mechanism and needs no key; step 4 uses SAS but bounds it to one queue; and step 5 is the *only* place a namespace-scoped rule is genuinely warranted — giving the geo-DR alias a scoped credential instead of the root manage key. `manage` is false throughout, and both review outputs are expected false. Output names on sibling modules are illustrative; match them to the versions you pin.

</details>

---

## 📥 Inputs

**Required (both force-new):** `name`, `queue_id`.

**Permissions — all default `false`, at least one required:** `listen`, `send`, `manage`.

**Universal tail:** `timeouts`. This resource type does not support `tags`.

<details><summary><strong>Full object() schemas</strong></summary>

```hcl
variable "name" {
  # force-new. Replacing the rule ISSUES NEW KEYS, so every client on the old connection
  # string stops working at that moment.
  type = string
}

variable "queue_id" {
  # force-new. The QUEUE's Resource ID — so the reference creates a real Terraform
  # dependency (unlike the Event Hubs equivalents, which take names).
  #
  # Validated against an ANCHORED pattern ending at /queues/<name>. A namespace ID, a
  # topic ID and this rule's own ID all share the same prefix, so an unanchored check
  # would accept them. The pattern is case-insensitive because the provider's own ID
  # parser matches path segments case-insensitively.
  type = string
}

variable "listen" {
  # Receive access on THIS QUEUE only. Does not widen as the namespace grows.
  type    = bool
  default = false
}

variable "send" {
  # Send access on THIS QUEUE only.
  type    = bool
  default = false
}

variable "manage" {
  # 🔒 Manage administers the QUEUE itself, not merely its messages. Narrower than a
  #    namespace-scoped manage grant, but still more than a messaging client needs.
  #
  # BOTH cross-field checks live HERE, reading listen/send one-directionally, because
  # Terraform rejects validations that reference each other:
  #   - at least one of listen / send / manage must be true (the provider accepts none)
  #   - when manage is true, listen and send must also be true (the service requires it)
  type    = bool
  default = false
}

variable "timeouts" {
  # ⚠️ Deleting the rule invalidates its keys immediately — a client-visible event.
  type    = object({ create = optional(string), read = optional(string), update = optional(string), delete = optional(string) })
  default = null
}
```

</details>

## 🧾 Outputs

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

> Six outputs are credentials and all are marked sensitive. They are in Terraform state whether or not a consumer reads them.

## 🧠 Architecture Notes

- **The bounded scope is the reason to choose this module.** A namespace-scoped rule reaches every queue and topic *including ones created later*, so it becomes over-privileged as the namespace grows without anyone editing it. This rule cannot: it reaches one queue, permanently. That makes it the right default for an ordinary messaging client, and the namespace-scoped form the exception rather than the starting point.
- **`manage` is still the field to be careful with**, though its reach is bounded here: it administers this queue rather than the whole messaging topology. It defaults to `false` and is emitted as an output so a review can assert it stays false — an ordinary messaging client has no use for it.
- **The module argues for Entra ID rather than presenting SAS as neutral.** A SAS key is a bearer credential that lands in Terraform state; an RBAC role assignment is not. Where a client can authenticate with a managed identity, the role is strictly better — and a module that quietly offers only the weaker mechanism is doing its reader a disservice.
- **Both cross-field validations live on `manage`.** Terraform rejects validations that reference each other, so a matching check on `listen` or `send` would create a cycle — the same trap already hit on the Event Hubs authorization rules and `kusto-script`. Consolidating them on one variable is the established fix in this library.
- **All three permissions default closed**, following `terraform-azurerm-eventhub-namespace-authorization-rule`. The empty call grants nothing, so access is always something a caller typed.
- **Sensitive marking is not confidentiality.** It keeps keys out of console output and CI logs; the values still sit in plaintext in state. Saying so is more useful than implying the outputs are safe.
- **Rotation is a data-plane operation.** The service maintains a primary/secondary pair so a client can be migrated between them; regenerating a key happens outside Terraform. This module deliberately has no "rotate" input, because adding one would misrepresent where the operation lives.
- **The namespace is consumed by Resource ID**, unlike the Event Hubs equivalents which take names — so ordering is implicit here and a rename surfaces as a plan diff rather than a run-time failure.
- **The alias outputs are empty absent a geo-DR pairing**, which is documented because an empty credential output otherwise reads as a defect. The consequential half is that a client on the non-alias string does not survive a failover.
- **`features {}` dependence.** The module carries no `provider {}` block. If it appears not to initialize in isolation, the cause is a missing caller-side `provider "azurerm" { features {} }`.

## 🧱 Design Principles

| Concern | Secure default (empty call) | Opt-out (caller must type it) |
|---|---|---|
| Access granted | nothing — all three permissions `false` | set `listen` / `send` |
| Topology destruction | `manage = false` | set `manage = true` (needs listen + send; visible in an output) |
| Empty rule | at-least-one enforced at plan | — (no opt-out) |
| Manage pairing | `listen` + `send` required with `manage` | — (no opt-out; the service requires it) |
| Grant visibility | `listen` / `send` / `manage` emitted | — (no opt-out) |
| Scope | bounded to one queue by construction | — (use the namespace-scoped module for wider access) |
| Mechanism | documented: prefer Entra ID + RBAC over SAS | use SAS |
| Credential handling | all six credential outputs `sensitive = true` | — (no opt-out) |

## 🚀 Runbook

```powershell
terraform init -backend=false
terraform validate
terraform fmt -check
```

- Pin the module with `?ref=v1.0.0` — never a branch.
- This library is **plan-only** during authoring; a human runs `terraform plan` / `apply` from CI against real credentials.
- Before applying: confirm the client genuinely cannot use Entra ID with an RBAC role, which needs no key at all.
- **Treat a plan that replaces this rule as a coordinated client rollout** — new keys are issued and every client on the old string breaks.
- For a geo-DR paired namespace, hand clients the **alias** connection string, not the namespace-specific one.

## 🧪 Testing

- `terraform validate` proves the configuration is internally consistent and type-correct against the pinned provider schema. The module carries **seven** `validation {}` blocks — the rule-name pattern and a not-a-Resource-ID check on `name`, an anchored pattern and a shape check on `queue_id`, at-least-one-permission, `manage` requiring `listen` and `send`, and a Go-duration check on `timeouts`. Through a **module call** they are evaluated at `plan`; what matters is that none of them needs credentials.
- `terraform fmt -check` enforces canonical formatting.
- Neither command calls Azure. Only `terraform plan` (run by a human, from CI) exercises the ARM API — the module ships without any cloud apply.
- **What only apply exercises:** whether the namespace exists, and whether the deploying identity may list keys.
- **What nothing exercises:** whether the grant is *appropriate* — whether this client needed namespace scope rather than one queue, and whether it needed SAS rather than an RBAC role. Those are review questions, which is why the permission booleans are emitted as outputs rather than left implicit in configuration.

## 💬 Example Output

```text
Apply complete! Resources: 1 added, 0 changed, 0 destroyed.

Outputs:

id                                = "/subscriptions/xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx/resourceGroups/rg-messaging-eastus2/providers/Microsoft.ServiceBus/namespaces/sbns-orders-eastus2/authorizationRules/alias-endpoint"
name                              = "alias-endpoint"
namespace_id                      = "/subscriptions/xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx/resourceGroups/rg-messaging-eastus2/providers/Microsoft.ServiceBus/namespaces/sbns-orders-eastus2"
listen                            = true
send                              = true
manage                            = false
primary_key                       = (sensitive value)
secondary_key                     = (sensitive value)
primary_connection_string         = (sensitive value)
secondary_connection_string       = (sensitive value)
primary_connection_string_alias   = (sensitive value)
secondary_connection_string_alias = (sensitive value)
```

## 🔍 Troubleshooting

| Symptom | Cause | Fix |
|---|---|---|
| `Provider configuration not present` / `features` error | No caller-side `provider "azurerm" { features {} }`. | Add the provider block with `features {}` in the root module. |
| Plan error: `At least one of listen, send, or manage` | No permissions set. The provider would have accepted it. | Grant the access the client needs. |
| Plan error: `When manage is true, both listen and send` | `manage` alone. | Set all three, or drop `manage`. |
| Every client fails at once after an apply | The rule was replaced, issuing new keys. | Expected — roll the new connection string out to clients. |
| A client can read a different queue | Not through this rule — it is scoped to one queue. Look for a namespace-scoped rule granting the same client wider access. | Audit the namespace-scoped rules; prefer per-queue rules. |
| The queue was altered unexpectedly | A `manage` key on this queue permits administering it. | Check the `manage` output; re-scope to listen/send only. |
| The alias connection string output is empty | The namespace is not in a geo-DR pairing. | Expected; use the non-alias string, or create the pairing. |
| Clients broke during a failover | They were wired to the namespace-specific string, not the alias. | Re-point them at the alias connection string. |
| Keys visible in the state file | Sensitive marking hides console output, not state. | Restrict state access; prefer Entra ID where the client allows it. |
| Apply fails listing keys | The deploying identity lacks `authorizationRules/listKeys/action`. | Grant it, or drop the credential outputs from your composition. |
| Need to rotate a key | Rotation is a data-plane operation. | Regenerate via portal/CLI/SDK and migrate clients across the key pair. |

## 🔗 Related Docs

- [azurerm provider — `azurerm_servicebus_queue_authorization_rule`](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/servicebus_queue_authorization_rule)
- [Service Bus authentication and authorization](https://learn.microsoft.com/azure/service-bus-messaging/service-bus-authentication-and-authorization)
- [Authenticate with shared access signatures](https://learn.microsoft.com/azure/service-bus-messaging/service-bus-sas)
- [Authenticate with Microsoft Entra ID and Azure RBAC](https://learn.microsoft.com/azure/service-bus-messaging/authenticate-application)
- [Service Bus geo-disaster recovery](https://learn.microsoft.com/azure/service-bus-messaging/service-bus-geo-dr)
- Sibling modules: `terraform-azurerm-servicebus-namespace`, `terraform-azurerm-servicebus-queue-authorization-rule`, `terraform-azurerm-servicebus-topic-authorization-rule`, `terraform-azurerm-servicebus-namespace-disaster-recovery-config`, `terraform-azurerm-servicebus-namespace-customer-managed-key`, `terraform-azurerm-role-assignments`.
- This module's `SCOPE.md`.

---

> 💙 *"Infrastructure as Code should be standardized, consistent, and secure."*
