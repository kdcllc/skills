# greek-to-hebrew

Traces a New Testament Greek word to the Hebrew words behind its Old Testament uses, through the Septuagint (LXX), using only free web-based tools. Use it for a NT word study, a Strong's number, a Greek-to-Hebrew bridge, a first mention, or a NT quotation or allusion of the OT. The result is a transparent, context-aware study with a stated confidence level, not an etymological shortcut.

## How it works

```mermaid
flowchart TD
    A["Prompt: NT reference and target word"] --> B["Identify NT Greek word and G-number"]
    A -. "English word only" .-> Q["Ask for a verse, or propose one and confirm"]
    Q -.-> B
    B --> C["Greek lexical range: HELPS, Thayer's"]
    C --> D["Locate word in LXX via Blue Letter Bible"]
    D --> E{"Word occurs in LXX?"}
    E -- "no" --> F["Bridge fails: fall back to lexicon Hebrew, cognates, thematic method"]
    E -- "yes" --> G["Read Hebrew behind first mention and 3-5 occurrences"]
    G --> H["Resolve multiple Hebrew equivalents"]
    F --> I["Corroborate and assign confidence"]
    H --> I
    I --> J["Interpret in context"]
    J --> K["Word Trace report"]
```

1. Give the NT reference and the target English word, Greek lemma, or Greek Strong's number. If you give only an English word, the skill asks for a verse or proposes one and confirms.
2. The skill identifies the Greek word in the verse interlinear and confirms its `G{number}` with a Greek lexicon.
3. It reads the Greek lexical range and checks HELPS and Thayer's for a named Hebrew equivalent, recorded as a hypothesis.
4. It searches Blue Letter Bible's LXX concordance for the occurrences and the first mention. If the word is not in the LXX, it says so plainly and falls back to lexicon equivalents, Greek cognates, and thematic tracing.
5. It reads the Hebrew behind the first mention and at least 3-5 representative occurrences, then tabulates the Hebrew equivalents instead of assuming a single one.
6. It corroborates with independent support, states one confidence level (high, moderate, or tentative), and interprets the NT and OT passages in context.
7. You receive a `## Word Trace` report with a table of LXX references, the Hebrew behind each, confidence, alternatives, first-mention observation, and sources checked.

<!-- include-readme: greek-to-hebrew -->
