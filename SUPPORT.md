# Support

## Free support

Open a [GitHub issue](https://github.com/kdcllc/skills/issues). Free support is best effort, has no SLA and is public, so leave out secrets and private data.

## Team support retainer

The retainer adds:

- upgrade help across agent-kit releases
- a version-pinning policy
- private Q&A in a private channel
- a response SLA

[Join the waitlist](https://kingdavidconsulting.com/agent-kit) to ask about it. [COMMERCIAL.md](COMMERCIAL.md) lists all the options.

## Security issues

Do not open a public issue. Report the problem through [GitHub private vulnerability reporting](https://github.com/kdcllc/skills/security/advisories/new), which creates a private security advisory.

## Supported versions

Each skill is versioned on its own, so this policy applies per skill.

| Release line | Support |
|--------------|---------|
| Latest minor | Fixes |
| The minor before the latest | Security and critical fixes |
| Older lines | Unsupported |

To pin a release, add `#<skill>/vX.Y.Z` to the source, as described in [Versions](README.md#versions):

```bash
npx skills add kdcllc/skills#<skill>/vX.Y.Z --skill <skill>
```

Each skill's `CHANGELOG.md`, next to its `SKILL.md` in `skills/<skill>/`, is the source of truth for its releases.
