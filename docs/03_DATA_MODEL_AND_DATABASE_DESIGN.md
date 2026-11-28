# Data Model & Database Design Specification
## Magique Business Operating System (MBOS)

| Document Control Field | Value |
| :--- | :--- |
| **Document ID** | `DOC-MBOS-003` |
| **Document Title** | Data Model & Database Design Specification |
| **Version** | `2.0.0` |
| **Status** | `Approved — Official Baseline` |
| **Classification** | `Confidential / Internal Engineering & Management` |
| **SDLC Phase** | `Phase 2: Detailed Database & Domain Design` |
| **Effective Date** | `2026-11-24` |
| **Prepared By** | `Lead Systems Architect & Backend Team` |
| **Parent Document** | [`DOC-MBOS-000` — Master System Documentation](../PROJECT_DOCUMENTATION.md) |

---

## 1. Database Engine & Storage Standards

| Parameter | Specification |
| :--- | :--- |
| **RDBMS Engine** | **PostgreSQL 16+** (`postgres:16-alpine` local/VPS; Azure Database for PostgreSQL Flexible Server in cloud) |
| **ORM & Migrations** | Entity Framework Core 9 (`Npgsql.EntityFrameworkCore.PostgreSQL`), auto-migrated on API startup (`context.Database.MigrateAsync()`) |
| **Primary Key Strategy** | Universally Unique Identifiers (`UUID` / `Guid`) across all business entities |
| **Optimistic Concurrency** | Native PostgreSQL `xmin` system column configured via `.IsRowVersion()` on `AssetItem`, `BarProduct`, `Invoice`, and `IdentityCodeSequence` |
| **Monetary Precision** | Fixed-point `DECIMAL` in Tanzanian Shillings (`TZS`) or subsidiary base currency |
| **Timestamp Standard** | UTC (`DateTime.UtcNow`) with `Npgsql.EnableLegacyTimestampBehavior` compatibility enabled |
| **Schema Source of Truth** | `backend/src/Magique.Infrastructure/Persistence/MagiqueDbContext.cs` & Fluent `Configurations/` |

---

## 2. Logical Schema Domains (31 Core Entities)

The database is partitioned into **6 logical enterprise domains**, totaling **31 persisted entity sets**:

### 2.1 Domain 1: Organization, HR & System Configuration (`org`)
| Entity (`DbSet`) | Primary Responsibility |
| :--- | :--- |
| `BusinessUnit` (`BusinessUnits`) | Holding subsidiaries/companies (code, name, business type, TIN, VRN, office location, currency, active flag). |
| `Location` (`Locations`) | Physical sites per Business Unit (Headquarters, Branch, Warehouse, Lounge, Bar, Studio). |
| `Department` (`Departments`) | Organizational departments scoped to a Business Unit (code, name, description). |
| `EmployeeProfile` (`EmployeeProfiles`) | Extended HR metadata linked to staff accounts (job title, employment details, contact metadata). |
| `IdentityCodeSequence` (`IdentityCodeSequences`) | Atomic per-prefix counter generating unique staff codes (`EMP-XXXX`, `CON-XXXX`, `EXT-XXXX`) with `xmin` concurrency lock. |
| `SystemSetting` (`SystemSettings`) | Key-value enterprise configuration store for Organization, Security Policies, Finance/VAT, and Notification settings. |
| `HardwareDevice` (`HardwareDevices`) | Centralized registry of physical peripherals (Receipt Printers, Label Printers, Barcode Scanners, Cash Drawers) bound to Business Units & Locations. |

### 2.2 Domain 2: Identity & Access Management (`iam`)
| Entity (`DbSet`) | Primary Responsibility |
| :--- | :--- |
| `EmployeeUser` (`Users`) | Master identity record: email, official employee code, `AccountStatus`, `UserRole`, `UserScope`, PBKDF2 password hash, Argon2id 4-digit PIN hash, `SecurityStamp`, failed login/PIN counters, lockout timestamps. |
| `RoleDefinition` (`Roles`) | Normalized role catalog for enterprise RBAC. |
| `PermissionDefinition` (`Permissions`) | Catalog of all 33 granular `resource:action` permission strings. |
| `RolePermissionGrant` (`RolePermissions`) | Many-to-many mapping of Roles to Permissions. |
| `UserBusinessUnitRole` (`UserBusinessUnitRoles`) | Multi-subsidiary role assignments enabling scoped cross-company authorization. |
| `RefreshToken` (`RefreshTokens`) | Single-use rotating refresh tokens tracking token family, creation/expiry timestamps, revocation reason, and replacement hash for reuse breach detection. |

### 2.3 Domain 3: Fixed Assets, Custody & Maintenance (`assets`)
| Entity (`DbSet`) | Primary Responsibility |
| :--- | :--- |
| `AssetCategory` (`AssetCategories`) | Standardized asset classification taxonomy. |
| `AssetItem` (`Assets`) | Master asset record supporting Serialized & Bulk tracking (`TotalQuantity`, `AvailableQuantity`), compact `ShortTag` (`MQ-0042`), full barcode `Code`, serial number, valuation/depreciation metadata, `MasterPhotoUrl`, `MasterPhotoSha256`, `AssetStatus`, `DamagePendingAssessment`, and `xmin` concurrency lock. |
| `AssetRequest` (`AssetRequests`) | Employee booking requisitions (`AR-YYYY-XXX`) with requested dates, business purpose, approval status, reviewer ID, and approval timestamp. |
| `AssetCheckoutLog` (`AssetCheckoutLogs`) | Immutable custody handover ledger capturing borrower, store keeper, purpose, project name, quantity dispatched/returned, PIN verification status, timestamps, and damage evidence. |
| `AssetMaintenanceIncident` (`AssetMaintenanceIncidents`) | Workshop repair and damage incident records capturing description, photo evidence, estimated vs. actual repair cost (TZS), fundi/workshop invoice reference, and settlement status. |
| `AssetDepreciationLedger` (`AssetDepreciationLedgers`) | Periodic fixed-asset depreciation journal entries per asset. |
| `PreventiveMaintenanceSchedule` (`PreventiveMaintenanceSchedules`) | Scheduled servicing intervals and due dates for technical equipment. |

### 2.4 Domain 4: Finance, Clients & Vendors (`finance`)
| Entity (`DbSet`) | Primary Responsibility |
| :--- | :--- |
| `ClientProfile` (`ClientProfiles`) | Corporate B2B client registry (name, TIN, VRN, billing address, email, phone, `MaxCreditLimit`). |
| `Vendor` (`Vendors`) | Approved suppliers and workshop/fundi vendors for procurement and repairs. |
| `Invoice` (`Invoices`) | Corporate financial document (`DocumentType`: ProForma / TaxInvoice), immutable sequential number, subtotal, VAT, grand total, paid balance, status state machine, and `xmin` concurrency lock. |
| `InvoiceLineItem` (`InvoiceLineItems`) | Individual billable scope items (`Description`, `Quantity`, `UnitPriceTzs`, line total) belonging to an `Invoice`. |
| `PaymentRecord` (`PaymentRecords`) | Immutable bank/cash receipt entries reconciled against an `Invoice` (amount, payment method, bank reference, actor ID, timestamp). |
| `InvoiceSequence` (`InvoiceSequences`) | Atomic per-BusinessUnit / per-Year / per-DocumentType sequence counter guaranteeing gapless invoice numbering. |

### 2.5 Domain 5: Hospitality, Bar POS & Stock Ledger (`hospitality`)
| Entity (`DbSet`) | Primary Responsibility |
| :--- | :--- |
| `BarProduct` (`BarProducts`) | Beverage SKU master record (`MainStoreUnits`, `FrontBarUnits`, `VolumeMl`, `PriceTzs`, `MinReorderPoint`, open-bottle tracking) with `xmin` concurrency lock. |
| `BarStockMovement` (`BarStockMovements`) | Immutable movement ledger for GRN receipts, main-store-to-front-bar transfers, recipe depletions, breakages, and blind shift variance adjustments. |
| `BarOrder` (`BarOrders`) | Guest table order headers submitted by floor staff and fulfilled at the bar. |
| `BarOrderItem` (`BarOrderItems`) | Line items referencing `DrinkRecipe` / `BarProduct` quantities per `BarOrder`. |
| `DrinkRecipe` (`DrinkRecipes`) | Sellable beverage menu items mapped to exact ingredient deductions. |
| `DrinkRecipeIngredient` (`DrinkRecipeIngredients`) | Exact milliliter or unit deduction quantity per `BarProduct` ingredient in a `DrinkRecipe`. |

### 2.6 Domain 6: Security Audit & Notifications (`audit`)
| Entity (`DbSet`) | Primary Responsibility |
| :--- | :--- |
| `SecurityAuditLog` (`SecurityAuditLogs`) | Append-only cryptographic audit ledger containing `PreviousHash` and `EntryHash` (SHA-256 chain), actor ID/role, category, action, target entity, IP address, success flag, and metadata payload. |
| `Notification` (`Notifications`) | Persistent user notifications (category, severity, title, message, action link, read status, created timestamp) pushed via SSE. |
| `UserDeviceToken` (`UserDeviceTokens`) | Registered FCM / APNs / Web Push tokens per user device for external push notifications. |

---

## 3. Core Entity-Relationship Diagram (ERD)

```mermaid
erDiagram
    BusinessUnit ||--o{ Department : contains
    BusinessUnit ||--o{ Location : operates
    BusinessUnit ||--o{ EmployeeUser : employs
    BusinessUnit ||--o{ HardwareDevice : registers
    BusinessUnit ||--o{ AssetItem : owns
    BusinessUnit ||--o{ BarProduct : stocks
    BusinessUnit ||--o{ Invoice : issues

    EmployeeUser ||--o{ RefreshToken : holds
    EmployeeUser ||--o{ UserBusinessUnitRole : assigned
    EmployeeUser ||--o{ AssetRequest : submits
    EmployeeUser ||--o{ AssetCheckoutLog : borrows_or_dispatches
    EmployeeUser ||--o{ Notification : receives
    EmployeeUser ||--o{ UserDeviceToken : registers

    AssetCategory ||--o{ AssetItem : classifies
    AssetItem ||--o{ AssetRequest : requested_in
    AssetItem ||--o{ AssetCheckoutLog : tracked_in
    AssetItem ||--o{ AssetMaintenanceIncident : incurs
    AssetItem ||--o{ AssetDepreciationLedger : depreciates_in
    AssetItem ||--o{ PreventiveMaintenanceSchedule : scheduled_for

    ClientProfile ||--o{ Invoice : billed_to
    Invoice ||--o{ InvoiceLineItem : contains
    Invoice ||--o{ PaymentRecord : settled_by
    BusinessUnit ||--o{ InvoiceSequence : numbers

    BarProduct ||--o{ BarStockMovement : logs
    BarProduct ||--o{ DrinkRecipeIngredient : consumed_by
    DrinkRecipe ||--o{ DrinkRecipeIngredient : composed_of
    BarOrder ||--o{ BarOrderItem : includes
```

---

## 4. Concurrency, Integrity & Sequence Guarantees

1. **Gapless Financial & Identity Numbering:**
   - `InvoiceSequenceGenerator` locks and increments `InvoiceSequence` atomically per `(BusinessUnitId, DocumentType, Year)` so two simultaneous accountants can never generate duplicate or skipped numbers.
   - `EmployeeCodeGenerator` locks and increments `IdentityCodeSequence` per user type prefix (`EMP`, `CON`, `EXT`) with optimistic `xmin` protection.
2. **Optimistic Concurrency Control (`xmin`):**
   - Concurrent updates to `AssetItem` (e.g., two storekeepers dispatching the last bulk cable), `BarProduct` (simultaneous bartender recipe depletions), or `Invoice` (simultaneous payment registrations) are guarded by PostgreSQL's `xmin` row version check, throwing `DbUpdateConcurrencyException` rather than silently overwriting balances.
3. **Append-Only Audit Hash Chaining:**
   - Every `SecurityAuditLog` row computes `EntryHash = SHA256(PreviousHash + Timestamp + Actor + Action + Target + Payload)`. Any retroactive row edit, deletion, or backdating immediately breaks the mathematical chain detected by `GET /api/v1/audit/verify-integrity`.
4. **Media Integrity Binding:**
   - Binary uploads (Master Photos, Damage Evidence) compute SHA-256 digests stored directly alongside their `MasterPhotoUrl` / incident records to detect image substitution.

---

## 5. Related Official Documents

- [`DOC-MBOS-002` — System Architecture Design](./02_SYSTEM_ARCHITECTURE_DESIGN.md)
- [`DOC-MBOS-004` — API Interface Specification](./04_API_INTERFACE_SPECIFICATION.md)
- [`DOC-MBOS-005` — Security, IAM & Audit Specification](./05_SECURITY_IAM_AND_AUDIT_SPECIFICATION.md)
- [`DOC-MBOS-008` — Deployment, Infrastructure & DR](./08_DEPLOYMENT_INFRASTRUCTURE_AND_DR.md)

---

## 6. Revision History

| Version | Date | Author | Summary of Changes |
| :--- | :--- | :--- | :--- |
| `1.0.0` | `2026-10-01` | Backend Architecture Team | Initial planned DDL schema in `BACKEND_IMPLEMENTATION_PLAN.md`. |
| `2.0.0` | `2026-11-24` | Lead Systems Architect | Formalized as-built 31-entity PostgreSQL 16 schema, 6 logical domains, ERD, and `xmin` concurrency controls. |
