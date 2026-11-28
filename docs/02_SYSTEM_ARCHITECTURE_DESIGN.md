# System Architecture Design Document (SAD)
## Magique Business Operating System (MBOS)

| Document Control Field | Value |
| :--- | :--- |
| **Document ID** | `DOC-MBOS-002` |
| **Document Title** | System Architecture Design Document (SAD) |
| **Version** | `2.0.0` |
| **Status** | `Approved — Official Baseline` |
| **Classification** | `Confidential / Internal Engineering & Management` |
| **SDLC Phase** | `Phase 2: System & High-Level Architectural Design` |
| **Effective Date** | `2026-11-24` |
| **Prepared By** | `Lead Systems Architect & Engineering Team` |
| **Parent Document** | [`DOC-MBOS-000` — Master System Documentation](../PROJECT_DOCUMENTATION.md) |

---

## 1. Architectural Vision & Guiding Principles

The **Magique Business Operating System (MBOS)** is architected as a **multi-tenant, security-hardened, cross-platform enterprise platform** built on Clean Architecture and CQRS principles.

### Core Architectural Tenets
1. **Strict Separation of Concerns (Clean Architecture):** Business rules reside in dependency-free Domain and Application layers, completely decoupled from HTTP transport, Entity Framework Core persistence, and external storage providers.
2. **Zero-Trust Server Enforcement:** Client-side UI filtering is purely ergonomic. Every API route independently enforces JWT signature validation, live `SecurityStamp` session verification, and fine-grained Permission-Based Access Control (PBAC).
3. **Non-Repudiation & Immutability:** High-risk operational actions require Step-Up 4-digit PIN signatures (Argon2id) and are chained into a SHA-256 tamper-evident audit ledger.
4. **Multi-Platform Client Uniformity:** A single Flutter (Dart 3.5+) codebase delivers responsive layouts across Web (Chrome/Cloudflare Pages), Windows Desktop (native thermal/label printing & USB scanners), and Android handhelds.

---

## 2. High-Level System Context & Container Topology

```mermaid
flowchart TB
    subgraph Clients["Client Applications (Flutter / Dart 3.5+)"]
        WEB["Web Client\n(Cloudflare Pages: magique.joberthix.xyz)"]
        WIN["Windows Desktop Workstation\n(.exe + Local Spooler / TCP Printers / HID Scanner)"]
        AND["Android Mobile / Handheld\n(.apk + Camera QR + Field Sync)"]
    end

    subgraph Edge["Edge & Ingress Security"]
        CF["Cloudflare DNS / Proxy / TLS"]
        ACA["Azure Container Apps / Caddy Reverse Proxy\n(magique-api.joberthix.xyz)"]
    end

    subgraph Backend[".NET 10 Web API — Clean Architecture"]
        API["Magique.Api\n10 REST Controllers + SSE Stream\nRate Limiting + Security Headers + SecurityStamp Middleware"]
        APP["Magique.Application\nMediatR CQRS Commands/Queries + FluentValidation"]
        DOM["Magique.Domain\n31 Entities + Enums + RolePermissionMatrix"]
        INF["Magique.Infrastructure\nEF Core 9 + Argon2id + PBKDF2 + SSE Broadcaster + Scheduler"]
    end

    subgraph Data["Persistence & Object Storage"]
        PG[("PostgreSQL 16\n(Azure Flexible Server / Docker)\nOptimistic Concurrency (xmin)")]
        R2[("Cloudflare R2 Object Storage\n(Master Photos, Damage Evidence, Encrypted Backups)")]
    end

    WEB & WIN & AND -->|HTTPS REST + SSE| CF --> ACA --> API
    API --> APP --> DOM
    APP --> INF
    INF -->|Npgsql / TLS| PG
    INF -->|S3-Compatible API| R2
```

---

## 3. Backend Clean Architecture (`.NET 10`)

The backend solution (`backend/Magique.Backend.slnx`) targets **`net10.0`** and is partitioned into four projects with strictly inward dependencies:

| Layer / Project | Path | Responsibilities |
| :--- | :--- | :--- |
| **Domain Layer** | `backend/src/Magique.Domain` | Core enterprise entities (31 models), enums, static permission constants (`Permissions.cs`), and `RolePermissionMatrix`. **Zero external NuGet dependencies.** |
| **Application Layer** | `backend/src/Magique.Application` | CQRS use cases via **MediatR** (`Features/Assets`, `Auth`, `Audit`, `Bar`, `Clients`, `Invoices`, `Notifications`, `Organization`, `Settings`, `Users`), DTOs, FluentValidation validators, and abstraction interfaces (`IMagiqueDbContext`, `IFileStorageService`, `IStepUpPinVerifier`, `ISecurityAuditService`, `INotificationService`). |
| **Infrastructure Layer** | `backend/src/Magique.Infrastructure` | `MagiqueDbContext` (EF Core 9 + Npgsql), `Argon2PinHasher`, `Pbkdf2PasswordHasher`, `JwtTokenGenerator`, `PermissionPolicyProvider` & `PermissionAuthorizationHandler`, `R2FileStorageService` / `LocalFileStorageService`, `InvoiceSequenceGenerator`, `EmployeeCodeGenerator`, `NotificationBroadcaster` (SSE channels), and `NotificationSchedulerService` (hosted background service). |
| **API / Presentation Layer** | `backend/src/Magique.Api` | ASP.NET Core HTTP pipeline, 10 REST controllers + `/health` endpoint, `GlobalExceptionMiddleware`, `SecurityStampValidationMiddleware`, IP sliding-window rate limiter, strict CORS policy, security headers, and Swagger/OpenAPI (Development only). |

### 3.1 HTTP Request Pipeline Order (`Program.cs`)
Every incoming HTTP request traverses the following deterministic middleware sequence:
1. `UseForwardedHeaders()` — Resolves client IP behind Cloudflare / Azure Container Apps / Caddy (`ForwardLimit = 2`).
2. `GlobalExceptionMiddleware` — Standardizes unhandled exceptions into structured JSON responses without leaking stack traces.
3. **Security Headers Middleware** — Injects `X-Content-Type-Options: nosniff`, `X-Frame-Options: DENY`, `Referrer-Policy: strict-origin-when-cross-origin`, plus HSTS in Production.
4. `UseCors("AllowFlutterClients")` — Enforces explicit origin allowlist (`https://magique.joberthix.xyz` + configured origins; `localhost` permitted in Development only).
5. `UseRateLimiter()` — Enforces `AuthRateLimit` (10 requests/minute sliding window per IP) on authentication endpoints.
6. `UseStaticFiles()` — Serves local dev uploads with strict sandbox CSP (`default-src 'none'; sandbox`).
7. `UseAuthentication()` — Validates JWT Bearer tokens (signature, issuer, audience, lifetime with `ClockSkew = Zero`).
8. `SecurityStampValidationMiddleware` — Verifies the JWT's `security_stamp` claim against live user state to guarantee instant session revocation.
9. `UseAuthorization()` — Evaluates `[HasPermission("resource:action")]` PBAC policies.
10. Controller / MediatR Dispatch.

---

## 4. Frontend Client Architecture (`Flutter / Dart 3.5+`)

The client application (`lib/`) follows a modular feature-first architecture with centralized reactive state and platform-conditional hardware adapters:

```
lib/
├── main.dart                     # App bootstrap, theme, localization, hardware scanner init
├── core/
│   ├── localization/             # AppStrings (English & Kiswahili runtime i18n)
│   ├── models/                   # Strongly typed domain DTOs (app_models, invoice_models)
│   ├── services/                 # API client, SSE notifications, offline queue, printers, scanner, CSV export
│   ├── state/                    # Centralized state notifiers (app_state.dart, invoice_state.dart)
│   ├── theme/                    # Design tokens & Material 3 theme (app_theme.dart)
│   └── utils/                    # Responsive breakpoints & currency/date formatters
├── shared/
│   ├── design_system/            # Reusable enterprise components (MagiqueDataTable, KPI strips, drawers)
│   └── widgets/                  # MagiqueStepUpPinDialog, intelligent role-gated sidebar
└── features/
    ├── auth/                     # Login, self-registration, holding gate, session handling
    ├── shell/                    # Main responsive navigation shell & top utility bar
    ├── hub/                      # Role-filtered System Hub launcher
    ├── executive/                # Holding Executive BI & Telemetry Dashboard
    ├── assets/                   # Universal Asset Registry, Quick Register, Dispatch, Check-In, Stickers
    ├── bar/                      # Bar Inventory, GRN receiving, transfers, recipes, blind audit
    ├── invoices/                 # Invoicing pipeline, Pro-Forma conversion, payments, statements
    ├── users/                    # Staff directory, Pending Activation queue, RBAC management
    └── settings/                 # Organization, Security Policies, Finance, Notifications, Workstation Hardware
```

### 4.1 Standardized 4-Layer Workspace UI Standard
Every operational screen implements the **Unified Interactive Workspace Pattern** (detailed in [`UNIFIED_INTERACTIVE_WORKSPACE_PLAN.md`](./UNIFIED_INTERACTIVE_WORKSPACE_PLAN.md)):
1. **Layer 1 — Module Header & Contextual Toolbar:** Module title, tenant/branch selector, and primary actions.
2. **Layer 2 — Interactive KPI Metric Strip:** 4 clickable summary tiles that dynamically filter Layer 3 without page reload (4-column desktop grid, 2×2 tablet grid, horizontal mobile carousel).
3. **Layer 3 — Master Searchable Data Workspace:** Full-text filter bar and responsive data table / card list (`MagiqueDataTable`).
4. **Layer 4 — Overlay Action Drawer / Bottom Sheet:** Slide-over drawer on Web/Desktop and draggable bottom sheet on Mobile for forms, dispatches, check-ins, and approvals — keeping the operator anchored to the master list.

### 4.2 Platform-Conditional Service Adapters
To maintain a single codebase across Web and Desktop/Mobile without conditional compilation breakage, hardware/storage services use Dart conditional imports:
- `network_printer_helper.dart` $\rightarrow$ `network_printer_native.dart` (Windows Spooler / TCP 9100 / Serial) vs. `network_printer_stub.dart` (Web).
- `workstation_storage_native.dart` vs. `workstation_storage_stub.dart`.
- `web_print_helper.dart` $\rightarrow$ `web_print_web.dart` (Browser HTML/PDF print bridge) vs. `web_print_stub.dart`.

---

## 5. Multi-Tenant Holding Topology

MBOS models **Magique Group** as a consolidated holding entity governing multiple subsidiary `BusinessUnit` records (e.g., Media Studios, Luxury Lounge, Events & Sound, Corporate HQ):

```mermaid
flowchart TD
    HOLD["Magique Group Holding\n(UserScope.Global — Director / Auditor / Admin)"]
    HOLD --> BU1["Business Unit A\n(e.g. Media Studios)"]
    HOLD --> BU2["Business Unit B\n(e.g. Luxury Lounge & Bar)"]
    HOLD --> BU3["Business Unit C\n(e.g. Events & Sound)"]
    BU1 --> D1["Departments & Locations"]
    BU2 --> D2["Departments & Locations"]
    BU3 --> D3["Departments & Locations"]
```

- **Global Scope (`UserScope.Global`):** Executive leadership, auditors, and system administrators can view cross-subsidiary consolidations (`owner-summary`, holding audit vault).
- **Subsidiary Scope (`UserScope.BusinessUnit`):** Operational staff are scoped strictly to their assigned `BusinessUnitId` (and optionally `DepartmentId` / `LocationId`), preventing cross-company custody transfers without explicit authorization.

---

## 6. Key Architectural Decision Records (ADRs)

| ADR ID | Decision | Rationale |
| :--- | :--- | :--- |
| **ADR-001** | Adopt **.NET 10** Clean Architecture + MediatR CQRS | Enforces strong domain isolation, native high-throughput async I/O, first-class EF Core 9 + PostgreSQL support, and clean unit testability. |
| **ADR-002** | Use **Server-Sent Events (SSE)** over WebSockets for notification push | Works seamlessly through Cloudflare proxy, Azure Container Apps, and mobile networks with minimal overhead, automatic browser reconnect, and 25-second `: ping` heartbeats. |
| **ADR-003** | Use PostgreSQL native **`xmin` optimistic concurrency** on high-contention tables | Prevents race conditions during concurrent asset checkouts, bar stock depletions, and invoice number sequencing without heavyweight table locks. |
| **ADR-004** | Store media in **Cloudflare R2** (S3-compatible) with local filesystem fallback | Zero egress fees for high-resolution Master Photos and damage evidence while allowing zero-config local development. |
| **ADR-005** | Separate **Login Password (PBKDF2)** from **Action Signature PIN (Argon2id)** | Allows rapid 4-digit "Auto-Sign" Step-Up verification on warehouse/bar terminals without exposing long-lived login credentials. |

---

## 7. Related Official Documents

- [`DOC-MBOS-001` — Software Requirements Specification](./01_SYSTEM_REQUIREMENTS_SPECIFICATION.md)
- [`DOC-MBOS-003` — Data Model & Database Design](./03_DATA_MODEL_AND_DATABASE_DESIGN.md)
- [`DOC-MBOS-004` — API Interface Specification](./04_API_INTERFACE_SPECIFICATION.md)
- [`DOC-MBOS-005` — Security, IAM & Audit Specification](./05_SECURITY_IAM_AND_AUDIT_SPECIFICATION.md)
- [`DOC-MBOS-007` — Hardware Peripherals & Offline Sync](./07_HARDWARE_PERIPHERALS_AND_OFFLINE_SYNC.md)
- [`DOC-MBOS-008` — Deployment, Infrastructure & DR](./08_DEPLOYMENT_INFRASTRUCTURE_AND_DR.md)
- Historical Blueprints: [`ENTERPRISE_ARCHITECTURE_PLAN.md`](../ENTERPRISE_ARCHITECTURE_PLAN.md), [`BACKEND_IMPLEMENTATION_PLAN.md`](../BACKEND_IMPLEMENTATION_PLAN.md), [`UNIFIED_INTERACTIVE_WORKSPACE_PLAN.md`](./UNIFIED_INTERACTIVE_WORKSPACE_PLAN.md), [`universal_asset_management_architecture_plan.md`](./universal_asset_management_architecture_plan.md).

---

## 8. Revision History

| Version | Date | Author | Summary of Changes |
| :--- | :--- | :--- | :--- |
| `1.0.0` | `2026-10-01` | Systems Architecture Team | Initial .NET 8 / Flutter planned architecture. |
| `2.0.0` | `2026-11-24` | Lead Systems Architect | Updated to official as-built .NET 10 / EF Core 9 / SSE / R2 / Flutter 3.5+ architecture with formal ADRs and pipeline specification. |
