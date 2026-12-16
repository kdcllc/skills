# Engine tests: prove the renderer handles conventions unlike the pack default.
# These run in the pack's CI against tests/fixtures/*.json. They are NOT copied
# into a consumer repository — only tests/convention.tftest.hcl travels.

variables {
  organization_name = "acme"
  resource          = "webapp"
  environment       = "prod"
  location          = "westus"
}

# CAF style: {abbr}-{workload}-{env}-{region}-{instance}, no org token.
run "caf_order_region_and_instance" {
  command = plan

  variables {
    convention_file = "tests/fixtures/caf.json"
    instance        = 1
  }

  assert {
    condition     = output.names.resource_group == "rg-webapp-prod-wus-001"
    error_message = "got ${output.names.resource_group}"
  }
  assert {
    condition     = output.names.storage_account == "stwebappprodwus001"
    error_message = "got ${output.names.storage_account}"
  }
  assert {
    condition     = output.resource_group["storage"] == "rg-webapp-st-prod-wus-001"
    error_message = "got ${output.resource_group["storage"]}"
  }
  assert {
    condition     = output.state_keys["storage"] == "tfstate.webapp.storage.prod.wus"
    error_message = "got ${output.state_keys["storage"]}"
  }
  assert {
    condition     = output.tokens.instance == "001" && output.tokens.region == "wus"
    error_message = "tokens: ${jsonencode(output.tokens)}"
  }
  # kvmhsm-webapp-prod-wus-001 is 26 > 24: declared never-used, so suppressed
  # from the warning but still visible.
  assert {
    condition     = length(output.violations) == 0 && contains(keys(output.ignored_violations), "key_vault_managed_hsm")
    error_message = "violations ${jsonencode(output.violations)} / ignored ${jsonencode(output.ignored_violations)}"
  }
}

# Region must be declared once a token order uses it. The raw location also
# bloats every name past its limit, so the violations check fires as well.
run "caf_unknown_region_is_an_error" {
  command = plan

  variables {
    convention_file = "tests/fixtures/caf.json"
    location        = "antarcticacentral"
  }

  expect_failures = [output.names, check.name_violations]
}

# Upper-case, suffix abbreviation, single-letter environments, custom token.
run "upper_case_suffix_abbr_custom_token" {
  command = plan

  variables {
    convention_file = "tests/fixtures/upper.json"
    extra_tokens    = { bu = "fin" }
  }

  assert {
    condition     = output.names.resource_group == "FIN-ACME-WEBAPP-P-RG"
    error_message = "got ${output.names.resource_group}"
  }
  # Azure forces some types to lowercase regardless of the convention.
  assert {
    condition     = output.names.storage_account == "finacmewebapppst"
    error_message = "got ${output.names.storage_account}"
  }
  assert {
    condition     = output.names.container_app == "fin-acme-webapp-p-ca"
    error_message = "got ${output.names.container_app}"
  }
  # Convention-level extra_tokens default applies when the stack passes nothing.
  assert {
    condition     = output.tokens.bu == "fin"
    error_message = "got ${output.tokens.bu}"
  }
}

# Abbreviation overrides, a per-type order, single layout as the convention default.
run "overrides_and_single_default" {
  command = plan

  variables {
    convention_file = "tests/fixtures/overrides.json"
  }

  assert {
    condition     = output.names.resource_group == "rsg-acme-webapp-prod"
    error_message = "got ${output.names.resource_group}"
  }
  assert {
    condition     = output.abbreviations.key_vault == "kvt"
    error_message = "got ${output.abbreviations.key_vault}"
  }
  # per-type order for key vaults drops the org token
  assert {
    condition     = output.names.key_vault == "kvt-webapp-prod"
    error_message = "got ${output.names.key_vault}"
  }
  assert {
    condition     = output.resource_group_layout == "single" && output.resource_group["key-vaults"] == "rsg-acme-webapp-prod"
    error_message = "got ${output.resource_group_layout} / ${output.resource_group["key-vaults"]}"
  }
}

# Deterministic unique suffix on globally-scoped types only.
run "unique_suffix_global_only" {
  command = plan

  variables {
    convention_file = "tests/fixtures/unique.json"
  }

  assert {
    condition     = length(output.tokens.unique) == 4 && can(regex("^[0-9a-f]{4}$", output.tokens.unique))
    error_message = "unique token: ${output.tokens.unique}"
  }
  assert {
    condition     = output.names.storage_account == "stacmewebappprod${output.tokens.unique}"
    error_message = "got ${output.names.storage_account}"
  }
  assert {
    condition     = output.names.key_vault == "kv-acme-webapp-prod-${output.tokens.unique}"
    error_message = "got ${output.names.key_vault}"
  }
  # virtual networks are resource-group scoped: no suffix
  assert {
    condition     = output.names.virtual_network == "vnet-acme-webapp-prod"
    error_message = "got ${output.names.virtual_network}"
  }
}

# Over-length names are reported, never truncated.
run "violations_are_reported_not_truncated" {
  command = plan

  variables {
    organization_name = "contosointernational"
    resource          = "customerportal"
  }

  expect_failures = [check.name_violations]

  assert {
    condition     = contains(keys(output.violations), "storage_account")
    error_message = "expected storage_account in violations: ${jsonencode(output.violations)}"
  }
  assert {
    condition     = output.names.storage_account == "stcontosointernationalcustomerportalprod"
    error_message = "name must not be truncated: ${output.names.storage_account}"
  }
}

# Typos in convention token orders fail hard.
run "unknown_token_is_an_error" {
  command = plan

  variables {
    convention_file = "tests/fixtures/bad_token.json"
  }

  expect_failures = [output.names]
}
