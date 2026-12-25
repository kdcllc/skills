# azure-rbac-least-privilege

This skill recommends the least-privilege Azure built-in RBAC roles for one or more requested operations, using an offline snapshot of role definitions and provider operations. Use it when asked what role to assign, how to minimize Azure permissions, or which built-in role is the smallest safe match for a service principal, managed identity, app, or CI/CD job. It does not generate custom roles or reason about scope, PIM, ABAC or deny assignments.

## How it works

```mermaid
flowchart TD
    A["Ask for the smallest role for Azure permission strings"] --> B["Input: one or more permissions, e.g. Microsoft.Support/services/read"]
    B --> C["node scripts/match-roles.js"]
    C --> D["Load roles-extended.json and permissions.json.gz, or an unpacked permissions.json"]
    D --> E["Evaluate actions, notActions, dataActions, notDataActions"]
    E --> F["Keep roles granting every requested permission"]
    F --> G["Rank by matchingPermissionsTotal ascending"]
    G --> H["Flag roles with roleAssignments/write as privileged"]
    H --> I["Output: ranked candidates, flag, custom-role guidance if none"]
```

1. Ask for a role recommendation and supply one or more Azure permission strings, such as `Microsoft.Support/services/read`.
2. Run the matcher from the skill folder, for example `node scripts/match-roles.js Microsoft.Support/services/read`; it needs Node.js 18+ and runs offline against the checked-in snapshot.
3. It loads `references/data/roles-extended.json` and `references/data/permissions.json.gz` (or an unpacked `references/data/permissions.json` when present) and evaluates each permission with wildcard allow and deny logic, keeping control-plane and data-plane checks separate.
4. It keeps only roles that grant every requested permission and ranks them by `matchingPermissionsTotal` ascending.
5. It flags roles that also grant `Microsoft.Authorization/roleAssignments/write` as privileged.
6. The output is ranked candidates with `matchingPermissionsTotal`, the privileged flag, and custom-role guidance when no built-in role covers every permission; report the snapshot's `lastUpdated` with each recommendation.

<!-- include-readme: azure-rbac-least-privilege -->
