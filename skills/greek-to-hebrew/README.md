# greek-to-hebrew

[![skills.sh](https://skills.sh/b/kdcllc/skills)](https://skills.sh/kdcllc/skills/greek-to-hebrew)

Traces a New Testament Greek word to the Old Testament Hebrew words behind it through the Septuagint (LXX), using free web tools. Use it for Bible word studies, Strong's number lookups, LXX occurrences, first mentions, or NT quotations and allusions of the OT.

## Install

```bash
npx skills add kdcllc/skills --skill greek-to-hebrew
```

That works for Claude Code, Cursor, GitHub Copilot, Codex, Windsurf, Gemini CLI and any other agent that reads skills. Add `-g` to install for your user instead of the current project, or `-a <agent>` to target one agent.

Other ways to install:

| Where | Command |
| --- | --- |
| GitHub CLI (`gh` 2.90+) | `gh skill install kdcllc/skills greek-to-hebrew` |
| Claude Code (whole pack) | `/plugin marketplace add kdcllc/skills` then `/plugin install kdcllc-skills@kdcllc` |
| Copilot CLI (whole pack) | `copilot plugin marketplace add kdcllc/skills` then `copilot plugin install kdcllc-skills@kdcllc` |
| Pin to a release | `npx skills add kdcllc/skills#greek-to-hebrew/vX.Y.Z --skill greek-to-hebrew` ([releases](https://github.com/kdcllc/skills/releases)) |

Every install channel (Codex, Cursor marketplace) is described in the [repository README](https://github.com/kdcllc/skills#install).

## Use it

Give an NT reference and a target word, Greek lemma, or Greek Strong's number. If you give only an English word, the agent asks for a verse. It can give a concise result or a broad survey of LXX equivalents.

Example prompts:

- "Ephesians 2:8 grace"
- "Trace the Greek word in John 1:14 for 'truth' back to the Hebrew."
- "Show the LXX occurrences of G5485 and the Hebrew behind them."

The result is a "Word Trace" with the Greek lemma and Strong's number, LXX count and first mention, a table of Hebrew equivalents, a confidence level, alternatives, and the sources checked. It treats Strong's numbers as lookup keys and the LXX as translation evidence, not proof of equivalence. A first mention is a heuristic only.

### Start from an English word only

**You say:** "Trace 'truth' back to the Hebrew."

**What the agent does:**

1. Sees there is no verse, so it asks for one, or proposes the best-known NT verse that uses the word and asks you to confirm.
2. If the English word could match more than one Greek word in that verse, lists the candidates with glosses and asks which to trace.
3. Then runs the trace as in *Trace a word in a verse* below on the Greek word you chose.

**What you get:** the same "Word Trace" once the verse and Greek word are settled.

### A concise trace from a Strong's number

**You say:** "Show the LXX occurrences of G5485 and the Hebrew behind them, but keep it short."

**What the agent does:**

1. Follows the lookup in *Trace a word in a verse* below, using the Strong's number you gave instead of a verse, and gives a concise result because you asked for one.
2. If the word has no LXX use, says so plainly, then falls back to the Hebrew equivalent the lexicons name, Greek cognates that do occur in the LXX, and thematic tracing.
3. Reports a lower confidence ("tentative") when the word is rare or absent in the LXX.

**What you get:** a shorter "Word Trace" that states the limit of the evidence, plus the sources checked. For G5485 the skill's worked example gives Genesis 6:8 as the first mention.

### Trace a word in a verse

**You say:** "Ephesians 2:8 grace"

**What the agent does:**

1. Opens the BibleHub interlinear for Ephesians 2:8 and records the Greek lemma and its Strong's number (the `G` number), confirmed in a second lexicon.
2. Reads HELPS and Thayer's for a named Hebrew equivalent and keeps it as a hypothesis to test, not as the answer.
3. Searches the LXX in Blue Letter Bible's `G{number}` concordance for the occurrence count and the first mention.
4. Reads the Hebrew behind the first mention and several other LXX verses, tabulates the Hebrew words it finds, and assigns a confidence level.

**What you get:** a "Word Trace" in the format below. Shortened here with `...`; the skill's worked example gives the first mention as Genesis 6:8 and the Hebrew candidate as *chen* (`H2580`).

```markdown
## Word Trace: grace in Ephesians 2:8

- **NT Greek:** ... `G5485`; ...
- **LXX survey:** {verified count}; first mention Genesis 6:8; ...

| LXX OT reference | LXX Greek | Hebrew behind the verse | Strong's | Context note |
|---|---|---|---|---|
| ... | ... | ... | `H...` | ... |

- **Most supported Hebrew equivalent(s):** ...
- **Confidence:** {high / moderate / tentative}; ...
- **Alternatives / limits:** ...
- **Sources checked:** ...
```

## Requirements

- An agent that can fetch web pages
- Network access to Blue Letter Bible, BibleHub, STEP Bible, studybible.info and StudyLight (the skill falls back between them)

## License

CC BY-SA 4.0 (see [LICENSE.txt](LICENSE.txt)), unlike the rest of the pack, which is MIT.

## More

- [SKILL.md](SKILL.md) — the instructions the agent follows
- [CHANGELOG.md](CHANGELOG.md) — release history
- [references/tools.md](references/tools.md) — URL patterns for each tool and a failure playbook
- [references/methodology.md](references/methodology.md) — the research and scholarly caveats behind the method
