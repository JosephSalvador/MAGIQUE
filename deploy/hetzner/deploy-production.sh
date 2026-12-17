#!/usr/bin/env bash
# Run on the server through SSH. Existing Compose configuration and data are retained.
set -euo pipefail
dir="${1:?deployment directory required}"
image="${2:?immutable image required}"
health="${3:?health URL required}"
[[ "$dir" =~ ^/[a-zA-Z0-9_./-]+$ && "$dir" != *..* ]] || exit 2
[[ "$image" =~ ^ghcr\.io/[a-z0-9_./-]+@sha256:[a-f0-9]{64}$ ]] || exit 2
[[ "$health" == "https://api.magiquegroup.com/health" ]] || exit 2
cd "$dir"
test -f docker-compose.prod.yml
test -f .env
base=(docker compose --env-file .env -f docker-compose.prod.yml)
if [[ -f api-image.yml ]]; then base+=(-f api-image.yml); fi
container=$("${base[@]}" ps -q api)
test -n "$container" || { echo "No existing API container. Initial installation requires separate setup."; exit 1; }
previous=$(docker inspect --format '{{.Image}}' "$container")
test -n "$previous"
override=$(mktemp "$dir/.api-release.XXXXXX.yml")
trap 'rm -f "$override"' EXIT
write_override() {
  printf 'services:\n  api:\n    image: %s\n    environment:\n      Storage__DisableUploads: "true"\n' "$1" > "$override"
}
write_override "$image"
docker pull "$image"
deploy=("${base[@]}" -f "$override")
rollback() {
  echo "Restoring previous API image"
  write_override "$previous"
  "${deploy[@]}" up -d --no-deps --no-build api
}
if ! "${deploy[@]}" up -d --no-deps --no-build api; then
  rollback
  exit 1
fi
if ! curl -fsS --retry 12 --retry-delay 5 --retry-all-errors --max-time 15 "$health" >/dev/null; then
  rollback
  exit 1
fi
echo "Production API health check passed"
mv "$override" "$dir/api-image.yml"
