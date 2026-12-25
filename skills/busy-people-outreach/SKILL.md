---
name: busy-people-outreach
description: "Write short, specific, human messages that busy people actually answer: the 'one big question' email to an expert or industry leader, a note to the people around a famous person (assistant, team, co-founder), an intro request, a physical letter, a one-time follow-up, and personal messages offering your product to friends, past colleagues and customers who already trust you. Drafts from the user's real details in their own voice, runs a checker for length, single ask, placeholders and stock phrases that read as AI-written, and keeps a simple tracker. Use this whenever the user wants to email, DM or write to an expert, founder, author, investor, influencer or potential mentor, asks how to get a reply from someone busy, wants to tell their network about a new business, or needs a cold or warm outreach message, even if they don't call it outreach."
license: MIT
metadata:
  version: "0.1.1"
  source: "The Diary Of A CEO with Daniel Priestley and Chris Koerner (https://www.youtube.com/watch?v=xxu6uc6Xxdc)"
---

# Asking Busy People (`busy-people-outreach`)

Help someone write a message to a person who gets far more messages than they can answer, or to people who already trust them, in a way that earns a reply. The source advice, from Daniel Priestley and Chris Koerner: **very short, very specific, one question, a real reason why *them*, written by an actual human.** Chris deletes anything obviously AI-written, "short, long, I'm out", but answers a rambling, typo-filled email with a real story that ends in a question.

So there's a tension at the heart of this skill: you are an AI helping write messages that must not read like AI. Resolve it by doing the thinking (picking the one question, finding the true reason why this person, cutting) and leaving the voice to the user: use their words and details, write plainly, and tell them to retype it in their own style before sending. Read `references/source-notes.md` for the speakers' exact points with timestamps.

## Which message is this?

| Situation | Message | Notes |
|---|---|---|
| A question an expert could answer in seconds | **One big question** | Two to four sentences. The core of this skill. |
| The person is famous or unreachable | **Gatekeeper note** to one of "the 10 people around them" | Ask how best to approach, not for the favor itself. |
| You want an introduction (investor, partner, customer) | **Intro request** to someone who knows both sides | Include a forwardable two-line blurb they can paste. |
| A personal touch matters, or email is swamped | **Physical letter** | Still one page, one ask. The host credits a letter as "pivotal" to his career. |
| No reply after about a week | **One follow-up** | One or two lines, then stop. |
| Telling people who know you about a new offer | **Warm messages** | Personal messages first, then one honest post. |

If the user really wants "a mentor", mention briefly that the speakers think mentors are optional and often a way to put things off. What's valuable is a specific answer or a specific introduction, so steer toward one of the messages above.

## What to gather first

Ask only for what's missing, in one batch:

1. **Who**, and what you know about their work: the post, book, video or talk that's relevant.
2. **The one question.** Help them narrow it down: what decision are they stuck on that this person has already made? An either/or form ("A or B?") is easiest to answer.
3. **Why them, truthfully.** What they've read, bought, used or done because of this person. Only real things. A made-up "I loved your book" is the fastest way to lose the trust this kind of message depends on.
4. **One line of context:** what they're building and the one fact that makes the question concrete (numbers help).
5. **The channel:** email, LinkedIn or X DM, Instagram, letter. And a sample of how they write, if they'll share one (a past email or post), so you can match it.

## How to write it

- **Open with why them or with the question.** Don't open with "My name is…" or pleasantries.
- **One ask.** Make it answerable in under a minute. Never "can I pick your brain" or "hop on a call".
- **Reciprocity, if it's true:** "I read X and did Y", "I started this because of your episode on Z".
- **Easy exit:** "If you're too busy, no worries" or Chris's "I'll never bug you again". Keep that promise.
- **Plain words, the user's rhythm.** Contractions and short sentences. No bullets in a personal note, no flattery, no stock phrases.
- **Subject lines** (for email): specific and lowercase-casual beats clever, e.g. "one question about your quiz funnel".

Example of the target, a one-big-question email:

> Subject: one question about Scorecard Marketing
>
> Daniel, I read Scorecard Marketing and built a 12-question quiz for dental clinics. 140 people took it but only 3 booked a call. Would you put the booking offer on the results page or in the follow-up email? Either way, thank you for the book.

### Warm messages (selling to people who trust you)

Daniel and Chris: start with people who know you. Holding back to "protect the relationship" is a disservice if you can actually solve their problem, and the first sale is the hardest.

- Help the user list 20–30 names who have the problem, or know someone who does. Group them: could buy, could refer, could give feedback.
- Write a short personal message *per group*, ready to personalize with one specific line each: what you're doing, who it's for, and one easy ask ("Would this help you, or do you know someone it would?").
- Then one honest public post: what it is, who it's for, how to get in touch. No fake scarcity, no invented results.

## Check every draft

Save the drafts to a file (separate several messages with a line containing only `---`) and run:

```bash
python3 <skill-dir>/scripts/check_ask.py drafts.txt --kind cold   # or warm, gatekeeper, letter
```

It flags: over-length (cold ~90 words, warm ~140, letter ~250), zero or several questions, leftover placeholders, stock phrases ("I hope this finds you well", "pick your brain", "leverage"…), flattery, an opening about yourself, and a cold note with no reason why this person. Fix every FIX item and consider each NOTE. The checker catches patterns, not judgment, so a passing draft can still be generic: reread it as the busy recipient would. When you mention word counts to the user, quote the checker's numbers rather than counting yourself.

## What to hand back

1. The message(s), ready to copy, with a subject line where relevant.
2. One line on *why* it's built this way (the single ask, the reason why them), so they can write the next one themselves.
3. A reminder to retype or adjust it in their own words before sending. That's what makes it read as human, and it's what the recipients in the video say they look for.
4. For more than one recipient, a small tracker saved as `outreach-tracker.md`:

| Person | Channel | Ask | Sent | Follow-up (one, ~7 days) | Reply | What I did with it |
|---|---|---|---|---|---|---|

Suggest that when someone replies, the user writes back later to say what they did with the advice. It's polite, and it's what makes a second reply likely.

## Ground rules

- Never invent shared history, purchases, mutual friends or results. Don't impersonate anyone or write as if from someone else.
- Don't help mass-blast strangers. The approach only works because each message is specific to one person.
- Respect a no or a silence: one follow-up, then stop.
