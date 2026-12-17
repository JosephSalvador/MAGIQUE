#!/usr/bin/env bash
set -euo pipefail
project="${1:?project required}"
[[ "$project" == "magique-group-production" || "$project" == "magique-group-clients-production" ]] || exit 2
: "${CLOUDFLARE_API_TOKEN:?token required}" "${CLOUDFLARE_ACCOUNT_ID:?account required}"
[[ "$CLOUDFLARE_ACCOUNT_ID" =~ ^[a-fA-F0-9]{32}$ ]] || exit 2
base="https://api.cloudflare.com/client/v4/accounts/$CLOUDFLARE_ACCOUNT_ID/pages/projects"
body=$(mktemp)
trap 'rm -f "$body"' EXIT
status=$(curl -sS -o "$body" -w '%{http_code}' -H "Authorization: Bearer $CLOUDFLARE_API_TOKEN" "$base/$project")
if [[ "$status" == 200 ]] && jq -e '.success == true' "$body" >/dev/null; then
  echo "Production project already exists"
  exit 0
fi
[[ "$status" == 404 ]] || { echo "Unable to verify Pages project (HTTP $status)"; exit 1; }
status=$(curl -sS -o "$body" -w '%{http_code}' -X POST \
  -H "Authorization: Bearer $CLOUDFLARE_API_TOKEN" -H "Content-Type: application/json" \
  --data "{\"name\":\"$project\",\"production_branch\":\"main\"}" "$base")
[[ "$status" == 200 || "$status" == 201 ]] && jq -e '.success == true' "$body" >/dev/null || {
  echo "Pages project creation failed (HTTP $status)"; exit 1;
}
echo "Created production project"
