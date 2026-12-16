# terraform-azure-upgrade

This skill upgrades existing Azure Terraform library modules, and optionally stacks, to the current bounded azurerm 5.x schema and Terraform version pins. Use it when asked to upgrade modules, bump azurerm, fix validate errors after a provider major, apply the 5.0 upgrade guide, or migrate `skip_provider_registration`. It does not bulk-rewrite a `modules/` tree unless you list the target folders, and it never applies.

## How it works

```mermaid
flowchart TD
    A["Name modules to upgrade or report validate errors"] --> B["Inventory modules/ and constraints"]
    B --> C["Present list, agree on targets"]
    C --> D["Per module: set pins, rename provider.tf, remove backend.tf"]
    D --> E["Check current azurerm docs and 5.0 upgrade guide"]
    E --> F["Replace removed or renamed arguments"]
    F --> N{"Naming adoption requested?"}
    N -- "Yes" --> M["Module takes name; stacks pass module.naming outputs"]
    M --> G
    N -- "No" --> G{"Stack included?"}
    G -- "Yes" --> H["Set resource_provider_registrations"]
    G -- "No" --> I["fmt -check, init -backend=false, validate"]
    H --> I
    I --> J["Report old to new constraints"]
    J --> K["Apply stays a human step"]
```

1. Name one or more existing modules, or hit `terraform validate` failures after bumping azurerm; the skill lists `modules/` with each module's current constraints and asks which paths to upgrade unless you already named them.
2. For each agreed module it sets the target pins, renames `provider.tf` to `providers.tf`, and removes `backend.tf` from library modules.
3. It queries the current azurerm resource pages and the 5.0 upgrade guide, then replaces removed or renamed arguments and blocks.
4. If you included a stack, it makes sure the root provider sets `resource_provider_registrations`, and it reports and stops on a superseded layout or mega-stack.
5. Only when you ask, it converts a module written before the shared naming module to take a validated `name` input and updates the stacks that call it to pass `module.naming` outputs. This needs the repository's live convention captured by `terraform-azure` menu 0, and every touched stack must then plan with no changes; a rename in the plan stops the pass.
6. It runs `terraform fmt -check -diff` and `terraform init -backend=false && terraform validate`, fixing the first error and re-running per directory.
7. It reports each path's old and new constraint and the arguments changed. It never applies, so apply remains a human step.

<!-- include-readme: terraform-azure-upgrade -->
