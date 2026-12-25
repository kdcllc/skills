# busy-people-outreach

Writes short, specific messages that busy people are more likely to answer: a one-question email to an expert, a note to the people around someone famous, an intro request, a letter, a one-time follow-up, or personal messages to people who already trust you. Use it to reach someone busy or to tell your network about a new offer.

## How it works

```mermaid
flowchart TD
    W["Who and which message"] --> G["Gather the one question, why them, context and channel"]
    G --> D["Draft from your real details"]
    D --> C["check_ask.py checker"]
    C --> X{"FIX items?"}
    X -- "yes" --> D
    X -- "no" --> H["Message, why it is built that way, retype reminder"]
    H --> T["outreach-tracker.md for more than one recipient"]
```

1. The agent picks the kind of message that fits the situation and asks, in one batch, only for what is missing.
2. It drafts from your real details with one ask and an easy exit. It never invents shared history, purchases or results.
3. It runs `scripts/check_ask.py` on the draft for length, a single question, leftover placeholders, stock phrases, flattery and similar patterns, and fixes every FIX item.
4. It hands back the message ready to copy, with a subject line where relevant and one line on why it is built that way.
5. It reminds you to retype or adjust the message in your own words before sending.
6. For more than one recipient, it saves a tracker as `outreach-tracker.md`, with one follow-up after about a week.

<!-- include-readme: busy-people-outreach -->
