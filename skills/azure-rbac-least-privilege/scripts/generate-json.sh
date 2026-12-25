#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$repo_root"

az provider operation list | gzip -9 -n > references/data/permissions.json.gz
# A previously unpacked copy would shadow the new archive.
rm -f references/data/permissions.json
az role definition list --query "[?roleType=='BuiltInRole'].{id:name,roleName:roleName,permissions:permissions,type:type}" > references/data/roles.json
npm run extend-data

echo "Updated references/data/permissions.json.gz, references/data/roles.json, and references/data/roles-extended.json"
