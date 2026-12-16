output "names" {
  description = "Resource name per type key in rules.json, without a qualifier: module.naming.names.key_vault"
  value       = { for t in keys(local.rules) : t => local.rendered["${t}|"] }

  precondition {
    condition     = length(local.unknown_tokens) == 0
    error_message = "convention.json uses unknown tokens: ${join(", ", local.unknown_tokens)}. Known: abbr, org, workload, env, region, instance, qualifier, unique, and any key of extra_tokens."
  }

  precondition {
    condition     = !local.uses_env || contains(keys(local.environments), var.environment)
    error_message = "environment \"${var.environment}\" is not in convention.json `environments` (${join(", ", keys(local.environments))}). Add it there — do not let a typo create a parallel environment."
  }

  precondition {
    condition     = !local.uses_region || contains(keys(local.regions), var.location)
    error_message = "location \"${var.location}\" is not in convention.json `regions` and the convention uses the region token. Add the location and its short token."
  }

  precondition {
    condition     = contains(["per-type", "single"], local.layout)
    error_message = "resource_group_layout must be \"per-type\" or \"single\" (convention.json or module input), got \"${local.layout}\"."
  }

  precondition {
    condition     = length(local.unknown_qualifier_types) == 0
    error_message = "qualifiers reference type keys that are not in rules.json: ${join(", ", local.unknown_qualifier_types)}."
  }
}

output "qualified" {
  description = "Requested qualified names, per type then per qualifier: module.naming.qualified.subnet[\"app\"]"
  value       = { for t, qs in var.qualifiers : t => { for q in qs : q => local.rendered["${t}|${q}"] } if contains(keys(local.rules), t) }
}

output "resource_group" {
  description = "Resource group name per DOMAIN for the effective layout. per-type: the domain's own RG (rg-acme-webapp-kv-dev); single: the workload RG for every domain. Use it for the RG this stack owns and for upstream lookups in data.tf."
  value       = { for d, seg in local.domains : d => local.rendered["resource_group|${local.layout == "per-type" ? seg : ""}"] }
}

output "state_keys" {
  description = "Remote state blob key per domain for this environment: tfstate.webapp.networking.dev"
  value       = local.state_keys

  precondition {
    condition     = length(local.unknown_state_tokens) == 0
    error_message = "convention.json state_key.order uses unknown tokens: ${join(", ", local.unknown_state_tokens)}. Known: org, workload, env, region, instance, domain, and any key of extra_tokens."
  }
}

output "tokens" {
  description = "Resolved token values (org, workload, env, region, instance, unique, extra tokens) for the rare case a stack must compose a name the module does not render."
  value       = merge(local.base_tokens, { unique = local.unique_hash })
}

output "abbreviations" {
  description = "Effective abbreviation per type after convention overrides."
  value       = { for t, c in local.type_cfg : t => c.abbr }
}

output "violations" {
  description = "Rendered names that break Azure rules, keyed by type (or type[qualifier]), excluding types listed in convention.json `ignore_violations`. Empty when the convention is sound. The same list is raised as a plan warning."
  value       = local.violations
}

output "ignored_violations" {
  description = "Violations suppressed by convention.json `ignore_violations` — types this client has declared it will never create with this convention."
  value       = local.ignored_violations
}

output "resource_group_layout" {
  description = "Effective resource group layout: per-type or single."
  value       = local.layout
}
