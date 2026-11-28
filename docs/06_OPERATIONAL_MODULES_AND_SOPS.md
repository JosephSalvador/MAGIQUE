# Operational Modules & Standard Operating Procedures (SOPs)
## Magique Business Operating System (MBOS)

| Document Control Field | Value |
| :--- | :--- |
| **Document ID** | `DOC-MBOS-006` |
| **Document Title** | Operational Modules & Standard Operating Procedures (SOPs) |
| **Version** | `2.0.0` |
| **Status** | `Approved — Official Baseline` |
| **Classification** | `Confidential / Internal Operations & Engineering` |
| **SDLC Phase** | `Phase 2: Functional Workflow Design & Operational SOP` |
| **Effective Date** | `2026-11-24` |
| **Prepared By** | `Operations & Systems Design Team` |
| **Parent Document** | [`DOC-MBOS-000` — Master System Documentation](../PROJECT_DOCUMENTATION.md) |

---

## 1. Purpose

This document defines the official functional workflows, state machines, mathematical governance formulas, and Standard Operating Procedures (SOPs) for the core operational modules of MBOS:
1. **Module 1:** Asset & Equipment Management (Custody, Pragmatic Dispatch, Workshop Repair)
2. **Module 2:** Bar Stock & Hospitality Inventory Control (2-Tier GRN, Recipe Engine, Blind Audit)
3. **Module 3:** Corporate Invoicing & Accounts Receivable (Immutable Sequencing, Pro-Forma Conversion, Payment Reconciliation)
4. **Module 4:** Real-Time Notifications, Enterprise Settings & Exception Playbooks

---

## 2. Module 1: Asset & Equipment Management

### 2.1 Asset Tracking Modes
- **Serialized Assets (`Serialized`):** Individual high-value gear (cameras, lenses, MacBooks, mixing consoles) tracked 1:1 with serial number, valuation, Master Photo baseline, and compact short tag (e.g., `MQ-0042`).
- **Bulk Quantity Assets (`BulkQuantity`):** Pooled accessories (XLR cables, mic stands, rigging clamps) tracked by `TotalQuantity` and `AvailableQuantity` under a single group tag (e.g., `MQ-CBL-01`).

### 2.2 End-to-End Custody & Exception Workflow

```mermaid
sequenceDiagram
    participant SK as Asset Store Keeper
    participant BR as Borrower / Crew
    participant DH as Department Head
    participant SYS as MBOS Ledger

    BR->>SYS: 1. Submit Booking Request (Asset, Dates, Purpose)
    DH->>SYS: 2. Review & Approve Request (Step-Up PIN)
    Note over SYS: Request Status -> Approved

    SK->>SYS: 3. Scan ShortTag / 2D QR (GET /assets/lookup/{query})
    SYS-->>SK: Return Asset Details + Master Photo Baseline
    BR->>SK: 4. Physically inspect gear vs Master Photo
    BR->>SYS: 5. Enter 4-Digit PIN (Digital Handshake Checkout)
    Note over SYS: Status -> InUse | Borrower legally liable

    alt Pristine Return
        SK->>SYS: 6a. Pragmatic Check-In (IsDamaged = false)
        Note over SYS: AvailableQuantity restored | Status -> Available
    else Damaged / Swapped Return (Exception Flow)
        SK->>SYS: 6b. Upload Damage Photo (SHA-256) + Check-In (IsDamaged = true)
        Note over SYS: Status -> AtWorkshopRepair | DamagePendingAssessment = true
        SK->>SYS: 7. Settle Workshop Repair Invoice (Actual Cost TZS + Fundi Ref + Step-Up PIN)
        Note over SYS: Asset restored to Available | Liability recorded
    end
```

### 2.3 Operational SOPs
1. **30-Second Quick Registration (`POST /api/v1/assets/quick-register`):**
   - Store Keeper selects Business Unit, enters Name, Category, Tracking Type (`Serialized`/`BulkQuantity`), Value (TZS), and captures a high-resolution **Master Photo**.
   - System auto-generates a compact `ShortTag` (e.g., `MQ-0042`) and immediately enables printing a 50mm×50mm Hybrid QR+1D thermal sticker.
2. **Digital Handshake vs. Pragmatic Event Dispatch:**
   - **Formal Handshake (`POST /api/v1/assets/checkout`):** Enforces borrower Argon2id PIN verification for high-value custody sign-off.
   - **Pragmatic Dispatch (`POST /api/v1/assets/dispatch`):** Streamlined gig/concert packing list dispatch supporting flexible project names (e.g., *"Mlimani City Concert"*), personal staff custody (*"My In-Hand Gear"*), or permanent venue mounting, including partial bulk quantities.
3. **Exception Check-In & Deferred Repair Settlement:**
   - Clean returns immediately restore stock availability.
   - Damaged returns transition the item to `AtWorkshopRepair` with `DamagePendingAssessment = true`, allowing operations to continue without guessing repair costs upfront.
   - Once the technician (*fundi*) or workshop issues a physical quote/receipt, the Store Manager invokes `POST /api/v1/assets/{tagOrCode}/settle-repair` with Step-Up PIN confirmation to log the actual TZS cost and return the asset to service.

---

## 3. Module 2: Bar Stock & Hospitality Inventory Control

### 3.1 Two-Tier Inventory Architecture & Mathematical Governance
Bar inventory is partitioned into **Main Store (`MainStoreUnits`)** and **Front Bar (`FrontBarUnits`)**:

- **Recipe Depletion Equation:** For a sellable drink $D$ composed of $k$ ingredients with exact volume $\text{Volume}_{i, \text{ml}}$ and order quantity $Q$:
  $$\text{FrontBarStock}_{i, \text{new}} = \text{FrontBarStock}_{i, \text{current}} - \left(Q \times \text{Volume}_{i, \text{ml}}\right)$$
- **Blind Shift Variance Equation:**
  $$\Delta_i = \text{PhysicalCount}_i - \left(\text{OpeningStock}_i + \text{TransfersIn}_i - \text{RecipeDepletions}_i - \text{ApprovedBreakages}_i\right)$$
  - $\Delta_i = 0$: Clean shift closure.
  - $\Delta_i < 0$: Shortage flagged; financial loss calculated as $|\Delta_i| \times \text{UnitCost}_i$ and logged to audit/management.

### 3.2 Bar Operations SOP
1. **Supplier Receiving (GRN — `POST /api/v1/bar/products/{id}/receive`):** Main Store Manager inspects physical delivery against supplier note, records GRN reference and unit count, and authorizes via Step-Up PIN.
2. **Front Bar Replenishment (`POST /api/v1/bar/products/{id}/transfer`):** Store Manager transfers required bottles from `MainStoreUnits` to `FrontBarUnits` with Step-Up PIN confirmation; movement is recorded in `BarStockMovements`.
3. **Recipe Dispensing (`POST /api/v1/bar/dispense`):** Bartender fulfills drink order; Recipe Engine atomically deducts exact ml/units from Front Bar inventory under `xmin` concurrency protection.
4. **Blind Shift Handover Audit (`POST /api/v1/bar/blind-audit`):** Expected theoretical stock is masked on the UI. Staff physically count bottles/open gauges, submit counts with Step-Up PIN, and the server unmasks and records any variance.

---

## 4. Module 3: Corporate Invoicing & Accounts Receivable

### 4.1 Immutable Document Lifecycle
```mermaid
stateDiagram-v2
    [*] --> ProForma: Create Pro-Forma\n(Atomic Seq: PF-YYYY-XXXX)
    [*] --> IssuedTaxInvoice: Create Direct Tax Invoice\n(Atomic Seq: INV-YYYY-XXXX)
    ProForma --> IssuedTaxInvoice: Convert Pro-Forma + Step-Up PIN\n(Assigns Atomic INV-YYYY-XXXX)
    IssuedTaxInvoice --> PartiallyPaid: Register Partial Payment + Step-Up PIN
    PartiallyPaid --> Paid: Register Final Payment + Step-Up PIN
    IssuedTaxInvoice --> Paid: Register Full Payment + Step-Up PIN
```

### 4.2 Billing & AR SOP
1. **Client KYC Registration (`POST /api/v1/clients`):** Accountant registers corporate clients with verified TIN, VRN, billing address, contact email/phone, and optional `MaxCreditLimit`.
2. **Invoice Issuance (`POST /api/v1/invoices`):** Accountant selects Business Unit, Client, Document Type (`ProForma` or `TaxInvoice`), and line items. The server computes subtotal, statutory VAT (configurable default 18%), grand total, and atomically locks the next sequence number via `InvoiceSequenceGenerator`.
3. **Pro-Forma Conversion (`POST /api/v1/invoices/{id}/convert`):** Upon client commercial sign-off, authorized finance staff converts a Pro-Forma into an official Tax Invoice with Step-Up PIN verification.
4. **Payment Reconciliation (`POST /api/v1/invoices/{id}/payments`):** When bank/cash funds are verified, Accountant logs amount (TZS), payment method, and bank slip reference with Step-Up PIN. Invoices transition automatically to `PartiallyPaid` or `Paid`.
5. **Client Statements (`GET /api/v1/invoices/clients/{clientId}/statement`):** Generates formal date-range AR statements showing opening balance, billed invoices, payments received, and closing balance.

---

## 5. Module 4: Real-Time Notifications, Localization & Exception Playbooks

### 5.1 Real-Time Notification Pipeline
- **Phase 1 (Persistence):** Operational triggers (pending staff registration, asset request, damage alert, low bar stock, invoice payment) persist to `Notifications` in PostgreSQL.
- **Phase 2 (Live SSE Push):** `NotificationBroadcaster` streams events over `GET /api/v1/notifications/stream` to active user sessions (`NotificationStreamService` in Flutter).
- **Phase 3 (Scheduled & External Channels):** `NotificationSchedulerService` runs periodic background checks and dispatches via configured SMTP email, outbound webhooks, or registered device push tokens (`UserDeviceTokens`).

### 5.2 Bilingual Operations (English / Kiswahili)
- All operational labels, hub cards, menus, and thermal receipts (`EscPosReceiptService`) support instant runtime switching between **English** and **Kiswahili** via `AppStrings` (`lib/core/localization/app_strings.dart`).

### 5.3 Standard Operational Exception Playbooks
| Operational Exception | Severity | Mandatory SOP Action |
| :--- | :--- | :--- |
| **Physical asset label damaged or unreadable** | Medium | Verify engraved manufacturer serial number via `GET /assets/lookup/{serial}` and reprint replacement thermal sticker (`IndustrialLabelService`). |
| **Employee forgets 4-digit PIN or triggers lockout** | Medium | Present physical staff ID to System Administrator or Managing Director to execute `POST /api/v1/users/{id}/unlock` (requires Admin Step-Up PIN). |
| **Blind shift variance detected ($\Delta < 0$)** | High | Immediate physical recount with Bar Operations Manager; shortage remains immutably recorded in `BarStockMovements` and `SecurityAuditLogs`. |
| **Audit integrity verification reports mismatch** | Critical | Freeze affected administrative accounts, export PostgreSQL WAL/audit logs, and escalate immediately to Managing Director & external auditor. |
| **Field connectivity lost during live gig dispatch** | Medium | Store Keeper continues scanning; `OfflineSyncQueue` buffers dispatches/check-ins and auto-flushes every 45 seconds upon reconnection. |

---

## 6. Revision History

| Version | Date | Author | Summary of Changes |
| :--- | :--- | :--- | :--- |
| `1.0.0` | `2026-10-01` | Operations Team | Initial SOPs embedded in `PROJECT_DOCUMENTATION.md`. |
| `2.0.0` | `2026-11-24` | Operations & Systems Design Team | Extracted into dedicated official SOP specification adding Quick Register, Pragmatic Dispatch/Check-In, Deferred Workshop Repair, Pro-Forma Conversion, SSE Notifications, and EN/SW bilingual workflows. |
