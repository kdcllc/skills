# azure-rbac-least-privilege

[![skills.sh](https://skills.sh/b/kdcllc/skills)](https://skills.sh/kdcllc/skills/azure-rbac-least-privilege)

Offline Azure built-in RBAC role matching for least-privilege recommendations. Give it one or more Azure operations and it ranks the smallest built-in roles that grant all of them, from a checked-in snapshot of role definitions and provider operations.

## Install

```bash
npx skills add kdcllc/skills --skill azure-rbac-least-privilege
```

Pin to a release:

```bash
npx skills add kdcllc/skills#azure-rbac-least-privilege/v1.0.0 --skill azure-rbac-least-privilege
```

In Claude Code or Copilot CLI, the Azure bundle includes this skill:

```text
/plugin marketplace add kdcllc/skills
/plugin install kdcllc-azure@kdcllc
```

## Use it

Ask in plain language for the smallest built-in role that covers one or more Azure operations. The agent runs the offline matcher `scripts/match-roles.js` and reads you the ranked candidates with the snapshot's `lastUpdated` date. Example prompts:

- "Use skill azure-rbac-least-privilege. What should you suggest for Key Vault RBAC using least privilege if I only need secrets read?"
- "Use skill azure-rbac-least-privilege and recommend the smallest built-in role for Microsoft.Storage/storageAccounts/blobServices/containers/blobs/read."
- "Use skill azure-rbac-least-privilege for an AI user that only needs OpenAI chat completions and deployment read."

### One operation

**You say:** "Use skill azure-rbac-least-privilege. Which built-in role gives only Microsoft.Support/services/read?"

**What the agent does:**

1. Takes the permission string as input (SKILL.md, "Inputs").
2. Runs `node scripts/match-roles.js Microsoft.Support/services/read` from the skill folder (SKILL.md, "Install and Run").
3. Keeps only roles that grant the permission, ranks them by `matchingPermissionsTotal` ascending, and flags privileged ones (SKILL.md, "Workflow").
4. Reports the best candidates and the snapshot date, noting the result is guidance, not an enforcement decision (SKILL.md, "Boundaries").

**What you get:** JSON like this (copied from a local run on Node 22; the list is shortened with `...`):

```json
{
  "requestedPermissions": [
    "Microsoft.Support/services/read"
  ],
  "lastUpdated": "2026-04-20T20:59:24.536Z",
  "recommendation": "Top built-in role candidates sorted by least extra permissions first.",
  "matches": [
    {
      "roleName": "Monitoring Metrics Publisher",
      "id": "3913510d-42f4-4e42-8a64-420c390055eb",
      "matchingPermissionsTotal": 16,
      "privileged": false
    },
    {
      "roleName": "Support Request Contributor",
      "id": "cfd33db0-3dd1-45e3-aa9d-cdbdf3b6f24e",
      "matchingPermissionsTotal": 40,
      "privileged": false
    },
    ...
  ]
}
```

The matcher lists up to ten roles. The snapshot changes when it is refreshed, so your numbers may differ.

**Run it yourself:** `node scripts/match-roles.js Microsoft.Support/services/read`

### Several operations at once

**You say:** "Use skill azure-rbac-least-privilege. What is the smallest role that can read and write Microsoft.Web/sites?"

**What the agent does:**

1. Passes both permissions to the matcher: `node scripts/match-roles.js Microsoft.Web/sites/read Microsoft.Web/sites/write` (SKILL.md, "Install and Run").
2. Keeps only roles that grant every requested permission (SKILL.md, "Workflow", step 4).
3. Ranks the rest and marks any role that also grants `Microsoft.Authorization/roleAssignments/write` as privileged (SKILL.md, "Workflow", steps 5 and 6).

**What you get:** the same JSON shape, with only roles that cover both operations. In a local run the first entry was:

```json
{
  "roleName": "Logic Apps Standard Operator (Preview)",
  "id": "b70c96e9-66fe-4c09-b6e7-c98e69c98555",
  "matchingPermissionsTotal": 77,
  "privileged": false
}
```

**Run it yourself:** `node scripts/match-roles.js Microsoft.Web/sites/read Microsoft.Web/sites/write`

## Commands

Run from this folder with Node.js 18+. There are no dependencies to install.

Run a match:

```bash
node scripts/match-roles.js Microsoft.Support/services/read
```

Validate the offline corpus and matcher (about 40 seconds):

```bash
node scripts/validate.js
```

Refresh the snapshot from Azure (needs `az login`); see [references/DATA-REFRESH.md](references/DATA-REFRESH.md):

```bash
scripts/generate-json.sh
```

## Boundaries

This skill:
- ✅ Matches offline built-in roles from checked-in snapshots
- ✅ Ranks by least-privilege (smallest matching permissions total first)
- ✅ Flags roles that grant `Microsoft.Authorization/roleAssignments/write`
- ❌ Does **not** call Azure APIs at runtime
- ❌ Does **not** generate custom role JSON
- ❌ Does **not** reason about scope, PIM, ABAC, deny assignments, or governance

For full details, see [SKILL.md](SKILL.md). Release history is in [CHANGELOG.md](CHANGELOG.md).
