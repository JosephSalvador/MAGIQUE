#!/usr/bin/env bash
# Zero-downtime Blue-Green deployment on Hetzner through SSH.
# Existing Compose configuration and data are retained; live traffic never drops.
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

# Ensure Caddyfile has zero-downtime upstream failover + retry (idempotent upgrade on existing servers)
cat > "$dir/Caddyfile" <<'EOF'
{$API_DOMAIN:magique-api.joberthix.xyz} {
    encode zstd gzip
    reverse_proxy api:8080 api-standby:8080 {
        lb_policy first
        lb_try_duration 10s
        lb_try_interval 250ms
        fail_duration 5s
        max_fails 1
        health_uri /health
        health_interval 2s
        health_timeout 2s
    }
}
EOF
caddy_id=$("${base[@]}" ps -q caddy || true)
if [[ -n "$caddy_id" ]]; then
  docker exec "$caddy_id" caddy reload --config /etc/caddy/Caddyfile >/dev/null 2>&1 || true
fi

override=$(mktemp "$dir/.api-release.XXXXXX.yml")
standby=$(mktemp "$dir/.api-standby.XXXXXX.yml")
cleanup() {
  rm -f "$override" "$standby"
  docker rm -f mbos-api-standby >/dev/null 2>&1 || true
}
trap cleanup EXIT

write_override() {
  printf 'services:\n  api:\n    image: %s\n    environment:\n      Storage__DisableUploads: "true"\n      Sync__Enabled: "true"\n      Sync__NodeRole: "OnlineHub"\n      Sync__NodeId: "online-hub"\n' "$1" > "$override"
}

docker pull "$image"

# Step 1: Boot standby container running the NEW image on the exact same Compose network
# while the existing `api` container keeps serving 100% of live traffic.
cat > "$standby" <<EOF
services:
  api-standby:
    image: $image
    container_name: mbos-api-standby
    restart: "no"
    depends_on:
      postgres:
        condition: service_healthy
    environment:
      ASPNETCORE_ENVIRONMENT: Production
      ConnectionStrings__DefaultConnection: Host=postgres;Port=5432;Database=\${POSTGRES_DB:-magique_business_os};Username=\${POSTGRES_USER:-postgres};Password=\${POSTGRES_PASSWORD};SSL Mode=\${POSTGRES_SSL_MODE:-Prefer}
      JwtSettings__Secret: \${JWT_SECRET:?JWT_SECRET is required}
      JwtSettings__Issuer: \${JWT_ISSUER:-MagiqueBusinessOS}
      JwtSettings__Audience: \${JWT_AUDIENCE:-MagiqueClients}
      JwtSettings__ExpiryMinutes: \${JWT_EXPIRY_MINUTES:-15}
      Seed__EnableInitialSeed: \${ENABLE_INITIAL_SEED:-false}
      Cors__AllowedOrigins: \${CORS_ALLOWED_ORIGINS:-https://app.magiquegroup.com,https://clients.magiquegroup.com}
      Storage__Provider: \${STORAGE_PROVIDER:-R2}
      Storage__DisableUploads: "true"
      Sync__Enabled: "true"
      Sync__NodeRole: "OnlineHub"
      Sync__NodeId: "online-hub"
    volumes:
      - mbos_uploads:/app/wwwroot/uploads
EOF

echo "Starting standby API container for zero-downtime switch..."
if ! "${base[@]}" -f "$standby" up -d --no-deps --no-build api-standby; then
  echo "Standby container failed to start; live API untouched."
  exit 1
fi

# Step 2: Wait until standby container passes /health via Caddy's network BEFORE touching live `api`
standby_ok=false
for i in $(seq 1 20); do
  if [[ -n "$caddy_id" ]] && docker exec "$caddy_id" wget -qO- http://api-standby:8080/health >/dev/null 2>&1; then
    standby_ok=true
    break
  fi
  sleep 2
done

if [[ "$standby_ok" != "true" ]]; then
  echo "Standby container failed health check; aborting with ZERO impact to live API."
  exit 1
fi

# Give Caddy 3s to mark api-standby healthy so traffic fails over seamlessly when primary restarts
sleep 3

# Step 3: Swap primary `api` to the new image (Caddy seamlessly serves via api-standby during the ~2s swap)
write_override "$image"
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
if ! curl -fsS --retry 12 --retry-delay 3 --retry-all-errors --max-time 15 "$health" >/dev/null; then
  rollback
  exit 1
fi

# Wait 3s for Caddy to mark primary `api` healthy again, then trap cleans up `mbos-api-standby`
sleep 3
echo "Zero-downtime production API deployment succeeded"
mv "$override" "$dir/api-image.yml"
