# terraform-azure-modules

This skill creates or updates one reusable Azure Terraform module under `modules/<name>/` in your repository, using azurerm, `providers.tf`, and the canonical naming pattern with `organization_name`. Use it to create module folders, author or change an Azure Terraform module, apply Azure resource naming, or wrap an azurerm resource as a library module. It does not author environment stacks or CI pipelines, and it never applies changes to live Azure.

## How it works

```mermaid
flowchart TD
    A["Ask for a new or updated Azure module"] --> B["List modules/ in the consumer repo"]
    B --> C{"Sibling already covers the resource?"}
    C -- "Yes" --> D["Update that module in place"]
    C -- "No" --> E["Create modules/snake_name/"]
    D --> F["Copy templates: main.tf, variables.tf, outputs, providers.tf"]
    E --> F
    F --> G["Research resource: azurerm docs and Microsoft Learn"]
    G --> H["Apply naming pattern with organization_name"]
    H --> I["Pin azurerm and Terraform versions"]
    I --> J["terraform fmt, then init -backend=false and validate"]
    J --> K["Stop: never apply or destroy"]
```

1. Ask for a new library module or a change to one; the skill lists `modules/` and updates an existing sibling instead of duplicating it.
2. It creates `modules/<snake_name>/` with one primary Azure resource type, and copies the required files `main.tf`, `variables.tf`, `output.tf` or `outputs.tf`, and `providers.tf`.
3. It researches the resource in the current azurerm provider docs and Microsoft Learn, and reads `references/reference.md` for the abbreviation.
4. It names resources `{abbr}-${var.organization_name}-${var.resource}-${var.environment}` and makes `organization_name` a required variable.
5. It pins azurerm to `>= 5.0.0, < 6.0.0` and Terraform to `>= 1.9.0, < 2.0.0` in `providers.tf`.
6. It runs `terraform fmt` and `terraform init -backend=false && terraform validate` in the module directory, then stops without applying.

<!-- include-readme: terraform-azure-modules -->
