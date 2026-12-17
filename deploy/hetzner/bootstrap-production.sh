#!/usr/bin/env bash
# First installation only. Run from the release bundle transferred over SSH.
set -euo pipefail
dir="${1:?deployment directory required}"
image="${2:?immutable image required}"
bundle="${3:?release bundle required}"
[[ "$dir" =~ ^/[a-zA-Z0-9_./-]+$ && "$dir" != *..* ]] || exit 2
[[ "$image" =~ ^ghcr\.io/[a-z0-9_./-]+@sha256:[a-f0-9]{64}$ ]] || exit 2
test -d "$dir"
test ! -e "$dir/.env" || { echo "Existing environment found; refusing first install"; exit 1; }
test -f "$bundle/owner.secret"
test -f "$bundle/docker-compose.prod.yml"
test -f "$bundle/Caddyfile"
command -v openssl >/dev/null
docker compose version >/dev/null
test -z "$(docker ps -q)" || { echo "Existing containers found; review required"; exit 1; }
umask 077
mapfile -t owner < "$bundle/owner.secret"
test "${#owner[@]}" -eq 2
export OWNER_BOOTSTRAP_PASSWORD="$(printf '%s' "${owner[0]}" | base64 -d)"
export OWNER_BOOTSTRAP_PIN="$(printf '%s' "${owner[1]}" | base64 -d)"
unset owner
test "${#OWNER_BOOTSTRAP_PASSWORD}" -ge 14
[[ "$OWNER_BOOTSTRAP_PIN" =~ ^[0-9]{4}$ ]]
cp "$bundle/docker-compose.prod.yml" "$dir/docker-compose.prod.yml"
cp "$bundle/Caddyfile" "$dir/Caddyfile"
{
  printf 'POSTGRES_PASSWORD=%s\n' "$(openssl rand -hex 32)"
  printf 'JWT_SECRET=%s\n' "$(openssl rand -hex 64)"
  printf 'API_DOMAIN=api.magiquegroup.com\n'
  printf 'CORS_ALLOWED_ORIGINS=https://app.magiquegroup.com,https://clients.magiquegroup.com\n'
  printf 'STORAGE_PROVIDER=Local\nENABLE_INITIAL_SEED=false\n'
} > "$dir/.env"
cat > "$dir/api-image.yml" <<EOF
services:
  api:
    image: $image
    environment:
      Storage__DisableUploads: "false"
      PrivateFiles__Root: /app/private-files
    volumes:
      - mbos_private_files:/app/private-files
volumes:
  mbos_private_files:
EOF
cat > "$bundle/owner-override.yml" <<'EOF'
services:
  api:
    environment:
      OwnerBootstrap__Enabled: "true"
      OwnerBootstrap__Email: josephsalvatory662@gmail.com
      OwnerBootstrap__Password: ${OWNER_BOOTSTRAP_PASSWORD:?owner password required}
      OwnerBootstrap__Pin: ${OWNER_BOOTSTRAP_PIN:?owner PIN required}
EOF
cd "$dir"
base=(docker compose --env-file .env -f docker-compose.prod.yml -f api-image.yml)
docker pull "$image"
"${base[@]}" -f "$bundle/owner-override.yml" up -d --no-build
curl -fsS --retry 24 --retry-delay 5 --retry-all-errors --max-time 15 https://api.magiquegroup.com/health >/dev/null
unset OWNER_BOOTSTRAP_PASSWORD OWNER_BOOTSTRAP_PIN
# Recreate the API without retaining bootstrap credentials in its container environment.
"${base[@]}" up -d --no-build --no-deps --force-recreate api
echo "First installation started. Verify database, HTTPS and owner login before enabling traffic."
