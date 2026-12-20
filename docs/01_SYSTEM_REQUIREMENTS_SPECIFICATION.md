# Software Requirements Specification (SRS)
## Magique Business Operating System (MBOS)

| Document Control Field | Value |
| :--- | :--- |
| **Document ID** | `DOC-MBOS-001` |
| **Document Title** | Software Requirements Specification (SRS) |
| **Version** | `2.1.0-DRAFT` |
| **Status** | `Draft — Pending Approval` |
| **Classification** | `Confidential / Internal Engineering & Management` |
| **SDLC Phase** | `Phase 1: Planning & Requirements Analysis` |
| **Effective Date** | `Pending sponsor approval` |
| **Prepared By** | `Lead Systems Architect & Engineering Team` |
| **Sponsor / Authority** | `Magique Group / Magical Network Executive Leadership` |
| **Parent Document** | [`DOC-MBOS-000` — Master System Documentation](../PROJECT_DOCUMENTATION.md) |

---

## 1. Purpose & Scope

### 1.1 Purpose
This Software Requirements Specification (SRS) defines the formal functional, operational, security, and non-functional requirements for the **Magique Business Operating System (MBOS)**. It serves as the binding baseline for software planning, architecture design, implementation, and quality assurance verification across all subsidiaries of **Magique Group / Magical Network**.

### 1.2 Business Context & Problem Statement
Magique Group operates multi-subsidiary business units spanning high-value media production gear, live events/sound engineering, hospitality lounges/bars, and corporate B2B services. Legacy decentralized workflows exposed the organization to three critical operational risks:

1. **Asset Leakage, Unaccounted Damage & Component Swapping:** Paper checkout logs failed to establish legal custody or baseline physical condition of high-value cameras, lenses, IT laptops, and AV rigging.
2. **Hospitality & Bar Inventory Shrinkage:** Unverified supplier deliveries, manual pouring without recipe controls, off-book sales, and non-blind shift handovers caused unattributed stock variances.
3. **Revenue Concealment & Billing Tampering:** Local Word/Excel invoicing enabled skipped invoice numbers, unauthorized retroactive edits, inconsistent VAT handling, and opaque accounts receivable (AR) tracking.

### 1.3 System Scope
MBOS unifies multi-company enterprise operations into a single cross-platform software suite comprising:
- **Multi-Tenant Organization Management:** Holding-level consolidation across independent subsidiaries, departments, and physical locations.
- **Asset & Equipment Custody Engine:** Serialized and bulk-quantity inventory, barcode/QR labeling, Dual-PIN Digital Handshake checkout, pragmatic field dispatch, exception damage capture, and deferred workshop repair settlement.
- **Bar Stock & Hospitality Control:** Two-tier store-to-bar inventory, Goods Received Note (GRN) controls, milliliter recipe auto-depletion, and blind shift variance audits.
- **Corporate Invoicing & AR Management:** Atomic sequential numbering (`INV-YYYY-XXXX`), Pro-Forma to Tax Invoice conversion, VAT compliance, payment receipt ledger, and client statements.
- **Zero-Trust IAM & Tamper-Evident Audit Vault:** 11 persona tiers, 33 granular permissions, Step-Up PIN authorization, real-time session revocation, and SHA-256 hash-chained audit records.
- **Hardware Peripheral & Field Operations Layer:** USB/Bluetooth barcode scanners, thermal receipt printers (ESC/POS), industrial asset label printers (TSPL/ZPL/PDF), real-time SSE notifications, bilingual localization (English/Kiswahili), and offline sync queuing.

---

## 2. Stakeholders & User Personas

MBOS enforces strict separation of duties across **11 formal system roles**:

| Persona ID | Official Role Name | Organizational Tier | Primary Operational Objectives |
| :--- | :--- | :--- | :--- |
| `ManagingDirector` | Managing Director (Owner) | Executive Governance | Global holding visibility across all subsidiaries, financial/policy configuration, high-value approvals, audit verification. |
| `SystemAdministrator` | System Administrator | IT & IAM Governance | Staff activation/onboarding, role/permission management, account unlocking, hardware registry, security settings. |
| `InventoryAuditor` | Inventory Auditor | Independent Assurance | Cross-company asset inspection, bar blind shift audits, cryptographic audit log integrity verification. |
| `DepartmentHead` | Department Head | Operational Oversight | Review and Step-Up PIN approval/rejection of departmental asset booking requisitions. |
| `AssetStoreKeeper` | Asset Store Keeper | Physical Custody Control | Asset registration, Master Photo capture, label printing, Digital Handshake checkout, pragmatic return & damage flagging. |
| `EmployeeRequester` | Employee / Requester | Field Operations Staff | Browse company equipment catalog, submit booking requests, confirm physical custody via 4-digit PIN. |
| `BarOperationsManager` | Bar Operations Manager | Beverage Governance | Manage bar products, recipes, GRNs, restock transfers, blind shift variance reviews, and bar hardware. |
| `MainStoreManager` | Main Store Manager | Central Warehouse | Receive supplier stock (GRN), manage central store quantities, and transfer stock to front bars. |
| `FrontBarBartender` | Front Bar Bartender | Dispensing Operations | Dispense drink orders (triggering recipe depletion), receive transfers, participate in shift handovers. |
| `WaiterFloorStaff` | Waiter / Floor Staff | Front-of-House Service | View bar catalog and submit guest table drink orders. |
| `AccountantBilling` | Accountant / Billing | Finance & Billing | Manage corporate client profiles, issue invoices, convert pro-formas, record bank payments, generate client statements. |

> **Reference:** For exact module visibility and permission grants per role, see [`DOC-MBOS-005` — Security, IAM & Audit Specification](./05_SECURITY_IAM_AND_AUDIT_SPECIFICATION.md).

---

## 3. Functional Requirements

### 3.1 Identity, Access & Organizational Governance (`FR-IAM`)
| Req ID | Requirement Description | Priority |
| :--- | :--- | :--- |
| `FR-IAM-01` | The system shall support staff self-registration creating provisional accounts in `PendingActivation` state with **zero** module or API permissions until approved. | Critical |
| `FR-IAM-02` | Administrators shall activate pending staff via a cascading company/department/role onboarding flow, auto-generating sequential official codes (e.g., `EMP-XXXX`, `CON-XXXX`, `EXT-XXXX`). | Critical |
| `FR-IAM-03` | The system shall authenticate users with email/password for session establishment and enforce a separate 4-digit security PIN (Step-Up Verification) for privileged actions. | Critical |
| `FR-IAM-04` | The system shall lock accounts after configurable consecutive failed password or PIN attempts and require Admin/Director Step-Up PIN authorization to unlock. | Critical |
| `FR-IAM-05` | Deactivating a user or changing security credentials shall immediately invalidate all active JWT access tokens and refresh tokens across all devices. | Critical |
| `FR-IAM-06` | The system shall model a holding hierarchy of Business Units (Subsidiaries) $\rightarrow$ Departments & Physical Locations, isolating operational data by tenant scope (`BusinessUnit` vs `Global`). | Critical |

### 3.2 Asset & Equipment Management (`FR-AST`)
| Req ID | Requirement Description | Priority |
| :--- | :--- | :--- |
| `FR-AST-01` | The system shall support both **Serialized** (unique unit/serial) and **Bulk Quantity** (cables, stands, consumables) asset tracking with compact scannable short tags (e.g., `MQ-0042`). | Critical |
| `FR-AST-02` | Store Keepers shall be able to register an asset in under 30 seconds (`quick-register`) including a Master Photo uploaded with SHA-256 integrity hashing. | High |
| `FR-AST-03` | Staff shall submit booking requests with dates and business purpose; authorized reviewers shall approve/reject requests with Step-Up PIN confirmation. | High |
| `FR-AST-04` | Checkout shall enforce the **Digital Handshake**: scanning the asset tag, verifying physical condition against the Master Photo, and validating the borrower's 4-digit PIN. | Critical |
| `FR-AST-05` | The system shall support rapid operational dispatch for live events/concerts, personal staff custody, or venue installations, tracking partial bulk quantities. | High |
| `FR-AST-06` | Check-in shall implement **Exception-Based Return Logging**: clean returns immediately restore availability; damaged returns require photographic evidence and transition the asset to `AtWorkshopRepair` with deferred repair cost settlement (`settle-repair`). | Critical |
| `FR-AST-07` | Executives and Auditors shall have a consolidated multi-subsidiary valuation and status summary (`owner-summary`). | High |

### 3.3 Bar Stock & Hospitality Control (`FR-BAR`)
| Req ID | Requirement Description | Priority |
| :--- | :--- | :--- |
| `FR-BAR-01` | The system shall maintain segregated stock balances for `MainStoreUnits` and `FrontBarUnits` with minimum reorder point thresholds. | Critical |
| `FR-BAR-02` | Receiving supplier deliveries (`receive`) and transferring stock to front bars (`transfer`) shall require Step-Up PIN verification and log immutable stock movement entries. | Critical |
| `FR-BAR-03` | Dispensing a configured drink recipe (`dispense`) shall atomically deduct exact ingredient volumes (milliliters/units) from front bar stock. | Critical |
| `FR-BAR-04` | Blind shift audits (`blind-audit`) shall hide theoretical stock from staff during physical count submission, calculate variance upon Step-Up PIN sign-off, and record financial shortages. | Critical |
| `FR-BAR-05` | The system shall allocate Front Bar stock to a named counter/device and maintain each counter's available balance separately; offline selling shall use only its last server-confirmed allocation and cached product/recipe data. | Critical |
| `FR-BAR-06` | While offline, the POS shall durably record each sale and its recipe depletion as one local transaction with a unique ID, counter/device, acting user, local sequence, and occurrence time; it shall reject a dispense exceeding that counter's last confirmed available quantity and show the remaining quantity. | Critical |
| `FR-BAR-07` | On reconnection, the system shall replay queued Bar movements in order using idempotent transaction IDs, retain them as pending until server acknowledgment, surface conflicts or validation failures with an actionable resolution, and never silently drop or duplicate a movement. | Critical |
| `FR-BAR-08` | The POS shall show local pending activity immediately with a clear pending-sync label; consolidated live feeds shall distinguish server-accepted movements from pending movements and display the last successful synchronization time. | High |
| `FR-BAR-09` | Stock, sales, and variance reports shall show their cutoff time, last included server-sync watermark, and pending-event totals separately. Reports shall remain provisional until every in-scope counter has acknowledged a sync-close checkpoint or an authorized manager records an exception for each unreachable counter. | Critical |
| `FR-BAR-10` | An offline blind count shall continue to hide theoretical stock; variance shall be calculated only after relevant movements through the count cutoff are synchronized, and the result shall remain provisional until then. | High |

### 3.4 Corporate Invoicing & Accounts Receivable (`FR-INV`)
| Req ID | Requirement Description | Priority |
| :--- | :--- | :--- |
| `FR-INV-01` | The system shall maintain corporate client profiles including TIN, VRN, billing address, contact details, and optional credit limits. | High |
| `FR-INV-02` | Invoices shall receive strictly sequential, immutable numbers via atomic database sequences per business unit/year (`INV-YYYY-XXXX`, `PF-YYYY-XXXX`). | Critical |
| `FR-INV-03` | Authorized finance staff shall convert approved Pro-Forma invoices to finalized Tax Invoices with Step-Up PIN confirmation. | High |
| `FR-INV-04` | Recording bank/cash payments (`payments`) shall update invoice balances and states (`Sent` $\rightarrow$ `PartiallyPaid` $\rightarrow$ `Paid`) and generate immutable payment records. | Critical |
| `FR-INV-05` | The system shall generate date-range Client Account Statements detailing opening balance, invoices issued, payments received, and closing balance. | High |

### 3.5 Notifications, Settings, Hardware & Audit (`FR-OPS`)
| Req ID | Requirement Description | Priority |
| :--- | :--- | :--- |
| `FR-OPS-01` | The system shall persist operational notifications in PostgreSQL and push live updates to connected clients via Server-Sent Events (SSE) with heartbeat keep-alive. | High |
| `FR-OPS-02` | The system shall support permission-scoped enterprise configuration covering Organization Profile, Security Policies, Finance/VAT defaults, Notification Channels, and Hardware Registry. | High |
| `FR-OPS-03` | Workstations shall bind local ESC/POS receipt printers, TSPL/ZPL/PDF label printers, cash drawers, and zero-click USB/Bluetooth HID barcode scanners. | High |
| `FR-OPS-04` | Field clients shall queue offline asset dispatch/check-in actions locally and automatically synchronize upon connectivity restoration. | Medium |
| `FR-OPS-05` | Every security-sensitive mutation shall append a SHA-256 hash-chained `SecurityAuditLog` entry verifiable on demand (`verify-integrity`). | Critical |
| `FR-OPS-06` | The client UI shall support instant runtime language switching between **English** and **Kiswahili**. | High |

---

## 4. Non-Functional Requirements (NFRs)

| Category | ID | Specification Target |
| :--- | :--- | :--- |
| **Security** | `NFR-SEC-01` | Passwords hashed via PBKDF2-HMAC-SHA256; 4-digit PINs hashed via **Argon2id**. Zero plaintext secrets in DB or logs. |
| **Security** | `NFR-SEC-02` | Short-lived JWT access tokens (15-minute default) paired with single-use rotating refresh tokens (RTR) and automatic reuse breach revocation. |
| **Security** | `NFR-SEC-03` | Authentication endpoints protected by sliding-window IP rate limiting (10 requests/minute/IP) and strict CORS allowlists. |
| **Security** | `NFR-SEC-04` | Uploaded media validated by extension allowlist, 10 MB size cap, subfolder allowlist, and binary file magic-byte inspection. |
| **Data Integrity** | `NFR-INT-01` | Optimistic concurrency control (`xmin` row versioning in PostgreSQL) enforced on high-contention entities (`AssetItem`, `BarProduct`, `Invoice`, `IdentityCodeSequence`). |
| **Performance** | `NFR-PRF-01` | Barcode scanner lookup (`GET /api/v1/assets/lookup/{query}`) and HID wedge interception latency $< 300\text{ms}$ on LAN/broadband. |
| **Availability & DR** | `NFR-DR-01` | Automated daily PostgreSQL dumps compressed with `gzip` and AES-256-CBC encrypted (PBKDF2 100k iterations) to off-site Cloudflare R2 storage. |
| **Cross-Platform** | `NFR-PLT-01` | Single Flutter codebase supporting Web (Cloudflare Pages), Windows Desktop (`.exe` with native spooler/TCP printing), and Android (`.apk`). |
| **Usability** | `NFR-UX-01` | Standardized 4-layer workspace layout across all modules (Header, Interactive KPI Strip, Searchable Data Workspace, Slide-Over Action Drawer / Mobile Bottom Sheet). |
| **Usability** | `NFR-UX-02` | Core Bar workflows shall use the user's selected Kiswahili or English, plain actionable wording, text labels for critical controls, and recovery guidance for offline/synchronization errors. In usability testing with representative front-bar staff with limited digital literacy, at least 80% shall complete recording a sale, receiving a transfer, and submitting a shift count without facilitator assistance after a brief orientation. |

---

## 5. Traceability & Related Official Documents

| Related Document | Relationship |
| :--- | :--- |
| [`DOC-MBOS-000` — Master System Documentation](../PROJECT_DOCUMENTATION.md) | Parent executive index |
| [`DOC-MBOS-002` — System Architecture Design](./02_SYSTEM_ARCHITECTURE_DESIGN.md) | Architectural realization of all SRS requirements |
| [`DOC-MBOS-003` — Data Model & Database Design](./03_DATA_MODEL_AND_DATABASE_DESIGN.md) | Persistence schema supporting `FR-*` and `NFR-INT-01` |
| [`DOC-MBOS-004` — API Interface Specification](./04_API_INTERFACE_SPECIFICATION.md) | Endpoint contracts realizing `FR-*` |
| [`DOC-MBOS-005` — Security, IAM & Audit Specification](./05_SECURITY_IAM_AND_AUDIT_SPECIFICATION.md) | Security realization of `FR-IAM-*` and `NFR-SEC-*` |
| [`DOC-MBOS-009` — QA & Testing Strategy](./09_QUALITY_ASSURANCE_AND_TESTING_STRATEGY.md) | Verification coverage of SRS requirements |

---

## 6. Revision History & Sign-Off

| Version | Date | Author | Summary of Changes |
| :--- | :--- | :--- | :--- |
| `1.0.0` | `2026-10-01` | Systems Architecture Team | Initial Phase 1 requirements baseline (Assets, Bar, Invoicing). |
| `2.0.0` | `2026-11-24` | Lead Systems Architect | Formalized official SRS baseline covering multi-tenant holding, Step-Up PINs, pragmatic assets, SSE notifications, hardware bindings, offline sync, and EN/SW localization. |
| `2.1.0-DRAFT` | `2026-12-20` | Engineering | Proposed per-counter offline Bar stock, idempotent synchronization, pending/live-feed and report-finality rules, offline blind-count handling, and usability acceptance criteria; pending sponsor approval. |
