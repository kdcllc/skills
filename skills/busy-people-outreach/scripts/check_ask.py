#!/usr/bin/env python3
"""Check a short outreach message before it's sent.

Usage:
  python3 check_ask.py message.txt [--kind cold|warm|gatekeeper|letter] [--max-words N]
  echo "text" | python3 check_ask.py - --kind cold

Flags things busy people skim past: too long, more than one question, no question at all,
stock phrases that read as AI-written or generic, flattery, and placeholders left in.
Several messages in one file can be separated by a line containing only '---'.
Exit code 1 if any message has a 'fix' item, so it can be used in a loop.
"""
import argparse
import re
import sys

LIMITS = {"cold": 90, "gatekeeper": 80, "warm": 140, "letter": 250}

# Phrases that make a message read as templated or machine-written. Lowercase, matched as substrings.
STOCK = [
    "i hope this email finds you well", "i hope this finds you well", "i hope you're doing well",
    "i hope you are doing well", "i wanted to reach out", "i am reaching out", "i'm reaching out to",
    "touch base", "circle back", "delve", "leverage", "synergy", "game-changer", "game changer",
    "in today's fast-paced", "i came across your profile", "i'd love to pick your brain",
    "pick your brain", "quick call", "hop on a call", "at your earliest convenience",
    "i look forward to hearing from you", "please don't hesitate", "unlock", "elevate",
    "revolutionize", "cutting-edge", "seamless", "i am writing to", "as a fellow",
    "thank you for your time and consideration", "testament to", "navigate the",
]
FLATTERY = ["huge fan", "biggest fan", "inspiration to", "legend", "genius", "incredible journey",
            "amazing work", "truly inspiring", "so inspiring"]
PLACEHOLDER = re.compile(r"\[[^\]]{1,40}\]|\{\{?[^}]{1,40}\}?\}|<[A-Z][A-Za-z _]{1,30}>|\bXX+\b|TODO|TBD")


def check(text, kind, max_words):
    fixes, notes = [], []
    body = text.strip()
    words = re.findall(r"\b[\w'’-]+\b", body)
    n = len(words)
    limit = max_words or LIMITS[kind]
    if n > limit:
        fixes.append(f"{n} words; aim for {limit} or fewer for a {kind} message. Cut background before the ask.")
    q = body.count("?")
    if q == 0:
        fixes.append("No question mark: end with one clear, easy-to-answer question.")
    elif q > 1 and kind != "letter":
        fixes.append(f"{q} questions: keep one ask so it's easy to answer.")
    low = body.lower()
    stock = [p for p in STOCK if p in low]
    if stock:
        fixes.append("Stock phrases that read as templated or AI-written: " + ", ".join(f'"{p}"' for p in stock))
    flat = [p for p in FLATTERY if p in low]
    if flat:
        notes.append("Flattery instead of relevance: " + ", ".join(f'"{p}"' for p in flat)
                     + ". Say what you read, used or did instead.")
    ph = PLACEHOLDER.findall(body)
    if ph:
        fixes.append("Placeholders left in: " + ", ".join(sorted(set(ph))))
    if body.count("—") >= 2:
        notes.append("Several em dashes; many readers now take them as an AI tell. Consider commas or full stops.")
    if re.search(r"^\s*([-*•]|\d+\.)\s", body, re.M) and kind in ("cold", "gatekeeper"):
        notes.append("Bullet points make a short personal note feel like a pitch deck.")
    first = re.split(r"(?<=[.!?])\s", body, maxsplit=1)[0].lower()
    if re.match(r"(hi|hello|dear|hey)\b[^.!?]*[,!]?\s*(my name is|i am|i'm)\b", first) or first.startswith("my name is"):
        notes.append("Opens with who you are; open with why them, or the question, instead.")
    if kind == "cold" and not re.search(r"\b(read|saw|watched|heard|listened|bought|used|started|tried|your (post|book|video|podcast|episode|talk|article))\b", low):
        notes.append("No sign of why *this* person: mention what of theirs you read, used or acted on (only if true).")
    return n, fixes, notes


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("file", help="text file, or - for stdin")
    ap.add_argument("--kind", choices=list(LIMITS), default="cold")
    ap.add_argument("--max-words", type=int)
    a = ap.parse_args()
    text = sys.stdin.read() if a.file == "-" else open(a.file, encoding="utf-8").read()
    msgs = [m for m in re.split(r"^\s*---\s*$", text, flags=re.M) if m.strip()]
    failed = False
    for i, m in enumerate(msgs, 1):
        n, fixes, notes = check(m, a.kind, a.max_words)
        label = f"Message {i}" if len(msgs) > 1 else "Message"
        print(f"{label}: {n} words, " + ("OK" if not fixes else f"{len(fixes)} to fix"))
        for f in fixes:
            print(f"  FIX  {f}")
        for t in notes:
            print(f"  NOTE {t}")
        failed |= bool(fixes)
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
