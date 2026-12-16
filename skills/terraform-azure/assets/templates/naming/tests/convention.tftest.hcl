# Verifies convention.json against names this repository MUST produce.
#
# The naming intake (terraform-azure menu 0) rewrites the expected values below
# with the client's own example names, so the convention is proven against
# real names at tier 1 — no Azure credentials, no plan against a subscription.
#
#   cd modules/naming && terraform init -backend=false && terraform test
#
# The values shipped here are the pack default convention (acme / webapp / dev).

variables {
  organization_name = "acme"
  resource          = "webapp"
  environment       = "dev"
  location          = "eastus"
}

run "unqualified_names" {
  command = plan

  assert {
    condition     = output.names.resource_group == "rg-acme-webapp-dev"
    error_message = "resource group: got ${output.names.resource_group}"
  }
  assert {
    condition     = output.names.key_vault == "kv-acme-webapp-dev"
    error_message = "key vault: got ${output.names.key_vault}"
  }
  assert {
    condition     = output.names.virtual_network == "vnet-acme-webapp-dev"
    error_message = "virtual network: got ${output.names.virtual_network}"
  }
  assert {
    condition     = output.names.log_analytics_workspace == "log-acme-webapp-dev"
    error_message = "log analytics: got ${output.names.log_analytics_workspace}"
  }
  # Types that forbid hyphens lose them automatically — no per-type override needed.
  assert {
    condition     = output.names.storage_account == "stacmewebappdev"
    error_message = "storage account: got ${output.names.storage_account}"
  }
  assert {
    condition     = output.names.container_registry == "cracmewebappdev"
    error_message = "container registry: got ${output.names.container_registry}"
  }
  assert {
    condition     = length(output.violations) == 0
    error_message = "violations: ${jsonencode(output.violations)}"
  }
}

run "resource_groups_per_domain" {
  command = plan

  assert {
    condition     = output.resource_group_layout == "per-type"
    error_message = "layout: got ${output.resource_group_layout}"
  }
  assert {
    condition     = output.resource_group["key-vaults"] == "rg-acme-webapp-kv-dev"
    error_message = "key-vaults RG: got ${output.resource_group["key-vaults"]}"
  }
  assert {
    condition     = output.resource_group["networking"] == "rg-acme-webapp-net-dev"
    error_message = "networking RG: got ${output.resource_group["networking"]}"
  }
  assert {
    condition     = output.state_keys["networking"] == "tfstate.webapp.networking.dev"
    error_message = "state key: got ${output.state_keys["networking"]}"
  }
}

run "single_layout_override" {
  command = plan

  variables {
    resource_group_layout = "single"
  }

  assert {
    condition     = output.resource_group["key-vaults"] == "rg-acme-webapp-dev"
    error_message = "single layout key-vaults RG: got ${output.resource_group["key-vaults"]}"
  }
  assert {
    condition     = output.resource_group["networking"] == output.names.resource_group
    error_message = "single layout must give every domain the workload RG"
  }
}

run "qualified_names" {
  command = plan

  variables {
    qualifiers = {
      subnet          = ["app", "data"]
      storage_account = ["logs"]
    }
  }

  assert {
    condition     = output.qualified.subnet["app"] == "snet-acme-webapp-app-dev"
    error_message = "app subnet: got ${output.qualified.subnet["app"]}"
  }
  assert {
    condition     = output.qualified.subnet["data"] == "snet-acme-webapp-data-dev"
    error_message = "data subnet: got ${output.qualified.subnet["data"]}"
  }
  assert {
    condition     = output.qualified.storage_account["logs"] == "stacmewebapplogsdev"
    error_message = "logs storage: got ${output.qualified.storage_account["logs"]}"
  }
  assert {
    condition     = length(output.violations) == 0
    error_message = "violations: ${jsonencode(output.violations)}"
  }
}

run "qualifier_for_unknown_type_is_an_error" {
  command = plan

  variables {
    qualifiers = { subnets = ["app"] }
  }

  expect_failures = [output.names]
}

run "environment_must_be_declared" {
  command = plan

  variables {
    environment = "prd"
  }

  expect_failures = [output.names]
}
