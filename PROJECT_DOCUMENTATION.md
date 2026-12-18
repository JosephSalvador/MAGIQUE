# Magique Business Operating System (MBOS)
## Master System Documentation & Official SDLC Specification Index

| Document Control Field | Value |
| :--- | :--- |
| **Document ID** | `DOC-MBOS-000` |
| **Document Title** | Master System Documentation & Official SDLC Specification Index |
| **Version** | `2.0.0-PROD` |
| **Status** | `Approved — Official Master Baseline` |
| **Classification** | `Confidential / Internal Engineering, Architecture & Executive Management` |
| **SDLC Applicability** | `Software Planning, Requirements Analysis, Architectural Design, Deployment & QA` |
| **Effective Date** | `2026-11-24` |
| **Prepared By** | `Lead Systems Architect & Senior Engineering Team` |
| **Sponsor / Authority** | `Magique Group / Magical Network Executive Leadership` |

---

## 1. Executive Summary

The **Magique Business Operating System (MBOS)** is a unified, multi-tenant enterprise operations platform engineered for **Magique Group / Magical Network**. It replaces decentralized, error-prone paper logs and local spreadsheets across holding subsidiaries (media production, live events/sound, hospitality bars/lounges, and corporate billing) with cryptographically accountable digital workflows.

### Core Technology Stack
- **Client Applications:** Flutter (`Dart 3.5+`) targeting **Web** (Cloudflare Pages), **Windows Desktop** (`.exe` with native printer spooler & USB scanners), and **Android** (`.apk`). Bilingual UI in **English** and **Kiswahili**.
- **Backend Platform:** C# **.NET 10** (`ASP.NET Core` Clean Architecture, MediatR CQRS, FluentValidation, Server-Sent Events real-time push).
- **Database & Storage:** **PostgreSQL 16+** (EF Core 9 with native `xmin` optimistic concurrency) and **Cloudflare R2** S3-compatible object storage.
- **Security Posture:** Zero-Trust PBAC (`11` roles, `33` permissions), dual credentials (PBKDF2 passwords + Argon2id 4-digit Step-Up PINs), Refresh Token Rotation (RTR), real-time `SecurityStamp` session revocation, and SHA-256 hash-chained audit logs.

---

## 2. Official SDLC Documentation Registry

To keep planning and design artifacts modular, maintainable, and formally governed, detailed specifications are maintained in dedicated official documents under [`docs/`](./docs/). This master document provides concise executive abstracts and directs readers to the authoritative specification for each subsystem.

| Doc ID | Official Document Title | SDLC Phase | Primary Scope | Link |
| :--- | :--- | :--- | :--- | :--- |
| **`DOC-MBOS-000`** | **Master System Documentation** | Master Index | Executive summary, system overview & cross-reference registry | *(This Document)* |
| **`DOC-MBOS-001`** | **Software Requirements Specification (SRS)** | Planning & Requirements | Business problems, 11 personas, functional (`FR-*`) & non-functional (`NFR-*`) requirements | [Open `DOC-MBOS-001`](./docs/01_SYSTEM_REQUIREMENTS_SPECIFICATION.md) |
| **`DOC-MBOS-002`** | **System Architecture Design (SAD)** | High-Level Design | System topology, .NET 10 Clean Architecture, Flutter 4-layer workspace, multi-tenancy & ADRs | [Open `DOC-MBOS-002`](./docs/02_SYSTEM_ARCHITECTURE_DESIGN.md) |
| **`DOC-MBOS-003`** | **Data Model & Database Design** | Detailed Design | PostgreSQL 16 schema, 6 domains, 31 EF Core entities, ERD, `xmin` concurrency & sequences | [Open `DOC-MBOS-003`](./docs/03_DATA_MODEL_AND_DATABASE_DESIGN.md) |
| **`DOC-MBOS-004`** | **API & Real-Time Interface Specification** | Interface Design | Complete REST endpoints across 10 controllers, SSE stream contract, permissions & status codes | [Open `DOC-MBOS-004`](./docs/04_API_INTERFACE_SPECIFICATION.md) |
| **`DOC-MBOS-005`** | **Security, IAM, RBAC & Audit Specification** | Security Design | Zero-Trust IAM, 11-role/33-permission PBAC matrix, Step-Up PINs, RTR, rate limits & SHA-256 audit | [Open `DOC-MBOS-005`](./docs/05_SECURITY_IAM_AND_AUDIT_SPECIFICATION.md) |
| **`DOC-MBOS-006`** | **Operational Modules & SOPs** | Functional Design & SOP | End-to-end workflows, inventory math, Asset custody, Bar stock, Invoicing & exception playbooks | [Open `DOC-MBOS-006`](./docs/06_OPERATIONAL_MODULES_AND_SOPS.md) |
| **`DOC-MBOS-007`** | **Hardware Peripherals & Offline Sync** | Client & Hardware Design | Workstation hardware binding, zero-click HID barcode scanner, TSPL/ZPL labels, ESC/POS & offline queue | [Open `DOC-MBOS-007`](./docs/07_HARDWARE_PERIPHERALS_AND_OFFLINE_SYNC.md) |
| **`DOC-MBOS-008`** | **Deployment, Infrastructure & DR** | Operations & DevOps | Local Docker, Azure Container Apps + Cloudflare Pages/R2, Linux VPS + Caddy, CI/CD & AES-256 backups | [Open `DOC-MBOS-008`](./docs/08_DEPLOYMENT_INFRASTRUCTURE_AND_DR.md) |
| **`DOC-MBOS-009`** | **Quality Assurance & Testing Strategy** | Verification & QA | CI quality gates, 16 backend xUnit test suites, 15 Flutter test suites & pre-release checklist | [Open `DOC-MBOS-009`](./docs/09_QUALITY_ASSURANCE_AND_TESTING_STRATEGY.md) |
| **`PLAN-MBOS-KITCHEN-001`** | **Kitchen Order & Printing Implementation Plan** | Implementation Planning | Kitchen order routing, ticket printing, amendments, offline behavior & rollout; food stock excluded | [Open Kitchen Plan](./docs/KITCHEN_IMPLEMENTATION_PLAN.md) |

---

## 3. Concise System Overview & Reference Guide

### 3.1 Requirements, Stakeholders & Personas
MBOS addresses asset leakage, bar inventory shrinkage, and corporate billing tampering across **11 distinct operational personas** (`ManagingDirector`, `SystemAdministrator`, `InventoryAuditor`, `DepartmentHead`, `AssetStoreKeeper`, `EmployeeRequester`, `BarOperationsManager`, `MainStoreManager`, `FrontBarBartender`, `WaiterFloorStaff`, and `AccountantBilling`).
- **For complete functional requirements (`FR-IAM`, `FR-AST`, `FR-BAR`, `FR-INV`, `FR-OPS`), NFRs, and traceability:** see **[`DOC-MBOS-001` — Software Requirements Specification](./docs/01_SYSTEM_REQUIREMENTS_SPECIFICATION.md)**.

### 3.2 System Architecture & Multi-Tenancy
The platform separates a **Flutter multi-platform client** (standardized around a 4-layer Interactive KPI + Master Workspace + Slide-Over Drawer layout) from a **.NET 10 Clean Architecture API** (`Domain` $\rightarrow$ `Application` $\rightarrow$ `Infrastructure` $\rightarrow$ `Api`). Holding-level governance isolates subsidiary `BusinessUnit` records while enabling consolidated global visibility for Executives and Auditors.
- **For system diagrams, HTTP middleware ordering, UI structure, and ADRs:** see **[`DOC-MBOS-002` — System Architecture Design](./docs/02_SYSTEM_ARCHITECTURE_DESIGN.md)**.

### 3.3 Data Model & Persistence
All transactional data is persisted in **PostgreSQL 16** across **6 logical domains** (`org`, `iam`, `assets`, `finance`, `hospitality`, `audit`) comprising **31 EF Core entities**. High-contention tables (`AssetItem`, `BarProduct`, `Invoice`, `IdentityCodeSequence`) use PostgreSQL's native `xmin` optimistic concurrency control alongside atomic sequential generators.
- **For the full Entity-Relationship Diagram (ERD), table catalog, and concurrency guarantees:** see **[`DOC-MBOS-003` — Data Model & Database Design](./docs/03_DATA_MODEL_AND_DATABASE_DESIGN.md)**.

### 3.4 API & Real-Time Interfaces
The backend exposes versioned RESTful JSON endpoints under `/api/v1/*` across **10 controllers** (`auth`, `users`, `business-units`, `assets`, `bar`, `invoices`, `clients`, `settings`, `audit`, `notifications`), a public `/health` liveness probe, and a **Server-Sent Events (SSE)** push stream (`/api/v1/notifications/stream`) with 25-second heartbeats.
- **For complete endpoint routes, HTTP verbs, Step-Up PIN flags, and permission annotations:** see **[`DOC-MBOS-004` — API & Real-Time Interface Specification](./docs/04_API_INTERFACE_SPECIFICATION.md)**.

### 3.5 Security, IAM & Cryptographic Audit
MBOS enforces Zero-Trust access: self-registered staff remain in `PendingActivation` with zero permissions until explicitly onboarded. Authentication combines PBKDF2 passwords, 15-minute JWTs, single-use Refresh Token Rotation (RTR) with reuse breach detection, sliding-window IP rate limiting, and real-time `SecurityStamp` validation. Privileged mutations require **Argon2id 4-digit Step-Up PIN** signatures (`MagiqueStepUpPinDialog`) and append to a **SHA-256 hash-chained audit ledger**.
- **For the full 11-role / 33-permission matrix, token flows, upload magic-byte rules, and audit verification:** see **[`DOC-MBOS-005` — Security, IAM, RBAC & Audit Specification](./docs/05_SECURITY_IAM_AND_AUDIT_SPECIFICATION.md)**.

### 3.6 Operational Modules & SOPs
- **Asset & Equipment Management:** 30-second Quick Registration (Serialized & Bulk), compact scannable short tags (`MQ-0042`), Master Photo baselines, Dual-PIN Digital Handshake checkout, pragmatic event dispatch, exception damage check-in, and deferred workshop repair settlement.
- **Bar Stock & Hospitality Control:** Two-tier Main Store $\rightarrow$ Front Bar inventory, Step-Up PIN GRN receipts and transfers, milliliter recipe auto-depletion, and blind shift variance audits.
- **Corporate Invoicing & AR:** Corporate KYC profiles, atomic sequential numbering (`INV-YYYY-XXXX` / `PF-YYYY-XXXX`), Pro-Forma to Tax Invoice conversion, payment reconciliation, and Client Account Statements.
- **For detailed workflow diagrams, mathematical depletion/variance equations, and exception playbooks:** see **[`DOC-MBOS-006` — Operational Modules & SOPs](./docs/06_OPERATIONAL_MODULES_AND_SOPS.md)**.

### 3.7 Hardware Peripherals & Offline Resilience
Workstations bind directly to real local/networked hardware via the centralized registry and `WorkstationHardwareConfig`, supporting zero-click USB/Bluetooth HID barcode scanners (`HardwareScannerService`), 7 industrial label formats over TSPL/ZPL/PDF/HTML (`IndustrialLabelService`), bilingual ESC/POS thermal receipts with RJ11 cash drawer kick pulses (`EscPosReceiptService`), CSV exports, and an auto-retrying `OfflineSyncQueue`.
- **For hardware protocols, burst thresholds, label specifications, and offline sync mechanics:** see **[`DOC-MBOS-007` — Hardware Peripherals & Offline Sync](./docs/07_HARDWARE_PERIPHERALS_AND_OFFLINE_SYNC.md)**.

### 3.8 Deployment, CI/CD & Disaster Recovery
Production runs on **Azure Container Apps** (`.NET 10` Docker image via GHCR), **Azure Database for PostgreSQL Flexible Server**, **Cloudflare Pages** (Flutter Web), and **Cloudflare R2** (media & backups), with portable Linux VPS support via `docker-compose.prod.yml` + **Caddy 2**. Automated GitHub Actions enforce test gates on every release and perform daily **AES-256-CBC encrypted PostgreSQL backups** to Cloudflare R2.
- **For environment variables, local dev commands, CI/CD pipelines, and DR restore procedures:** see **[`DOC-MBOS-008` — Deployment, Infrastructure & DR](./docs/08_DEPLOYMENT_INFRASTRUCTURE_AND_DR.md)**.

### 3.9 Quality Assurance & Verification
Release quality is continuously verified by **16 backend xUnit test suites** (`backend/tests/Magique.Application.Tests/`) and **15 Flutter unit/widget/security/peripheral test suites** (`test/`), executed automatically on every push to `main`.
- **For the complete test suite catalog, CLI commands, and pre-release acceptance checklist:** see **[`DOC-MBOS-009` — Quality Assurance & Testing Strategy](./docs/09_QUALITY_ASSURANCE_AND_TESTING_STRATEGY.md)**.

---

## 4. Supplemental & Historical Design Blueprints

The following deep-dive architectural planning records remain archived in the repository as supplemental design references:
- [`ENTERPRISE_ARCHITECTURE_PLAN.md`](./ENTERPRISE_ARCHITECTURE_PLAN.md) — 10-Module Long-Term ERP Expansion Roadmap.
- [`BACKEND_IMPLEMENTATION_PLAN.md`](./BACKEND_IMPLEMENTATION_PLAN.md) — Initial Backend Engineering Implementation Blueprint.
- [`IAM_RBAC_ENTERPRISE_PLAN.md`](./IAM_RBAC_ENTERPRISE_PLAN.md) & [`ENTERPRISE_RBAC_IAM_DEEP_PLAN.md`](./ENTERPRISE_RBAC_IAM_DEEP_PLAN.md) — Deep IAM & RBAC Hardening Blueprints.
- [`docs/UNIFIED_INTERACTIVE_WORKSPACE_PLAN.md`](./docs/UNIFIED_INTERACTIVE_WORKSPACE_PLAN.md) — 4-Layer UI Workspace Standardization Plan.
- [`docs/universal_asset_management_architecture_plan.md`](./docs/universal_asset_management_architecture_plan.md) — Universal 5-Class Asset Taxonomy & CMMS Blueprint.

---

## 5. Document Governance & Revision History

| Version | Date | Author | Summary of Changes |
| :--- | :--- | :--- | :--- |
| `1.0.0-PROD` | `2026-10-01` | Lead Systems Architect | Initial monolithic system architecture & SOP documentation. |
| `2.0.0-PROD` | `2026-11-24` | Lead Systems Architect | Restructured into Official Master SDLC Index (`DOC-MBOS-000`) with concise executive abstracts cross-referencing dedicated official specifications (`DOC-MBOS-001` through `DOC-MBOS-009`). |
