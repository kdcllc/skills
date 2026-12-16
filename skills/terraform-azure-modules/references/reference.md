# Azure Terraform module reference

Companion to [SKILL.md](../SKILL.md). Read this file when you need a resource type's abbreviation or Azure rule, or a file template.

Names are **not** assembled in library modules. The calling stack renders every name with `modules/naming` from the client's `convention.json`; a module declares `name` as a required, validated input. The naming contract — token vocabulary, convention schema, intake — is [../terraform-azure/references/naming.md](../../terraform-azure/references/naming.md). Under the pack default convention a key vault is `kv-acme-webapp-dev` and a storage account `stacmewebappdev`; under a client convention it is whatever the intake recorded.

**Superseded (do not emit):** `"kv-${var.organization_name}-${var.resource}-${var.environment}"`, `join("-", compact([...]))`, `name_segment`, and `kv-${environment}-${resource}`. A module carrying any of these predates the naming module; convert it with the opt-in step in `terraform-azure-upgrade`.

## Azure resource types

Generated from the naming module's `rules.json` — the single machine-readable copy of abbreviations and Azure rules in this pack. Type keys are what a stack writes after `module.naming.names.`; the abbreviation is the Cloud Adoption Framework default a client may override in `convention.json`. Maintainers regenerate with `python3 scripts/terraform-azure/render-rules-table.py --write skills/terraform-azure-modules/references/reference.md`; CI fails on drift.

For a type missing here, search Microsoft Learn (*Naming rules and restrictions for Azure resources*, *Abbreviation recommendations for Azure resources*) and add the entry to `rules.json` in the pack with the same shape.

<!-- rules-table:begin -->
| Type key | Azure type | Abbr | Scope | Length | Rule |
| --- | --- | --- | --- | --- | --- |
| `resource_group` | `Microsoft.Resources/resourceGroups` | `rg` | subscription | 1-90 | alnum, hyphen, underscore, period, paren |
| `user_assigned_identity` | `Microsoft.ManagedIdentity/userAssignedIdentities` | `id` | resource-group | 3-128 | alnum, hyphen, underscore |
| `log_analytics_workspace` | `Microsoft.OperationalInsights/workspaces` | `log` | resource-group | 4-63 | alnum, hyphen |
| `application_insights` | `Microsoft.Insights/components` | `appi` | resource-group | 1-260 | alnum, hyphen, underscore, period |
| `monitor_action_group` | `Microsoft.Insights/actionGroups` | `ag` | resource-group | 1-260 | alnum, hyphen, underscore, period |
| `automation_account` | `Microsoft.Automation/automationAccounts` | `aa` | resource-group | 6-50 | alnum, hyphen |
| `recovery_services_vault` | `Microsoft.RecoveryServices/vaults` | `rsv` | resource-group | 2-50 | alnum, hyphen |
| `backup_vault` | `Microsoft.DataProtection/backupVaults` | `bvault` | resource-group | 2-50 | alnum, hyphen |
| `grafana` | `Microsoft.Dashboard/grafana` | `amg` | global | 2-23 | alnum, hyphen * |
| `purview_account` | `Microsoft.Purview/accounts` | `pview` | global | 3-63 | alnum, hyphen * |
| `virtual_network` | `Microsoft.Network/virtualNetworks` | `vnet` | resource-group | 2-64 | alnum, hyphen, underscore, period |
| `subnet` | `Microsoft.Network/virtualNetworks/subnets` | `snet` | parent | 1-80 | alnum, hyphen, underscore, period |
| `virtual_network_peering` | `Microsoft.Network/virtualNetworks/virtualNetworkPeerings` | `peer` | parent | 1-80 | alnum, hyphen, underscore, period |
| `network_security_group` | `Microsoft.Network/networkSecurityGroups` | `nsg` | resource-group | 1-80 | alnum, hyphen, underscore, period |
| `application_security_group` | `Microsoft.Network/applicationSecurityGroups` | `asg` | resource-group | 1-80 | alnum, hyphen, underscore, period |
| `route_table` | `Microsoft.Network/routeTables` | `rt` | resource-group | 1-80 | alnum, hyphen, underscore, period |
| `public_ip` | `Microsoft.Network/publicIPAddresses` | `pip` | resource-group | 1-80 | alnum, hyphen, underscore, period |
| `public_ip_prefix` | `Microsoft.Network/publicIPPrefixes` | `ippre` | resource-group | 1-80 | alnum, hyphen, underscore, period |
| `network_interface` | `Microsoft.Network/networkInterfaces` | `nic` | resource-group | 1-80 | alnum, hyphen, underscore, period |
| `nat_gateway` | `Microsoft.Network/natGateways` | `ng` | resource-group | 1-80 | alnum, hyphen, underscore, period * |
| `private_endpoint` | `Microsoft.Network/privateEndpoints` | `pep` | resource-group | 2-64 | alnum, hyphen, underscore, period |
| `private_link_service` | `Microsoft.Network/privateLinkServices` | `pl` | resource-group | 2-64 | alnum, hyphen, underscore, period |
| `load_balancer_internal` | `Microsoft.Network/loadBalancers` | `lbi` | resource-group | 1-80 | alnum, hyphen, underscore, period |
| `load_balancer_external` | `Microsoft.Network/loadBalancers` | `lbe` | resource-group | 1-80 | alnum, hyphen, underscore, period |
| `application_gateway` | `Microsoft.Network/applicationGateways` | `agw` | resource-group | 1-80 | alnum, hyphen, underscore, period |
| `web_application_firewall_policy` | `Microsoft.Network/ApplicationGatewayWebApplicationFirewallPolicies` | `waf` | resource-group | 1-80 | alnum, hyphen, underscore, period * |
| `firewall` | `Microsoft.Network/azureFirewalls` | `afw` | resource-group | 1-80 | alnum, hyphen, underscore, period |
| `firewall_policy` | `Microsoft.Network/firewallPolicies` | `afwp` | resource-group | 1-80 | alnum, hyphen, underscore, period |
| `ip_group` | `Microsoft.Network/ipGroups` | `ipg` | resource-group | 1-80 | alnum, hyphen, underscore, period * |
| `bastion_host` | `Microsoft.Network/bastionHosts` | `bas` | resource-group | 1-80 | alnum, hyphen, underscore, period |
| `virtual_network_gateway` | `Microsoft.Network/virtualNetworkGateways` | `vgw` | resource-group | 1-80 | alnum, hyphen, underscore, period |
| `local_network_gateway` | `Microsoft.Network/localNetworkGateways` | `lgw` | resource-group | 1-80 | alnum, hyphen, underscore, period |
| `vpn_gateway` | `Microsoft.Network/vpnGateways` | `vpng` | resource-group | 1-80 | alnum, hyphen, underscore, period |
| `virtual_network_gateway_connection` | `Microsoft.Network/connections` | `con` | resource-group | 1-80 | alnum, hyphen, underscore, period |
| `express_route_circuit` | `Microsoft.Network/expressRouteCircuits` | `erc` | resource-group | 1-80 | alnum, hyphen, underscore, period |
| `virtual_wan` | `Microsoft.Network/virtualWans` | `vwan` | resource-group | 1-80 | alnum, hyphen, underscore, period |
| `virtual_hub` | `Microsoft.Network/virtualHubs` | `vhub` | resource-group | 1-80 | alnum, hyphen, underscore, period * |
| `network_watcher` | `Microsoft.Network/networkWatchers` | `nw` | resource-group | 1-80 | alnum, hyphen, underscore, period |
| `private_dns_resolver` | `Microsoft.Network/dnsResolvers` | `dnspr` | resource-group | 1-80 | alnum, hyphen, underscore |
| `traffic_manager_profile` | `Microsoft.Network/trafficManagerProfiles` | `traf` | global | 1-63 | alnum, hyphen |
| `front_door` | `Microsoft.Cdn/profiles` | `afd` | resource-group | 1-260 | alnum, hyphen |
| `front_door_endpoint` | `Microsoft.Cdn/profiles/afdEndpoints` | `fde` | global | 1-50 | alnum, hyphen * |
| `cdn_profile` | `Microsoft.Cdn/profiles` | `cdnp` | resource-group | 1-260 | alnum, hyphen |
| `key_vault` | `Microsoft.KeyVault/vaults` | `kv` | global | 3-24 | alnum, hyphen |
| `key_vault_managed_hsm` | `Microsoft.KeyVault/managedHSMs` | `kvmhsm` | global | 3-24 | alnum, hyphen * |
| `storage_account` | `Microsoft.Storage/storageAccounts` | `st` | global | 3-24 | alnum, lowercase |
| `storage_share` | `Microsoft.Storage/storageAccounts/fileServices/shares` | `share` | parent | 3-63 | alnum, hyphen, lowercase |
| `container_registry` | `Microsoft.ContainerRegistry/registries` | `cr` | global | 5-50 | alnum |
| `kubernetes_cluster` | `Microsoft.ContainerService/managedClusters` | `aks` | resource-group | 1-63 | alnum, hyphen, underscore |
| `container_app_environment` | `Microsoft.App/managedEnvironments` | `cae` | resource-group | 2-32 | alnum, hyphen, lowercase * |
| `container_app` | `Microsoft.App/containerApps` | `ca` | resource-group | 2-32 | alnum, hyphen, lowercase |
| `container_app_job` | `Microsoft.App/jobs` | `caj` | resource-group | 2-32 | alnum, hyphen, lowercase * |
| `container_group` | `Microsoft.ContainerInstance/containerGroups` | `ci` | resource-group | 1-63 | alnum, hyphen, lowercase |
| `service_plan` | `Microsoft.Web/serverFarms` | `asp` | resource-group | 1-60 | alnum, hyphen |
| `web_app` | `Microsoft.Web/sites` | `app` | global | 2-60 | alnum, hyphen |
| `function_app` | `Microsoft.Web/sites` | `func` | global | 2-60 | alnum, hyphen |
| `static_web_app` | `Microsoft.Web/staticSites` | `stapp` | global | 1-40 | alnum, hyphen * |
| `virtual_machine` | `Microsoft.Compute/virtualMachines` | `vm` | resource-group | 1-64 | alnum, hyphen * |
| `virtual_machine_scale_set` | `Microsoft.Compute/virtualMachineScaleSets` | `vmss` | resource-group | 1-64 | alnum, hyphen * |
| `managed_disk` | `Microsoft.Compute/disks` | `disk` | resource-group | 1-80 | alnum, hyphen, underscore |
| `os_disk` | `Microsoft.Compute/disks` | `osdisk` | resource-group | 1-80 | alnum, hyphen, underscore |
| `disk_encryption_set` | `Microsoft.Compute/diskEncryptionSets` | `des` | resource-group | 1-80 | alnum, hyphen, underscore |
| `availability_set` | `Microsoft.Compute/availabilitySets` | `avail` | resource-group | 1-80 | alnum, hyphen, underscore, period |
| `proximity_placement_group` | `Microsoft.Compute/proximityPlacementGroups` | `ppg` | resource-group | 1-80 | alnum, hyphen, underscore, period * |
| `snapshot` | `Microsoft.Compute/snapshots` | `snap` | resource-group | 1-80 | alnum, hyphen, underscore, period |
| `shared_image_gallery` | `Microsoft.Compute/galleries` | `gal` | resource-group | 1-80 | alnum, underscore, period |
| `ssh_public_key` | `Microsoft.Compute/sshPublicKeys` | `sshkey` | resource-group | 1-128 | alnum, hyphen, underscore * |
| `batch_account` | `Microsoft.Batch/batchAccounts` | `ba` | region | 3-24 | alnum, lowercase |
| `communication_service` | `Microsoft.Communication/communicationServices` | `acs` | global | 1-63 | alnum, hyphen |
| `mssql_server` | `Microsoft.Sql/servers` | `sql` | global | 1-63 | alnum, hyphen, lowercase |
| `mssql_database` | `Microsoft.Sql/servers/databases` | `sqldb` | parent | 1-128 | alnum, hyphen, underscore |
| `mssql_elasticpool` | `Microsoft.Sql/servers/elasticPools` | `sqlep` | parent | 1-128 | alnum, hyphen, underscore |
| `mssql_managed_instance` | `Microsoft.Sql/managedInstances` | `sqlmi` | global | 1-63 | alnum, hyphen, lowercase |
| `postgresql_flexible_server` | `Microsoft.DBforPostgreSQL/flexibleServers` | `pgsql` | global | 3-63 | alnum, hyphen, lowercase |
| `mysql_flexible_server` | `Microsoft.DBforMySQL/flexibleServers` | `mysql` | global | 3-63 | alnum, hyphen, lowercase |
| `cosmosdb_account` | `Microsoft.DocumentDB/databaseAccounts` | `cosmos` | global | 3-44 | alnum, hyphen, lowercase |
| `redis_cache` | `Microsoft.Cache/Redis` | `redis` | global | 1-63 | alnum, hyphen |
| `ai_services` | `Microsoft.CognitiveServices/accounts` | `ais` | global | 2-64 | alnum, hyphen * |
| `ai_foundry` | `Microsoft.CognitiveServices/accounts` | `aif` | global | 2-64 | alnum, hyphen * |
| `ai_foundry_project` | `Microsoft.CognitiveServices/accounts/projects` | `proj` | parent | 2-64 | alnum, hyphen * |
| `openai` | `Microsoft.CognitiveServices/accounts` | `oai` | global | 2-64 | alnum, hyphen * |
| `machine_learning_workspace` | `Microsoft.MachineLearningServices/workspaces` | `mlw` | resource-group | 3-33 | alnum, hyphen, underscore |
| `search_service` | `Microsoft.Search/searchServices` | `srch` | global | 2-60 | alnum, hyphen, lowercase * |
| `bot_service` | `Microsoft.BotService/botServices` | `bot` | global | 2-64 | alnum, hyphen, underscore * |
| `data_factory` | `Microsoft.DataFactory/factories` | `adf` | global | 3-63 | alnum, hyphen |
| `databricks_workspace` | `Microsoft.Databricks/workspaces` | `dbw` | resource-group | 3-64 | alnum, hyphen, underscore |
| `synapse_workspace` | `Microsoft.Synapse/workspaces` | `synw` | global | 1-50 | alnum, hyphen, lowercase |
| `kusto_cluster` | `Microsoft.Kusto/clusters` | `dec` | global | 4-22 | alnum, lowercase |
| `stream_analytics_job` | `Microsoft.StreamAnalytics/streamingjobs` | `asa` | resource-group | 3-63 | alnum, hyphen, underscore |
| `eventhub_namespace` | `Microsoft.EventHub/namespaces` | `evhns` | global | 6-50 | alnum, hyphen |
| `eventgrid_topic` | `Microsoft.EventGrid/topics` | `evgt` | region | 3-50 | alnum, hyphen |
| `eventgrid_domain` | `Microsoft.EventGrid/domains` | `evgd` | resource-group | 3-50 | alnum, hyphen |
| `iothub` | `Microsoft.Devices/IotHubs` | `iot` | global | 3-50 | alnum, hyphen |
| `api_management` | `Microsoft.ApiManagement/service` | `apim` | global | 1-50 | alnum, hyphen |
| `servicebus_namespace` | `Microsoft.ServiceBus/namespaces` | `sbns` | global | 6-50 | alnum, hyphen |
| `logic_app` | `Microsoft.Logic/workflows` | `logic` | resource-group | 1-43 | alnum, hyphen, underscore, period, paren |
| `app_configuration` | `Microsoft.AppConfiguration/configurationStores` | `appcs` | global | 5-50 | alnum, hyphen |
| `signalr` | `Microsoft.SignalRService/signalR` | `sigr` | global | 3-63 | alnum, hyphen |
| `web_pubsub` | `Microsoft.SignalRService/webPubSub` | `wps` | global | 3-63 | alnum, hyphen * |
| `notification_hub_namespace` | `Microsoft.NotificationHubs/namespaces` | `ntfns` | global | 6-50 | alnum, hyphen |
| `maps_account` | `Microsoft.Maps/accounts` | `map` | resource-group | 1-98 | alnum, hyphen, underscore, period |
| `virtual_desktop_host_pool` | `Microsoft.DesktopVirtualization/hostPools` | `vdpool` | resource-group | 3-64 | alnum, hyphen, underscore, period |
| `virtual_desktop_workspace` | `Microsoft.DesktopVirtualization/workspaces` | `vdws` | resource-group | 3-64 | alnum, hyphen, underscore, period |
| `virtual_desktop_application_group` | `Microsoft.DesktopVirtualization/applicationGroups` | `vdag` | resource-group | 3-64 | alnum, hyphen, underscore, period * |

\* Not on the Learn rules page; conservative rule — see `note` in `rules.json` and confirm against current docs before relying on the limit.
<!-- rules-table:end -->

## Name validation in a module

Copy the type's `min_length`, `max_length` and `regex` from `rules.json` into the `name` variable so an invalid name fails at tier 1 in the module that would create it:

```hcl
variable "name" {
  description = "Resource name, rendered by modules/naming in the calling stack."
  type        = string

  validation {
    condition     = length(var.name) >= 3 && length(var.name) <= 24 && can(regex("^[a-z0-9]+$", var.name))
    error_message = "name must satisfy the Azure rule for Microsoft.Storage/storageAccounts (3-24 lowercase letters and digits)."
  }
}
```

The naming module already strips characters the type forbids and lowercases where Azure requires it, so under a sound convention this validation never fires; it exists to catch a hand-typed name or a stale convention.

## File templates

Match sibling modules in the target repo. Some modules use `output.tf` (singular); others use `outputs.tf`. Always use `providers.tf`. Include `required_version = ">= 1.9.0, < 2.0.0"`.

### `providers.tf`

```hcl
terraform {
  required_version = ">= 1.9.0, < 2.0.0"
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = ">= 5.0.0, < 6.0.0"
    }
  }
}

provider "azurerm" {
  features {}
}
```

Add `azapi` only when azurerm cannot represent the resource, with a comment that explains why.

### `variables.tf`

```hcl
variable "name" {
  description = "Resource name, rendered by modules/naming in the calling stack."
  type        = string

  validation {
    condition     = length(var.name) >= 1 && length(var.name) <= 90 && can(regex("^[a-zA-Z0-9_.()-]*[a-zA-Z0-9_()-]$", var.name))
    error_message = "name must satisfy the Azure rule for Microsoft.Resources/resourceGroups."
  }
}

variable "location" {
  description = "Azure region"
  type        = string
  default     = "eastus2"
}

variable "tags" {
  description = "A map of tags to assign to the resource"
  type        = map(string)
  default     = {}
}
```

Resource-group-scoped types add a required `resource_group_name`. Add resource-specific variables after these. Do not hardcode secrets, subscription IDs, or access keys.

### `main.tf` (name only)

```hcl
resource "azurerm_resource_group" "this" {
  name     = var.name
  location = var.location
  tags     = var.tags
}
```

Replace `azurerm_resource_group` with the resource type. The stack supplies the name:

```hcl
module "resource_group" {
  source   = "../../modules/resource_group"
  name     = module.naming.resource_group["key-vaults"] # this domain's RG in per-type; the workload RG in single
  location = var.location
}

module "key_vault" {
  source              = "../../modules/key_vault"
  name                = module.naming.names.key_vault
  resource_group_name = module.resource_group.resource_group.name
  location            = var.location
}
```

### `output.tf`

```hcl
output "kv" {
  value = {
    id   = azurerm_key_vault.this.id
    name = azurerm_key_vault.this.name
  }
}
```

Prefer the Microsoft abbreviation as the output name when siblings do. Inspect the target repo before choosing `output.tf` versus `outputs.tf`.
