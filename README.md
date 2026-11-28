# Magique Business OS (MBOS)

> **Enterprise Multi-Subsidiary Asset Tracking, Bar Inventory Control, Corporate Billing & Zero-Trust Audit Platform**  
> Developed for **Magique Group / Magical Network**.

---

## 🛠 Official Enterprise Tech Stack

| Layer | Technology | Deployment & Execution Profile |
| :--- | :--- | :--- |
| **Frontend (UI / Client)** | **Flutter (Dart 3.5+)** | • **Web:** Cloudflare Pages (`https://magique.joberthix.xyz`)<br>• **Desktop:** Windows (`.exe`) with native Spooler/TCP thermal printing & USB HID barcode scanner wedge<br>• **Mobile:** Android (`.apk`) with camera QR & offline sync queue<br>• **Localization:** Bilingual English & Kiswahili runtime switching |
| **Backend (API & Logic)** | **C# .NET 10 (ASP.NET Core)** | • Clean Architecture (`Domain`, `Application`, `Infrastructure`, `Api`) + MediatR CQRS & FluentValidation<br>• **Real-Time Push:** Server-Sent Events (SSE) with 25s heartbeats + background scheduler<br>• **Security:** PBKDF2 passwords, **Argon2id** 4-digit Step-Up PINs, Refresh Token Rotation (RTR), real-time `SecurityStamp` revocation, PBAC (`33` permissions), SHA-256 hash-chained audit ledger |
| **Database** | **PostgreSQL 16+** | • **Cloud:** Azure Database for PostgreSQL Flexible Server (SSL Required) + daily AES-256 encrypted backups to R2<br>• **Local / VPS:** Docker (`postgres:16-alpine`) + Caddy 2 automatic HTTPS<br>• **Concurrency & Sequences:** Native `xmin` optimistic concurrency & atomic invoice/staff code sequences |
| **Media / Object Storage** | **Cloudflare R2** | Encrypted S3-compatible object storage for Master Photos, damage evidence, and daily encrypted DB backups (with local filesystem fallback for development). |

---

## 📚 Official SDLC Documentation Suite

Start with the **Master System Documentation**, which summarizes each domain and links to the dedicated official specification documents used across software planning, architectural design, implementation, deployment, and QA:

- 📘 **[`DOC-MBOS-000` — PROJECT_DOCUMENTATION.md](./PROJECT_DOCUMENTATION.md)** — **Master System Documentation & Official Index**
- 📄 **[`DOC-MBOS-001` — Software Requirements Specification (SRS)](./docs/01_SYSTEM_REQUIREMENTS_SPECIFICATION.md)** — Stakeholders, 11 personas, functional & non-functional requirements
- 🏛 **[`DOC-MBOS-002` — System Architecture Design (SAD)](./docs/02_SYSTEM_ARCHITECTURE_DESIGN.md)** — Multi-tier topology, .NET 10 Clean Architecture, Flutter 4-layer UI & ADRs
- 🗄 **[`DOC-MBOS-003` — Data Model & Database Design](./docs/03_DATA_MODEL_AND_DATABASE_DESIGN.md)** — 6 schema domains, 31 PostgreSQL entities, ERD & concurrency controls
- 🔌 **[`DOC-MBOS-004` — API & Real-Time Interface Specification](./docs/04_API_INTERFACE_SPECIFICATION.md)** — Complete REST endpoints across all 10 controllers & SSE stream contract
- 🔐 **[`DOC-MBOS-005` — Security, IAM, RBAC & Audit Specification](./docs/05_SECURITY_IAM_AND_AUDIT_SPECIFICATION.md)** — 11-role / 33-permission matrix, Step-Up PINs, RTR & SHA-256 audit vault
- ⚙ **[`DOC-MBOS-006` — Operational Modules & SOPs](./docs/06_OPERATIONAL_MODULES_AND_SOPS.md)** — Asset custody, Bar stock & recipe math, Corporate Invoicing & exception playbooks
- 🖨 **[`DOC-MBOS-007` — Hardware Peripherals & Offline Sync](./docs/07_HARDWARE_PERIPHERALS_AND_OFFLINE_SYNC.md)** — Zero-click HID scanners, TSPL/ZPL/PDF labels, ESC/POS receipts & offline sync
- 🚀 **[`DOC-MBOS-008` — Deployment, Infrastructure & DR](./docs/08_DEPLOYMENT_INFRASTRUCTURE_AND_DR.md)** — Local Docker, Azure Container Apps, Cloudflare Pages/R2, VPS + Caddy & DR runbook
- ✅ **[`DOC-MBOS-009` — Quality Assurance & Testing Strategy](./docs/09_QUALITY_ASSURANCE_AND_TESTING_STRATEGY.md)** — CI quality gates, 16 backend xUnit suites & 15 Flutter test suites

---

## ⚡ Quick Start (Local Development)

```powershell
# 1. Start PostgreSQL 16 + pgAdmin
docker compose -f backend/docker-compose.yml up -d

# 2. Run .NET 10 Backend API (Swagger UI at http://localhost:5000/)
dotnet run --project backend/src/Magique.Api/Magique.Api.csproj

# 3. Run Flutter Client
flutter pub get
flutter run -d chrome --dart-define=API_URL=http://localhost:5000
```

> For production deployment, environment secrets, and disaster recovery instructions, see **[`DOC-MBOS-008`](./docs/08_DEPLOYMENT_INFRASTRUCTURE_AND_DR.md)**.
