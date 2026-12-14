# terraform-azure-pipelines

This skill creates Terraform CI pipelines that run fmt, validate, and plan for Azure infrastructure, using GitHub Actions reusable `workflow_call` workflows, Azure DevOps templates, or GitLab CI, with OIDC and parameterized backends. Every pipeline has a mandatory failing `fmt -check` and a confirmation-gated destroy option. Use it when creating a pipeline, adding Terraform CI, a plan job, a gated destroy workflow, or OIDC for azurerm state.

## How it works

```mermaid
flowchart TD
    A["Ask for a Terraform pipeline"] --> B["Confirm stack path resources/domain/ and empty backend azurerm block"]
    B --> C["Copy assets from the skill, do not rewrite YAML"]
    C --> D{"Host"}
    D --> E["GitHub Actions: tf-deploy-base.yaml plus one terraform-domain.yaml per domain"]
    D --> F["Azure DevOps: shared template plus extends wrapper"]
    D --> G["GitLab: only if asked"]
    E --> H["Wire OIDC or service connection parameter"]
    F --> H
    G --> H
    H --> I["fmt -check -recursive before init, fails the job"]
    I --> J["init, then validate, then plan"]
    J --> K{"terraform_action input"}
    K -- "plan, default" --> L["Plan only"]
    K -- "apply" --> M["Only when caller explicitly asks"]
    K -- "destroy" --> N["Needs separate confirmation input, else fails first"]
```

1. Ask for a pipeline; the skill confirms the one-root-module-per-domain stack path `resources/<domain>/` with an empty `backend "azurerm" {}`, and builds one pipeline or caller job per domain.
2. It copies YAML from `assets/` instead of writing it from memory; the assets pin Terraform 1.15.8.
3. For GitHub Actions it copies `tf-deploy-base.yaml` once and `examples/terraform-domain.yaml` once per domain; for Azure DevOps it copies `azure-pipelines.yaml` and an `examples/dev-azure-pipelines.yaml` wrapper; GitLab is added only if the consumer asked.
4. It wires OIDC or a service-connection parameter, with backend settings from variables, parameters or secrets and no key, SAS or subscription literals.
5. Every pipeline runs `terraform fmt -check -recursive` before init and fails the job on a failure, then validates after init and plans.
6. The default action is plan. Apply runs only when the caller explicitly asks. Destroy is always offered but needs a separate confirmation input and fails fast if unset.

<!-- include-readme: terraform-azure-pipelines -->
