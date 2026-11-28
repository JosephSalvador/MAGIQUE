# Deployment, Infrastructure & Disaster Recovery Specification
## Magique Business Operating System (MBOS)

| Document Control Field | Value |
| :--- | :--- |
| **Document ID** | `DOC-MBOS-008` |
| **Document Title** | Deployment, Infrastructure & Disaster Recovery Specification |
| **Version** | `2.0.0` |
| **Status** | `Approved — Official Baseline` |
| **Classification** | `Confidential / Internal DevOps & Engineering` |
| **SDLC Phase** | `Phase 3 & 4: Infrastructure Design, CI/CD & Operations` |
| **Effective Date** | `2026-11-24` |
| **Prepared By** | `DevOps & Infrastructure Engineering Team` |
| **Parent Document** | [`DOC-MBOS-000` — Master System Documentation](../PROJECT_DOCUMENTATION.md) |

---

## 1. Environment Topology

MBOS supports **three standardized deployment topologies** sharing identical container images and configuration contracts:

| Environment | Frontend Hosting | Backend Runtime | Database | Object Storage |
| :--- | :--- | :--- | :--- | :--- |
| **Local Development** | `flutter run -d chrome` / `windows` | Local `dotnet run` (Swagger enabled at `/`) | Local Docker `postgres:16-alpine` (`backend/docker-compose.yml`) + pgAdmin (`:5050`) | Local `/wwwroot/uploads` |
| **Cloud Production (Primary)** | **Cloudflare Pages** (`https://magique.joberthix.xyz`) | **Azure Container Apps** (`mbos-prod-rg / magique-api` at `https://magique-api.joberthix.xyz`) | **Azure Database for PostgreSQL Flexible Server** (`mbos-pg-db-4995`, SSL Required) | **Cloudflare R2** (`mbos-media`, public CDN `https://magique-media.joberthix.xyz`) |
| **Self-Hosted Linux VPS (Portable)** | Cloudflare Pages or Static Host | Docker Compose (`backend/docker-compose.prod.yml`) + **Caddy 2** automatic HTTPS (`backend/Caddyfile`) | Containerized `postgres:16-alpine` (port 5432 **not** exposed publicly) | Cloudflare R2 or local Docker volume (`mbos_uploads`) |

---

## 2. Containerization & Build Specification

### 2.1 Backend Docker Image (`backend/Dockerfile`)
- **Multi-stage Build:**
  - Stage 1 (`mcr.microsoft.com/dotnet/sdk:10.0`): Restores and publishes `Magique.Api.csproj` in `Release` mode.
  - Stage 2 (`mcr.microsoft.com/dotnet/aspnet:10.0`): Minimal runtime image exposing port `8080`, running as non-root `USER app` with writable `/app/wwwroot/uploads`.
- **Reverse Proxy (`backend/Caddyfile`):** Terminates automatic TLS certificates for `{$API_DOMAIN}` with `encode zstd gzip` compression proxying to `api:8080`.
- **Azure Provisioning Script:** `deploy/azure/setup-azure.ps1` automates initial Azure Resource Group, Container Apps environment, and PostgreSQL provisioning.

---

## 3. Configuration & Secrets Contract

All secrets are injected exclusively via environment variables / Azure Container App secrets / GitHub Secrets — **never committed to Git** (reference template: `backend/.env.example`).

| Environment Variable | Required (Prod) | Default / Format | Purpose |
| :--- | :---: | :--- | :--- |
| `ConnectionStrings__DefaultConnection` | **Yes** | `Host=...;Database=magique_business_os;...;SSL Mode=Require` | PostgreSQL 16 connection string. API refuses to start in non-Dev if omitted. |
| `JwtSettings__Secret` | **Yes** | $\ge 64$ random characters (min 32 enforced) | HMAC signing secret for JWT Bearer tokens. |
| `JwtSettings__Issuer` / `Audience` | No | `MagiqueBusinessOS` / `MagiqueClients` | Token issuer & audience validation claims. |
| `JwtSettings__ExpiryMinutes` | No | `15` | Short-lived access token lifetime. |
| `Cors__AllowedOrigins` | No | `https://magique.joberthix.xyz` | Comma-separated strict origin allowlist. |
| `Seed__EnableInitialSeed` | No | `false` (Production) | Guards demo/master seed execution (`Seed:InitialPassword`, `Seed:InitialPin`). |
| `Storage__Provider` | No | `R2` (or `Local` in dev) | Selects Cloudflare R2 vs. local disk storage. |
| `Storage__R2__Endpoint` / `AccessKeyId` / `SecretAccessKey` / `BucketName` / `PublicBaseUrl` | **Yes (if R2)** | Cloudflare R2 S3 credentials | Media bucket configuration for Master & Damage photos. |

---

## 4. CI/CD Pipelines (GitHub Actions)

All production releases are fully automated with mandatory test gates before deployment:

```mermaid
flowchart LR
    subgraph BackendCI[".github/workflows/deploy-backend-azure.yml"]
        B1["Push to main\n(backend/**)"] --> B2["dotnet test\nRelease Mode"]
        B2 --> B3["Docker Build & Push\nghcr.io/.../magique-api"]
        B3 --> B4["Azure Container Apps\nRevision Update"]
        B4 --> B5["Verify Live\nGET /health"]
    end

    subgraph WebCI[".github/workflows/deploy-web-cloudflare.yml"]
        W1["Push to main\n(lib/**, web/**)"] --> W2["flutter analyze &\nflutter test"]
        W2 --> W3["flutter build web\n--dart-define=API_URL=..."]
        W3 --> W4["Wrangler Deploy\nCloudflare Pages"]
        W4 --> W5["Verify Live\nHTTP 200"]
    end
```

1. **Backend Pipeline (`deploy-backend-azure.yml`):**
   - Triggers on changes to `backend/**` on `main` or manual `workflow_dispatch`.
   - Runs full `.NET 10` test suite (`dotnet test backend/Magique.Backend.slnx --configuration Release`).
   - Builds and pushes Docker image tagged with `:latest` and `:<git-sha>` to GitHub Container Registry (`ghcr.io`).
   - Deploys new revision to Azure Container App `magique-api` and polls `https://magique-api.joberthix.xyz/health`.
2. **Flutter Web Pipeline (`deploy-web-cloudflare.yml`):**
   - Triggers on changes to `lib/**`, `web/**`, `assets/**`, `pubspec.*`.
   - Runs `flutter analyze --no-fatal-infos` and `flutter test`.
   - Compiles release web bundle with `--dart-define=API_URL=https://magique-api.joberthix.xyz`.
   - Deploys to Cloudflare Pages project `magique-business-os` and verifies live availability.

---

## 5. Local Developer Quickstart Commands

### 5.1 Start PostgreSQL & Backend API
```powershell
# 1. Start local PostgreSQL 16 + pgAdmin
docker compose -f backend/docker-compose.yml up -d

# 2. Run .NET 10 API (auto-migrates & seeds dev data; Swagger at http://localhost:5000/)
dotnet run --project backend/src/Magique.Api/Magique.Api.csproj
```

### 5.2 Run Flutter Client
```powershell
# Install packages
flutter pub get

# Run Web client (pointing to local API)
flutter run -d chrome --dart-define=API_URL=http://localhost:5000

# Build Windows Desktop executable
flutter build windows --release --dart-define=API_URL=https://magique-api.joberthix.xyz

# Build Android APK
flutter build apk --release --dart-define=API_URL=https://magique-api.joberthix.xyz
```

---

## 6. Automated Backup & Disaster Recovery (DR)

*Workflow:* `.github/workflows/backup-postgres-r2.yml`

### 6.1 Daily Encrypted Off-Site Backup Protocol
- **Schedule:** Daily at `00:00 UTC` (`03:00 EAT`) + on-demand `workflow_dispatch`.
- **Network Security:** Temporarily opens an Azure PostgreSQL firewall rule exclusively for the GitHub Actions runner's ephemeral public IP and unconditionally deletes the rule in an `always()` cleanup step.
- **Encryption Standard:**
  ```bash
  pg_dump "$DATABASE_URL" --no-owner --no-acl \
    | gzip -9 \
    | openssl enc -aes-256-cbc -salt -pbkdf2 -iter 100000 -pass env:BACKUP_KEY \
    > "mbos_backup_${TIMESTAMP}.sql.gz.enc"
  ```
- **Off-Site Destination:** Uploaded to Cloudflare R2 bucket `mbos-backups/daily/`.

### 6.2 Disaster Recovery Restore Procedure
1. Retrieve target encrypted dump from Cloudflare R2 (`aws s3 cp s3://mbos-backups/daily/<file> . --endpoint-url $R2_ENDPOINT`).
2. Decrypt and decompress into a clean PostgreSQL 16 instance:
   ```bash
   openssl enc -d -aes-256-cbc -pbkdf2 -iter 100000 -pass env:BACKUP_KEY -in mbos_backup.sql.gz.enc \
     | gunzip \
     | psql "$TARGET_DATABASE_URL"
   ```
3. Start the `.NET 10` API container; verify `GET /health` and execute `GET /api/v1/audit/verify-integrity` to confirm post-restore cryptographic ledger integrity.

---

## 7. Revision History

| Version | Date | Author | Summary of Changes |
| :--- | :--- | :--- | :--- |
| `1.0.0` | `2026-11-24` | DevOps & Infrastructure Team | Initial official deployment, Azure/Cloudflare/VPS infrastructure, CI/CD, and AES-256 DR specification. |
