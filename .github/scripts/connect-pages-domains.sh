#!/usr/bin/env bash
set -euo pipefail
if [[ -z "${DNS_TOKEN:-}" ]]; then
  echo "::warning::CLOUDFLARE_DNS_TOKEN is required to connect custom domains."
  exit 0
fi
: "${PAGES_TOKEN:?Pages token required}" "${ACCOUNT_ID:?Account ID required}"
cf() {
  local token="$1" method="$2" url="$3"
  shift 3
  curl --fail-with-body -sS -X "$method" -H "Authorization: Bearer $token" \
    -H 'Content-Type: application/json' "$@" "$url" | jq -e 'if .success then . else error("Cloudflare API request failed") end'
}
zone=$(cf "$DNS_TOKEN" GET 'https://api.cloudflare.com/client/v4/zones?name=magiquegroup.com' | jq -er 'if (.result|length)==1 then .result[0].id else error("Expected one zone") end')
for spec in 'magique-group-production app.magiquegroup.com' 'magique-group-clients-production clients.magiquegroup.com'; do
  read -r project domain <<< "$spec"
  base="https://api.cloudflare.com/client/v4/accounts/$ACCOUNT_ID/pages/projects/$project"
  target=$(cf "$PAGES_TOKEN" GET "$base" | jq -er '.result.subdomain')
  [[ "$target" == *.pages.dev ]] || exit 1
  attached=$(cf "$PAGES_TOKEN" GET "$base/domains" | jq -r --arg d "$domain" '[.result[] | select(.name==$d)] | length')
  if [[ "$attached" == 0 ]]; then
    cf "$PAGES_TOKEN" POST "$base/domains" --data "$(jq -nc --arg name "$domain" '{name:$name}')" >/dev/null
  fi
  records="https://api.cloudflare.com/client/v4/zones/$zone/dns_records"
  existing=$(cf "$DNS_TOKEN" GET "$records?name=$domain" | jq '[.result[] | select(.type=="A" or .type=="AAAA" or .type=="CNAME")]')
  if [[ "$(jq 'length' <<< "$existing")" == 0 ]]; then
    cf "$DNS_TOKEN" POST "$records" --data "$(jq -nc --arg name "$domain" --arg content "$target" '{type:"CNAME",name:$name,content:$content,proxied:true,ttl:1}')" >/dev/null
  else
    jq -e --arg target "$target" 'length==1 and .[0].type=="CNAME" and (.[0].content|rtrimstr("."))==$target' <<< "$existing" >/dev/null || {
      echo "Conflicting DNS record for $domain; refusing to overwrite"; exit 1;
    }
  fi
  echo "Connected $domain to $project"
done
