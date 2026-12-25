# Methodology

All figures were taken on 2026-12-25 with read-only commands. Only aggregates are published.

| Repository | Commit SHA |
| --- | --- |
| fin-app | `377b799c6691bc177dded509e5da822329c15cc5` |
| moedim-book-platform | `62bf636570a1c8908fb0c632b7711764273f186f` |

## Definitions

- Dates from git are committer dates. A lightweight tag takes the date of the commit it points to.
- A 21-day window is 21 consecutive calendar days, counting the first and last day.
- A release count means `v*` tags. The fin-app tags are lightweight tags, which carry no git signature, so the case study does not call the releases signed.
- Goal folders, the manifest and the telemetry log are local files in the checkout measured; a fresh clone may not contain them.
- The telemetry log keeps growing, so the script stops at the last event present on 2026-12-25. Token fields are running totals for one transcript, so only the last total for each main session or subagent is added up.

## fin-app

Run these from `<fin-app checkout>`.

### Commit SHA measured

Command:

```bash
git rev-parse HEAD
```

Output:

```text
377b799c6691bc177dded509e5da822329c15cc5
```

### Commit count

Command:

```bash
git rev-list --count 377b799c6691bc177dded509e5da822329c15cc5
```

Output:

```text
416
```

### First and latest commit date

Command:

```bash
git log --format=%cs 377b799c6691bc177dded509e5da822329c15cc5 | sort | sed -n '1p;$p'
```

Output:

```text
2026-07-28
2026-12-25
```

### Agent-kit goal folders

Command:

```bash
find _memory/work/goals -mindepth 1 -maxdepth 1 -type d | wc -l
```

Output:

```text
12
```

### Agent-kit version and enabled options

Command:

```bash
grep -E '"(kitVersion|primary|loop|research|hook_telemetry|kit_guard)":' orchestration-kit.manifest.json
```

Output:

```text
  "kitVersion": "2.8.0",
  "primary": "claude-code",
    "hook_telemetry": false,
    "kit_guard": true,
    "loop": true,
    "research": true,
      "hook_telemetry": false,
      "kit_guard": true,
      "loop": true,
      "research": true,
    "primary": "claude-code",
```

### Release tag count

Command:

```bash
git tag --merged 377b799c6691bc177dded509e5da822329c15cc5 -l 'v*' | wc -l
```

Output:

```text
53
```

### First and latest release tag date

Command:

```bash
git for-each-ref --merged=377b799c6691bc177dded509e5da822329c15cc5 --format='%(creatordate:short)' 'refs/tags/v*' | sort | sed -n '1p;$p'
```

Output:

```text
2026-11-28
2026-12-25
```

### Most tags in a 21-day window (count, window start)

Command:

```bash
git for-each-ref --merged=377b799c6691bc177dded509e5da822329c15cc5 --format='%(creatordate:short)' 'refs/tags/v*' | python3 -I -c "
import sys, datetime as d
days = [d.date.fromisoformat(x) for x in sys.stdin.read().split()]
n, start = max((sum(0 <= (y - x).days < 21 for y in days), x) for x in days)
print(n, start)
"
```

Output:

```text
52 2026-12-05
```

### Release tag object type

Command:

```bash
git for-each-ref --merged=377b799c6691bc177dded509e5da822329c15cc5 --format='%(objecttype)' 'refs/tags/v*' | sort | uniq -c
```

Output:

```text
     53 commit
```

## moedim-book-platform

Run these from `<moedim-book-platform checkout>`.

### Commit SHA measured

Command:

```bash
git rev-parse HEAD
```

Output:

```text
62bf636570a1c8908fb0c632b7711764273f186f
```

### Commit count

Command:

```bash
git rev-list --count 62bf636570a1c8908fb0c632b7711764273f186f
```

Output:

```text
98
```

### First and latest commit date

Command:

```bash
git log --format=%cs 62bf636570a1c8908fb0c632b7711764273f186f | sort | sed -n '1p;$p'
```

Output:

```text
2026-12-09
2026-12-24
```

### Agent-kit goal folders

Command:

```bash
find _memory/work/goals -mindepth 1 -maxdepth 1 -type d | wc -l
```

Output:

```text
3
```

### Agent-kit version and enabled options

Command:

```bash
grep -E '"(kitVersion|primary|loop|research|hook_telemetry|kit_guard)":' orchestration-kit.manifest.json
```

Output:

```text
  "kitVersion": "2.7.2",
  "primary": "claude-code",
    "hook_telemetry": true,
    "kit_guard": true,
    "loop": true,
    "research": true,
      "hook_telemetry": true,
      "kit_guard": true,
      "loop": true,
      "research": true,
    "primary": "claude-code",
```

### Release tag count

Command:

```bash
git tag --merged 62bf636570a1c8908fb0c632b7711764273f186f -l 'v*' | wc -l
```

Output:

```text
0
```

### Merged pull requests

Command:

```bash
git log --merges --format=%s 62bf636570a1c8908fb0c632b7711764273f186f | grep -c '^Merge pull request'
```

Output:

```text
15
```

### Telemetry aggregates, including cache hit rate

Command:

```bash
python3 -I - <<'PY'
import json
rows = [json.loads(l) for l in open('_memory/work/hooks/events.jsonl') if l.strip()]
rows = [r for r in rows if r['ts'] <= '2026-12-24T17:08:27Z']
print('events', len(rows))
print('sessions', len({r['session'] for r in rows}))
print('range', min(r['ts'] for r in rows)[:10], max(r['ts'] for r in rows)[:10])
# usage fields are running totals per transcript: keep the last one for each
latest = {}
for r in rows:
    if r['usage_input'] is not None:
        latest[(r['session'], r['agent_id'])] = r
t = {f: sum(r['usage_' + f] or 0 for r in latest.values())
     for f in ('input', 'output', 'cache_write', 'cache_read')}
for f, v in t.items():
    print(f, v)
rate = 100 * t['cache_read'] / (t['input'] + t['cache_write'] + t['cache_read'])
print('cache_hit_rate', format(rate, '.1f') + '%')
PY
```

Output:

```text
events 694
sessions 11
range 2026-12-13 2026-12-24
input 12944
output 4905198
cache_write 26211324
cache_read 938682614
cache_hit_rate 97.3%
```
