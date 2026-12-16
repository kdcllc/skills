# terraform-azure-modules

This skill creates or updates one reusable Azure Terraform module under `modules/<name>/` in your repository, using azurerm and `providers.tf`, taking its resource name from the shared `modules/naming` module instead of building one. Use it to create module folders, author or change an Azure Terraform module, add name validation, or wrap an azurerm resource as a library module. It does not author environment stacks or CI pipelines, and it never applies changes to live Azure.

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
    G --> H["Declare a validated name input from rules.json"]
    H --> I["Pin azurerm and Terraform versions"]
    I --> J["terraform fmt, then init -backend=false and validate"]
    J --> K["Stop: never apply or destroy"]
```

1. Ask for a new library module or a change to one; the skill lists `modules/` and updates an existing sibling instead of duplicating it.
2. It creates `modules/<snake_name>/` with one primary Azure resource type, and copies the required files `main.tf`, `variables.tf`, `output.tf` or `outputs.tf`, and `providers.tf`.
3. It researches the resource in the current azurerm provider docs and Microsoft Learn, and reads `references/reference.md` for the type key and its Azure naming rule.
4. It declares `variable "name"` as a required input whose `validation` carries the type's Azure rule from the naming module's `rules.json`, and writes `name = var.name`. The calling stack passes `module.naming.names.<type>`; the module never interpolates a name. It does not author `modules/naming/` itself; that is `terraform-azure` menu 0.
5. It pins azurerm to `>= 5.0.0, < 6.0.0` and Terraform to `>= 1.9.0, < 2.0.0` in `providers.tf`.
6. It runs `terraform fmt` and `terraform init -backend=false && terraform validate` in the module directory, then stops without applying.

<!-- include-readme: terraform-azure-modules -->
