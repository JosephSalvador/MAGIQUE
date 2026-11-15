# Magique Business OS (MBOS) — Enterprise Architecture & 10-Module Expansion Plan

**Document Version:** 2.0.0-ENTERPRISE  
**Author:** Lead Enterprise Systems Architect & Senior Engineering Staff  
**Project:** Magique Business Operating System (Magique Group / Magical Network)  
**Target Completion:** Enterprise Grade Autonomous ERP & Operations Suite  
**Classification:** Internal Strategic & Technical Specification  

---

## 1. Executive Summary & Enterprise Vision

To evolve the Magique Business Operating System from its initial Phase 1 foundation into an **enterprise-grade, autonomous Enterprise Resource Planning (ERP) platform**, the organization requires a cohesive ecosystem of **10 specialized, interconnected modules**.

Historically, enterprises suffer when operational departments operate in silos. For Magique Group, this created specific failure points:
- Physical damage identified in the equipment room was not systematically billed to employee salaries.
- Bar inventory deficits recorded during midnight shift handovers were lost in paper records and never recovered.
- Invoicing and purchasing operated disconnected from warehouse delivery receipts, making 3-way reconciliation impossible.

This architecture plan specifies the **10 modules** structured across **3 Core Enterprise Pillars**, their data contracts, state machines, and implementation roadmap to ensure zero operational leakage, automated financial recovery, and full regulatory compliance.

```
+--------------------------------------------------------------------------------------------------------------------+
|                                      MAGIQUE BUSINESS OS (MBOS) ENTERPRISE TOPOLOGY                                |
+--------------------------------------------------------------------------------------------------------------------+
|                                                                                                                    |
|   [PILLAR 1: OPERATIONS & CUSTODY]          [PILLAR 2: COMMERCE & FINANCIALS]        [PILLAR 3: GOVERNANCE & SEC]  |
|   ================================          =================================        ============================  |
|   1. Asset & Equipment Management           5. Corporate Invoicing & Billing         8. Executive BI & Telemetry   |
|      - Digital Handshake / Barcode             - Immutable Sequence / VAT TRA           - Live KPI & Exception Hub |
|                                                                                                                    |
|   2. Bar Stock & Inventory Control          6. Procurement & Vendor PO Engine        9. IAM, RBAC & Argon2id PIN   |
|      - Recipe Depletion / Blind Audit          - 3-Way Matching (PO/GRN/AP)             - 11 Role Persona Vault    |
|                                                                                                                    |
|   3. Front-of-House Waiter POS & BDS        7. Employee Liability & Payroll         10. Audit Vault & Legal        |
|      - Floor Layout / KDS / Tabs               - Auto-Recovery Ledger / Deductions      Non-Repudiation (TRA/EFD)  |
|                                                                                                                    |
|   4. Gear Maintenance & Depreciation                                                                               |
|      - Service Schedules / Tax Rules                                                                               |
|                                                                                                                    |
+--------------------------------------------------------------------------------------------------------------------+
                                      |                                  |
                                      +-----------------+----------------+
                                                        v
+--------------------------------------------------------------------------------------------------------------------+
|                                       EVENT-DRIVEN ENTERPRISE MESSAGE BUS                                          |
|         (AssetDamageDetectedEvent, BarVarianceLoggedEvent, OrderFulfilledEvent, GrnApprovedEvent)                 |
+--------------------------------------------------------------------------------------------------------------------+
```

---

## 2. Comprehensive 10-Module Functional Specifications

### Pillar 1: Operations, Inventory & Physical Custody

---

#### Module 1: Asset & Equipment Management
* **Status:** Core Foundation Implemented (Phase 1).
* **Enterprise Scope:** High-value production equipment (cameras, cinema optics, sound recorders, drones, editing laptops, and production fleet).
* **Core Capabilities:**
  * **Serialized 2D Matrix / QR Tagging:** Industrial-grade barcode indexing for all discrete hardware assets.
  * **Master Photo Visual Baseline:** High-resolution photographic record established at onboarding to document original physical condition and serial plates.
  * **Digital Handshake Checkout:** Dual-party authentication where the borrower inspects the Master Photo on the terminal and signs off with a personal **4-digit PIN**.
  * **Exception-Based Check-in:** One-tap confirmation for undamaged returns. Mandatory camera capture when damage, missing accessories, or swapped components are detected.
* **Inter-Module Contract:**
  * Emits `AssetDamageDetectedEvent { assetId, borrowerId, damagePhotoUrl, estimatedCostTzs }` to **Module 7 (Employee Liability Engine)**.

---

#### Module 2: Bar Stock & Inventory Control
* **Status:** Core Foundation Implemented (Phase 1).
* **Enterprise Scope:** Multi-location hospitality beverage inventory across Central Warehouse and Front Bars/Lounges.
* **Core Capabilities:**
  * **Two-Tier Receiving Protocol (GRN):** Supplier delivery intake logged as `Pending` by Store Keeper; requires digital sign-off from the Managing Director before inventory commits to the Main Store.
  * **Algorithmic Restock Ticketing:** System compares current front-bar stock against reorder points ($ROP$) and sales velocity to generate locked pick lists.
  * **Silent Milliliter Recipe Depletion:** Interlocks with Module 3 to deduct exact ingredients ($30\text{ml}$ spirits, garnishes, bottled beers) upon drink fulfillment.
  * **Blind Shift Handover:** Conceals theoretical quantities from incoming and outgoing bartenders during shift change. Incoming bartender enters physical counts and seals acceptance with their **4-digit PIN**.
* **Inter-Module Contract:**
  * Emits `BarShiftVarianceDetectedEvent { shiftId, outgoingBartenderId, deficitDetails, totalValueTzs }` to **Module 7 (Employee Liability Engine)**.

---

#### Module 3: Front-of-House Waiter POS & Bar Display System (BDS)
* **Status:** Expansion Module (Phase 2/3).
* **Enterprise Scope:** Front-of-house hospitality ordering, table layout orchestration, and real-time beverage dispensing.
* **Core Capabilities:**
  * **Interactive Graphical Floor Layout:** Visual map of venue zones (Main Lounge, VIP Section, Pool Deck, Terrace) showing live table occupancy and order status.
  * **Mobile Waiter Handheld Interface:** Touchscreen ordering for floor staff with immediate dispatch to bar and kitchen terminals over local WebSocket/LAN.
  * **Bar Display System (BDS) Queue:** Real-time visual queue for bartenders showing preparation time, table number, and recipes.
  * **Guest Tab & Split Billing:** Split checks by seat or percentage, guest tab management, and room/corporate charges.
  * **Manager-Gated Comps & Discounts:** Unauthorized free drinks or price overrides are physically blocked; requires Manager Override PIN.
* **Inter-Module Contract:**
  * On order completion, triggers `DrinkFulfilledEvent { items: [{ ingredientId, volumeMl }] }` to **Module 2 (Bar Inventory)** for instant stock deduction.

---

#### Module 4: Equipment Maintenance, Servicing & Asset Depreciation
* **Status:** Expansion Module (Phase 2/3).
* **Enterprise Scope:** Technical upkeep, preventive maintenance, calibration, insurance, and tax depreciation for capital assets.
* **Core Capabilities:**
  * **Preventive Service Schedules:** Automated service countdowns based on runtime hours, trip kilometers, or calendar intervals (e.g., sensor cleaning every 30 days, vehicle service every 5,000 km, lens collimation every 6 months).
  * **Maintenance State Machine:** Transitions assets from `Available` $\rightarrow$ `Under Maintenance` (locking them from borrower checkout) $\rightarrow$ `Serviced` $\rightarrow$ `Decommissioned`.
  * **Vendor Repair Tracking:** Tracks external repair orders, third-party technician invoices, and warranty status.
  * **Automated Asset Depreciation Engine:**
    * Computes Straight-Line and Declining-Balance depreciation monthly for corporate balance sheets:
      $$\text{Monthly Depreciation} = \frac{\text{Initial Cost} - \text{Salvage Value}}{\text{Useful Life (Months)}}$$
  * **Insurance & Compliance Document Vault:** Stores active insurance policies, valuation certificates, and alert triggers for renewal deadlines.

---

### Pillar 2: Commerce, Financial Controls & Procurement

---

#### Module 5: Corporate Invoicing & B2B Billing
* **Status:** Core Foundation Implemented (Phase 1).
* **Enterprise Scope:** Commercial billing for corporate media projects, commercial video shoots, brand campaigns, and private event bookings.
* **Core Capabilities:**
  * **5-Step Guided Billing Wizard:** Standardizes client onboarding (TIN/VRN validation), deliverable line items, automated tax computation, payment terms, and executive locking.
  * **Immutable Sequential Numbering (`INV-YYYY-XXXX`):** Database-level atomic counter guaranteeing strictly ascending, tamper-proof invoice numbers.
  * **Statutory Tax Engine:** Automatically handles standard 18% VAT, zero-rated exports, and withholding tax certificates in line with TRA requirements.
  * **Bank Receipt Reconciliation Ledger:** Invoices can only move from `Sent` to `Paid` upon recording verified bank deposit slips, EFT reference numbers, or Swift confirmations.
  * **Accounts Receivable Aging Telemetry:** Real-time categorization into aging brackets: 0–30 days (Current), 31–60 days (Attention), 61–90 days (Overdue), 90+ days (Critical/Legal).
* **Inter-Module Contract:**
  * Consulted by **Module 8 (Executive BI)** for cashflow forecasting; triggers alerts to **Module 10 (Audit Vault)** upon final seal.

---

#### Module 6: Procurement, Vendor Management & Purchase Orders (PO)
* **Status:** Expansion Module (Phase 2).
* **Enterprise Scope:** Upstream supply chain for beverage replenishment, production hardware acquisitions, and studio consumables.
* **Core Capabilities:**
  * **Requisition to PO Workflow:** Department heads initiate purchase requests; approved requisitions automatically convert to serialized Purchase Orders (`PO-YYYY-XXXX`).
  * **Vendor Contract & Price Catalogue:** Approved vendor database maintaining negotiated unit pricing, lead times, credit terms, and quality scores.
  * **3-Way Matching Engine:** Autonomous financial verification before payment release:
    $$\text{Verification} = \Big(\text{Purchase Order (PO)} \equiv \text{Goods Received Note (GRN)} \equiv \text{Supplier Tax Invoice}\Big)$$
  * **Accounts Payable (AP) Scheduling:** Cash outflow planning based on supplier credit terms (e.g., Net 30, Net 60).
* **Inter-Module Contract:**
  * Passes approved PO details to **Module 2 (Bar Inventory)** to auto-populate provisional GRNs upon physical delivery.

---

#### Module 7: Employee Liability & Payroll Recovery Engine
* **Status:** Critical Link Module (Phase 2).
* **Enterprise Scope:** The financial enforcement mechanism that closes the loop on asset damage claims and bar inventory deficits.
* **Core Capabilities:**
  * **Automated Claim Ingestion:** Automatically ingests incident reports from Module 1 (damaged cameras/swapped gear) and Module 2 (bartender shift deficits).
  * **Dual-Notification & Due Process:**
    * Employee receives digital notification containing photographic evidence, timestamp, and calculated charge.
    * Employee has a 48-hour window to electronically **Accept Liability** or file a formal **Appeal to Managing Director**.
  * **Configurable Amortization / Deduction Plans:**
    * System structures repayment installments adhering to local labor regulations (e.g., maximum 25% net monthly salary deduction):
      $$\text{Monthly Installment} = \min\left(\text{Remaining Debt}, \text{Monthly Salary} \times \text{MaxDeductionRate}\right)$$
  * **Payroll Ledger Export:** Generates unalterable monthly deduction schedules ready for payroll processing.

```
[Module 1: Asset Damage]   [Module 2: Bar Shift Variance]
            |                             |
            +--------------+--------------+
                           |
                           v
        [Module 7: Liability & Recovery Engine]
                           |
       +-------------------+-------------------+
       |                                       |
       v                                       v
[Employee Review & PIN]              [Director Appeal Review]
       |                                       |
       v                                       v
[Installment Plan Created]           [Approved / Adjusted]
       |                                       |
       +-------------------+-------------------+
                           |
                           v
            [Payroll Deduction Schedule]
```

---

### Pillar 3: Governance, Security & Executive Intelligence

---

#### Module 8: Executive BI & Real-Time Telemetry Dashboard
* **Status:** Core Foundation Implemented (Phase 1).
* **Enterprise Scope:** Centralized operational and financial control center for the Managing Director and Executive Board.
* **Core Capabilities:**
  * **Live Operational Pulse:** Instant metrics on Active Gear in the Field, Total Liquid Bar Stock Value, Outstanding AR, and Today's Hospitality Revenue.
  * **Single-Queue Executive Authorizations:** Consolidated view for pending executive actions:
    * Goods Received Notes (GRNs) awaiting stock clearance.
    * Asset purchase requests above threshold value.
    * Formal employee liability appeals.
    * Invoice void / credit note authorizations.
  * **Proactive Anomaly Alerts:** Push notifications for high-risk events (abnormal spirit variance, overdue assets, sequence gaps).

---

#### Module 9: Identity & Access Management (IAM), RBAC & PIN Vault
* **Status:** Core Foundation Implemented (Phase 1).
* **Enterprise Scope:** System-wide identity, terminal authorization, and cryptographic signature management.
* **Core Capabilities:**
  * **11 Segregated Persona Profiles:** Strict permission boundaries preventing cross-department tampering.
  * **Argon2id Hashed PIN Storage:** Personal 4-digit PINs are salted with individual user UUIDs and hashed using `Argon2id` (`m=65536, t=3, p=1`).
  * **Terminal-Hardware Binding:** Dedicated Android POS scanners and tablets are cryptographically bound to specific physical zones (e.g., Front Bar POS cannot initiate Store Keeper GRNs).
  * **Lockout Policy:** 3 consecutive failed PIN attempts immediately disable the account and alert System Administrators.

---

#### Module 10: Legal Non-Repudiation Audit Vault & Regulatory Compliance
* **Status:** Expansion Module (Phase 3).
* **Enterprise Scope:** Immutable forensic record keeping, tax compliance integration, and external audit defense.
* **Core Capabilities:**
  * **Cryptographic Event Chaining:** Every transactional event (PIN handshake, stock deduction, payment entry) is hashed with SHA-256 and chained to preceding records to prevent database tampering:
    $$\text{Hash}_k = \text{SHA256}\Big(\text{EventData}_k \parallel \text{Hash}_{k-1}\Big)$$
  * **TRA Fiscalization Integration (EFD/VFD):** Automated electronic signature and fiscal receipt verification for Tanzania Revenue Authority compliance.
  * **Forensic Audit Viewer:** Read-only interface for external financial auditors and regulatory inspectors.
  * **Photographic Evidence Vault:** Secure object storage maintaining timestamped, watermarked Master and Damage photos with immutable hash checksums.

---

## 3. Inter-Module Data Flow & Event Integration Topology

The 10 modules function as an event-driven distributed system. The following matrix defines cross-module event triggers:

| Event Name | Source Module | Consuming Modules | Action Executed |
| :--- | :--- | :--- | :--- |
| `AssetCheckedOutEvent` | Mod 1 (Assets) | Mod 8 (Exec BI), Mod 10 (Audit) | Updates active field gear metric; appends to non-repudiation ledger. |
| `AssetDamageDetectedEvent`| Mod 1 (Assets) | Mod 7 (Liability), Mod 4 (Maint), Mod 8 | Generates employee liability claim; schedules repair order; alerts MD. |
| `PurchaseOrderApprovedEvent`| Mod 6 (Procure) | Mod 2 (Bar), Mod 8 (Exec BI) | Generates awaiting receipt ticket in Main Store. |
| `GrnDirectorApprovedEvent`| Mod 2 (Bar) | Mod 6 (Procure), Mod 8 (Exec BI) | Releases stock to Main Store; clears 2nd check in 3-way matching. |
| `DrinkFulfilledEvent` | Mod 3 (POS/BDS) | Mod 2 (Bar Inventory) | Triggers milliliter recipe deduction from front-bar inventory. |
| `BarVarianceLoggedEvent`| Mod 2 (Bar) | Mod 7 (Liability), Mod 8 (Exec BI) | Deducts shortfall value from outgoing bartender via liability ledger. |
| `InvoiceFinalizedEvent` | Mod 5 (Invoicing)| Mod 8 (Exec BI), Mod 10 (Audit) | Locks atomic sequence; triggers continuous gap-auditor check. |
| `PaymentReconciledEvent` | Mod 5 (Invoicing)| Mod 8 (Exec BI), Mod 10 (Audit) | Updates aging brackets; registers verified bank reference. |
| `LiabilitySettledEvent` | Mod 7 (Liability)| Mod 8 (Exec BI), Mod 10 (Audit) | Closes employee claim; marks recovery in payroll register. |

---

## 4. Phased Implementation Roadmap

```
+----------------------------------------------------------------------------------------------------+
|                                    PHASED IMPLEMENTATION TIMELINE                                  |
+----------------------------------------------------------------------------------------------------+
|                                                                                                    |
|  [PHASE 1: CORE FOUNDATION (COMPLETED / ACTIVE MVP)]                                               |
|  * Module 1: Asset & Equipment Management (Digital Handshake, Master Photos)                       |
|  * Module 2: Bar Stock & Inventory Control (2-Tier GRN, Blind Handover, Recipe Logic)              |
|  * Module 5: Corporate Invoicing System (Immutable Sequence, 5-Step Wizard, Aging)                 |
|  * Module 8: Executive BI Dashboard (Director Overview & AR Telemetry)                            |
|  * Module 9: IAM & RBAC Security Vault (11 Roles, Argon2id PIN Hashing)                            |
|                                                                                                    |
|  [PHASE 2: COMMERCIAL INTEGRITY & AUTOMATED RECOVERY (NEXT SPRINT)]                                |
|  * Module 7: Employee Liability & Payroll Recovery Engine (Automated damage/variance billing)      |
|  * Module 6: Procurement, Vendor Management & Purchase Orders (3-Way Matching: PO -> GRN -> AP)   |
|                                                                                                    |
|  [PHASE 3: ENTERPRISE SCALE, FRONTLINE AUTOMATION & COMPLIANCE]                                    |
|  * Module 3: Front-of-House Waiter POS & Bar Display System (Graphical Table Layout, BDS Queue)    |
|  * Module 4: Equipment Maintenance, Servicing & Asset Depreciation (Service intervals, Tax rules)  |
|  * Module 10: Legal Non-Repudiation Audit Vault & TRA Fiscal Integration (EFD/VFD, Forensic logs)  |
|                                                                                                    |
+----------------------------------------------------------------------------------------------------+
```

---

## 5. Architectural Standards & Quality Attributes

1. **Deterministic Concurrency & Lock Integrity:**
   - Sequential counters (Invoices, GRNs, POs, Incident Reports) are managed using atomic database sequences with strict constraints to eliminate collision or race conditions across concurrent terminals.
2. **Offline-First Resilience:**
   - Front-bar scanners and POS terminals maintain encrypted local SQLite state. If network drops occur, transactions (orders, blind counts) are signed locally with the user's PIN and synced automatically upon reconnection.
3. **Data Protection & Legal Compliance:**
   - All employee damage photos, receipts, and invoices are stamped with ISO-8601 UTC timestamps, terminal serial numbers, and SHA-256 binary digests, making records admissible in legal and labor court proceedings.
4. **Zero-Trust UI Layering:**
   - UI views do not determine access rights; every RPC or REST endpoint validates session tokens and checks role permissions against the server-side RBAC policy before mutating state.

---

## 6. Official Technology Stack & Engineering Architecture

### 6.1 Frontend: Flutter (Dart 3.5+)
* **Current Operational Target:** **Flutter Web (Google Chrome)**
  * *Strategic Rationale:* Bypasses local developer workstation dependencies (Windows C++ Desktop Build Tools, Visual Studio Community C++ CMake toolchains), enabling immediate hot-reload, zero-install deployment, and universal browser accessibility across office desktops, warehouse PCs, and executive laptops.
* **Target Multi-Platform Matrix:**
  * **Android (`.apk`):** For warehouse handheld Honeywell/Zebra rugged 2D barcode scanners and waiter floor tablets.
  * **Windows (`.exe`):** Direct native Win32 executable compilation for front-bar POS cash registers and accounting workstations when native hardware receipt printers/cash drawers are needed.
  * **Web (`HTML5/CanvasKit`):** Cloud portal for clients, remote directors, and management.

### 6.2 Backend: C# .NET 8 (ASP.NET Core Enterprise Web API)
* **Framework:** .NET 8 LTS (Clean Architecture / CQRS with MediatR).
* **Real-Time Communication:**
  * **SignalR Hubs:** `BarDisplayHub` powers sub-second $(<200\text{ms})$ bidirectional push notifications between Waiter Tablets (Module 3) and the Front Bar Display System (Module 2).
* **Autonomous Daemons (BackgroundServices / Hangfire):**
  * `InvoiceFraudAuditDaemon`: Runs every 15 minutes scanning PostgreSQL for gaps in `INV-YYYY-XXXX`.
  * `AssetMaintenanceTrackerDaemon`: Periodically audits vehicle odometers and camera checkouts to flip overdue assets to `MaintenanceDue`.
  * `BarReorderMonitorService`: Polls front-bar stock levels against min thresholds to auto-generate restock tickets.
* **Security & Non-Repudiation:**
  * Uses `Konscious.Security.Cryptography.Argon2` for salting and hashing employee 4-digit PINs.

### 6.3 Database: PostgreSQL 16+ (Azure Database for PostgreSQL / Docker)
* **Hosting Options:**
  * **Production:** Azure Database for PostgreSQL Flexible Server (Burstable or General Purpose, High Availability with automatic failover).
  * **Development / Staging:** Local Docker container (`postgres:16-alpine`) orchestrated via `docker-compose.yml`.
* **Database Engine Features Leveraged:**
  * **Atomic Sequences (`CREATE SEQUENCE` with `CACHE 1`):** Guarantees zero sequence skipping or race-condition duplication for `INV-YYYY-XXXX` and `GRN-YYYY-XXXX`.
  * **Row-Level Concurrency Locks (`SELECT ... FOR UPDATE`):** Prevents race conditions when multiple bartenders simultaneously fulfill drinks that draw from the same bottle batch.
  * **JSONB Storage:** Maintains unalterable structured audit event payloads and metadata without schema migration friction.

#### Core PostgreSQL DDL Schemas:

```sql
-- 1. Atomic Invoice Counter Sequence
CREATE SEQUENCE seq_invoice_number START WITH 1 INCREMENT BY 1 NO CYCLE CACHE 1;

-- 2. Invoices Table with Immutable Sequence
CREATE TABLE invoices (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    invoice_number VARCHAR(32) NOT NULL UNIQUE,
    client_name VARCHAR(255) NOT NULL,
    tax_identification_number VARCHAR(64),
    subtotal_tzs NUMERIC(15, 2) NOT NULL,
    vat_tzs NUMERIC(15, 2) NOT NULL,
    total_amount_tzs NUMERIC(15, 2) NOT NULL,
    status VARCHAR(32) NOT NULL DEFAULT 'Draft', -- Draft, Sent, Partially Paid, Paid, Voided
    issue_date DATE NOT NULL DEFAULT CURRENT_DATE,
    due_date DATE NOT NULL,
    bank_reference VARCHAR(128),
    created_by_user_id UUID NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    locked_at TIMESTAMPTZ,
    row_checksum VARCHAR(64) NOT NULL
);

-- 3. Bar Stock & Milliliter Recipe Deductions
CREATE TABLE bar_products (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name VARCHAR(255) NOT NULL,
    category VARCHAR(64) NOT NULL,
    unit_type VARCHAR(16) NOT NULL, -- BTL, TOT, CAN
    volume_ml INT NOT NULL DEFAULT 750,
    main_store_units INT NOT NULL DEFAULT 0,
    front_bar_units INT NOT NULL DEFAULT 0,
    front_bar_open_ml INT NOT NULL DEFAULT 0,
    min_reorder_point INT NOT NULL DEFAULT 12,
    price_tzs NUMERIC(12, 2) NOT NULL,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 4. Immutable Audit Ledger Table
CREATE TABLE audit_vault_events (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    sequence_id BIGSERIAL UNIQUE,
    event_type VARCHAR(64) NOT NULL,
    actor_id UUID NOT NULL,
    actor_role VARCHAR(64) NOT NULL,
    target_entity_id VARCHAR(128) NOT NULL,
    payload JSONB NOT NULL,
    verification_method VARCHAR(32) NOT NULL, -- PIN_ARGON2ID, DUAL_SIGNATURE
    terminal_id VARCHAR(64) NOT NULL,
    timestamp_utc TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    prev_event_hash VARCHAR(64),
    current_hash VARCHAR(64) NOT NULL
);
```

### 6.4 Local Development & Docker Orchestration

Developers can spin up the complete backend ecosystem locally using:

```yaml
# docker-compose.yml
version: '3.8'

services:
  magique-db:
    image: postgres:16-alpine
    container_name: magique-postgres
    restart: always
    environment:
      POSTGRES_USER: magique_admin
      POSTGRES_PASSWORD: SecretPostgresPassword123!
      POSTGRES_DB: magique_business_os
    ports:
      - "5432:5432"
    volumes:
      - magique-pgdata:/var/lib/postgresql/data

  magique-api:
    build:
      context: ./backend
      dockerfile: Dockerfile
    container_name: magique-dotnet-api
    restart: always
    environment:
      - ASPNETCORE_ENVIRONMENT=Development
      - ConnectionStrings__DefaultConnection=Host=magique-db;Port=5432;Database=magique_business_os;Username=magique_admin;Password=SecretPostgresPassword123!
    ports:
      - "5000:8080"
    depends_on:
      - magique-db

volumes:
  magique-pgdata:
```

