# autonomous-parallel-delivery

Applies session rules for feature delivery: resolve low-risk questions with a sensible default and report the decision, split independent work across agents where the environment supports it, and keep token cost down without cutting validation. Use it when you ask for a feature to be built or completed with minimal follow-up questions, maximum useful parallelism and controlled token cost. Do not use it when you want to approve every decision first, for a single quick edit, or when the work needs credentials or irreversible actions that have not been approved.

## How it works

```mermaid
flowchart TD
    A["You ask to build or complete a feature"] --> B["Decompose into independent streams"]
    B --> C["Delegate streams to workers that are actually available"]
    C --> D{"Question or ambiguity arises?"}
    D -- "Low risk and within authority" --> E["Pick best default and note Decision, Reason, Other options"]
    D -- "Blocking, consequential, irreversible or needs approval" --> F["Stop and ask you"]
    E --> G["Integrate outputs, run end-to-end checks"]
    F --> G
    G --> H["Final report: Delivered, Validated, Decisions and alternatives, Outstanding issues"]
```

1. You ask for a feature with few follow-up questions. The rules apply for the rest of the active session unless you override them; the skill does not claim to persist across sessions.
2. It decomposes the work into independent streams such as requirements, implementation, tests, documentation and review.
3. It assigns streams to as many agents as are usefully supported, never claiming agents were launched unless they were, and keeps dependent work sequential.
4. For low-risk ambiguities it applies the best-supported default and tells you the decision and alternatives in the format **Decision / Reason / Other options**.
5. It asks you only when a decision is genuinely blocking, materially consequential, irreversible, or needs explicit approval or user-only information.
6. It integrates outputs, resolves conflicts and runs end-to-end checks, without cutting validation to save tokens.
7. At completion it reports Delivered, Validated, Decisions and alternatives, and Outstanding issues, omitting empty sections.

<!-- include-readme: autonomous-parallel-delivery -->
