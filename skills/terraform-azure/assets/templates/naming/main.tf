# Naming module — the single source of every Azure resource name, resource
# group name and state key in this repository.
#
# It has NO resources and NO provider. It reads two data files beside it and
# renders names from the four naming inputs every stack already declares:
#
#   rules.json       Azure's constraints per resource type: default CAF
#                    abbreviation, length, character set, scope. Shipped by the
#                    pack — do not edit it to fit a client; override
#                    abbreviations in convention.json instead.
#   convention.json  THIS CLIENT's convention, written once by the naming
#                    intake (terraform-azure menu 0): token order, separator,
#                    case, environment and region tokens, abbreviation and
#                    per-type overrides, domain segments, resource group
#                    layout, state key shape.
#
# Every stack instantiates this module once with the same inputs, so every
# stack derives identical names. That is what lets a downstream stack look an
# upstream resource up with an azurerm `data` block and no terraform_remote_state.
#
# Names are normalised to Azure's character set per type (a storage account
# loses its hyphens automatically) but are NEVER truncated. Names that would
# still break a rule appear in output.violations and as a plan warning — fix
# the convention; do not accept a truncated name.

locals {
  convention = jsondecode(file("${path.module}/${var.convention_file}"))
  rules      = jsondecode(file("${path.module}/rules.json")).types

  # --- convention with defaults for every optional key ----------------------
  order          = local.convention.order
  separator      = try(local.convention.separator, "-")
  case           = try(local.convention.case, "lower")
  environments   = try(local.convention.environments, {})
  regions        = try(local.convention.regions, {})
  instance_width = try(local.convention.instance.width, 3)
  unique_length  = try(local.convention.unique_suffix.length, 4)
  unique_seed    = try(local.convention.unique_suffix.seed, "")
  unique_scope   = try(local.convention.unique_suffix.scope, "global")
  abbreviations  = try(local.convention.abbreviations, {})
  type_overrides = try(local.convention.types, {})
  ignore_types   = try(local.convention.ignore_violations, [])
  domains        = local.convention.domains
  state_key      = try(local.convention.state_key, { prefix = "tfstate", order = ["workload", "domain", "env"], separator = "." })

  layout = coalesce(var.resource_group_layout, try(local.convention.resource_group_layout, "per-type"))

  # --- token values -----------------------------------------------------------
  env_token      = lookup(local.environments, var.environment, var.environment)
  region_token   = lookup(local.regions, var.location, var.location)
  instance_token = local.instance_width > 1 ? format("%0${local.instance_width}d", var.instance) : tostring(var.instance)

  # Deterministic — any stack can recompute it, unlike random_string. Rotate
  # by changing unique_suffix.seed (which renames every global resource).
  unique_hash = substr(md5(join("|", [var.organization_name, var.resource, var.environment, var.location, local.unique_seed])), 0, local.unique_length)

  base_tokens = merge(
    try(local.convention.extra_tokens, {}),
    var.extra_tokens,
    {
      org      = var.organization_name
      workload = var.resource
      env      = local.env_token
      region   = local.region_token
      instance = local.instance_token
    }
  )

  # Tokens resolved per request rather than per stack.
  reserved_tokens = ["abbr", "qualifier", "unique"]

  used_tokens = distinct(concat(
    local.order,
    flatten([for key, t in local.type_overrides : try(t.order, [])]),
  ))
  unknown_tokens       = [for t in local.used_tokens : t if !contains(concat(keys(local.base_tokens), local.reserved_tokens), t)]
  unknown_state_tokens = [for t in local.state_key.order : t if !contains(concat(keys(local.base_tokens), ["domain"]), t)]
  unknown_override_keys = [
    for k in distinct(concat(keys(local.abbreviations), keys(local.type_overrides), local.ignore_types)) : k if !contains(keys(local.rules), k)
  ]
  unknown_qualifier_types = [for t in keys(var.qualifiers) : t if !contains(keys(local.rules), t)]

  uses_env    = contains(local.used_tokens, "env") || contains(local.state_key.order, "env")
  uses_region = contains(local.used_tokens, "region") || contains(local.state_key.order, "region")

  # --- per-type effective settings ----------------------------------------------
  type_cfg = {
    for key, rule in local.rules : key => {
      abbr      = try(local.type_overrides[key].abbr, lookup(local.abbreviations, key, rule.abbr))
      order     = try(local.type_overrides[key].order, local.order)
      separator = try(local.type_overrides[key].separator, local.separator)
      global    = rule.scope == "global"
    }
  }

  # --- what to render ------------------------------------------------------------
  # Every type with no qualifier, each explicitly requested (type, qualifier)
  # pair, and the resource group with each domain segment (per-type RG names).
  requests = merge(
    {
      for t in keys(local.rules) : "${t}|" => { type = t, qualifier = "", label = t }
    },
    {
      for p in flatten([for t, qs in var.qualifiers : [for q in qs : { type = t, qualifier = q }] if contains(keys(local.rules), t)]) :
      "${p.type}|${p.qualifier}" => { type = p.type, qualifier = p.qualifier, label = "${p.type}[${p.qualifier}]" }
    },
    {
      for seg in distinct(values(local.domains)) :
      "resource_group|${seg}" => {
        type      = "resource_group"
        qualifier = seg
        label     = seg == "" ? "resource_group" : "resource_group[${seg}]"
      }
    },
  )

  # --- render ----------------------------------------------------------------------
  # 1. join the ordered tokens, dropping empty ones so no double separators
  raw = {
    for k, r in local.requests : k => join(local.type_cfg[r.type].separator, compact([
      for tok in local.type_cfg[r.type].order :
      tok == "abbr" ? local.type_cfg[r.type].abbr
      : tok == "qualifier" ? r.qualifier
      : tok == "unique" ? ((local.unique_scope == "all" || local.type_cfg[r.type].global) ? local.unique_hash : "")
      : lookup(local.base_tokens, tok, "")
    ]))
  }

  # 2. case: the convention's choice, except types Azure forces to lowercase
  cased = {
    for k, v in local.raw : k => (
      local.rules[local.requests[k].type].lowercase || local.case == "lower" ? lower(v)
      : local.case == "upper" ? upper(v)
      : v
    )
  }

  # 3. character set: strip what the type does not allow (storage accounts and
  #    registries lose their separators here)
  strip_pattern = {
    alnum                                = "/[^a-zA-Z0-9]/"
    alnum_hyphen                         = "/[^a-zA-Z0-9-]/"
    alnum_hyphen_underscore              = "/[^a-zA-Z0-9_-]/"
    alnum_underscore_period              = "/[^a-zA-Z0-9_.]/"
    alnum_hyphen_underscore_period       = "/[^a-zA-Z0-9_.-]/"
    alnum_hyphen_underscore_period_paren = "/[^a-zA-Z0-9_.()-]/"
  }

  rendered = {
    for k, v in local.cased : k => replace(v, local.strip_pattern[local.rules[local.requests[k].type].allowed], "")
  }

  # --- validate, never truncate -------------------------------------------------------
  problems = {
    for k, v in local.rendered : k => compact([
      length(v) < local.rules[local.requests[k].type].min_length ? "shorter than ${local.rules[local.requests[k].type].min_length} characters" : "",
      length(v) > local.rules[local.requests[k].type].max_length ? "longer than ${local.rules[local.requests[k].type].max_length} characters (${length(v)})" : "",
      can(regex(local.rules[local.requests[k].type].regex, v)) ? "" : "does not match ${local.rules[local.requests[k].type].regex}",
    ])
  }
  all_violations     = { for k, msgs in local.problems : local.requests[k].label => msgs if length(msgs) > 0 }
  violations         = { for k, r in local.requests : r.label => local.all_violations[r.label] if contains(keys(local.all_violations), r.label) && !contains(local.ignore_types, r.type) }
  ignored_violations = { for k, r in local.requests : r.label => local.all_violations[r.label] if contains(keys(local.all_violations), r.label) && contains(local.ignore_types, r.type) }

  # --- state keys ---------------------------------------------------------------------
  state_keys = {
    for d in keys(local.domains) : d => join(local.state_key.separator, compact(concat(
      [local.state_key.prefix],
      [for tok in local.state_key.order : tok == "domain" ? d : lookup(local.base_tokens, tok, "")],
    )))
  }
}

# A plan WARNING, so a stack that never creates the offending type still plans;
# the type that IS used fails against Azure's own rules at plan or apply, and
# library modules validate `name` on the way in. Inside `terraform test` a
# failed check fails the run, which is what makes tests/convention.tftest.hcl
# a real gate for the convention.
check "name_violations" {
  assert {
    condition     = length(local.violations) == 0
    error_message = "convention.json produces names that break Azure rules for: ${join("; ", [for label, msgs in local.violations : "${label}: ${join(", ", msgs)}"])}. Shorten a token, add a per-type order in `types`, change an abbreviation, or list types this client will never create in `ignore_violations` — names are never truncated."
  }
}

check "override_keys_exist" {
  assert {
    condition     = length(local.unknown_override_keys) == 0
    error_message = "convention.json `abbreviations`/`types`/`ignore_violations` reference type keys that are not in rules.json: ${join(", ", local.unknown_override_keys)}."
  }
}
