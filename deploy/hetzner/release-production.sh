#!/usr/bin/env bash
set -euo pipefail
dir="${1:?}"
image="${2:?}"
bundle="${3:?}"
[[ "$dir" =~ ^/[a-zA-Z0-9_./-]+$ && "$dir" != *..* ]] || exit 2
[[ "$bundle" == "$dir"/.release-* ]] || exit 2
[[ "$image" =~ ^ghcr\.io/[a-z0-9_./-]+@sha256:[a-f0-9]{64}$ ]] || exit 2
test -d "$bundle"
export DOCKER_CONFIG
DOCKER_CONFIG=$(mktemp -d)
trap 'rm -rf "$DOCKER_CONFIG" "$bundle"' EXIT
mapfile -t registry < "$bundle/registry.secret"
test "${#registry[@]}" -eq 2
printf '%s' "${registry[1]}" | docker login ghcr.io -u "${registry[0]}" --password-stdin >/dev/null
unset registry
if [[ -f "$bundle/private-files.env" ]]; then
  install -m 600 "$bundle/private-files.env" "$dir/private-files.env.new"
  mv "$dir/private-files.env.new" "$dir/private-files.env"
fi
if [[ ! -e "$dir/.env" ]]; then
  bash "$bundle/bootstrap-production.sh" "$dir" "$image" "$bundle"
else
  bash "$bundle/deploy-production.sh" "$dir" "$image" https://api.magiquegroup.com/health
fi
