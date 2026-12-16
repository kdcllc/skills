variable "organization_name" {
  description = "Client / organization token (`org`). Identical in every stack of the repository."
  type        = string
}

variable "resource" {
  description = "Workload token (`workload`), e.g. webapp. Identical in every domain stack of a workload — the domain never enters a resource name."
  type        = string
}

variable "environment" {
  description = "Environment exactly as written in tfvars (dev, test, prod). Mapped to the `env` token through convention.json `environments`; an environment missing from that map is an error."
  type        = string
}

variable "location" {
  description = "Azure location (eastus). Mapped to the `region` token through convention.json `regions`; only enforced when a token order actually uses `region`."
  type        = string
}

variable "instance" {
  description = "Value of the `instance` token, zero-padded to convention.json `instance.width`. Only rendered when a token order uses `instance`."
  type        = number
  default     = 1

  validation {
    condition     = var.instance >= 0 && floor(var.instance) == var.instance
    error_message = "instance must be a non-negative whole number."
  }
}

variable "qualifiers" {
  description = "Qualified names to render, per type: { subnet = [\"app\", \"data\"] } yields module.naming.qualified.subnet[\"app\"]. Use it when a stack owns more than one resource of a type. Keys are type keys from rules.json."
  type        = map(set(string))
  default     = {}

  validation {
    condition     = alltrue(flatten([for t, qs in var.qualifiers : [for q in qs : q != ""]]))
    error_message = "qualifiers must not contain the empty string; unqualified names are always rendered in output.names."
  }
}

variable "extra_tokens" {
  description = "Values for client-specific tokens declared in convention.json (business unit, cost centre, subscription code, ...). Overrides the convention's `extra_tokens` defaults key by key."
  type        = map(string)
  default     = {}
}

variable "resource_group_layout" {
  description = "`per-type` (one resource group per domain) or `single` (one per workload). null uses the convention's `resource_group_layout`. Override per WORKLOAD only, and identically in every stack of that workload."
  type        = string
  default     = null

  validation {
    condition     = var.resource_group_layout == null || contains(["per-type", "single"], coalesce(var.resource_group_layout, "per-type"))
    error_message = "resource_group_layout must be \"per-type\", \"single\", or null."
  }
}

variable "convention_file" {
  description = "Convention file path relative to this module. Exists for the module's own tests (tests/fixtures/*.json); stacks never set it."
  type        = string
  default     = "convention.json"
}
