# Magique Business OS (MBOS) — Backend Engineering Implementation Plan

**Language & Runtime:** C# .NET 8 (LTS) — ASP.NET Core  
**Database:** PostgreSQL 16+ (Azure Database for PostgreSQL / Docker)  
**Real-Time Protocol:** ASP.NET Core SignalR (WebSockets)  
**Client Consumers:** Flutter Web (Chrome), Android APK (Scanners/Tablets), Windows Desktop  
**Document Version:** 1.0.0  
**Target:** Production-Grade Clean Architecture Enterprise Backend  

---

## 1. Solution Architecture & Project Structure

The backend will follow **Clean Architecture (Onion/Hexagonal)** principles to ensure high testability, domain isolation, and independence from external persistence or transport frameworks.

```
Magique.Backend/
├── docker-compose.yml                       # PostgreSQL + pgAdmin + API container orchestration
├── Magique.Backend.sln
│
├── src/
│   ├── Magique.Domain/                      # Core Enterprise Domain (Zero External Dependencies)
│   │   ├── Common/                          # BaseEntity, AggregateRoot, ValueObject, IAuditable
│   │   ├── Entities/
│   │   │   ├── Assets/                      # AssetItem, AssetRequest, CheckoutRecord, DamageIncident
│   │   │   ├── Bar/                         # BarProduct, Recipe, RecipeIngredient, GrnRecord, ShiftHandover
│   │   │   ├── Invoicing/                   # Invoice, InvoiceLineItem, BankPaymentRecord
│   │   │   ├── Liability/                   # LiabilityClaim, RepaymentInstallment, PayrollDeduction
│   │   │   ├── Procurement/                 # PurchaseOrder, PurchaseOrderItem, Vendor
│   │   │   ├── Users/                       # EmployeeUser, RolePermission, UserSession
│   │   │   └── Audit/                       # AuditVaultEvent
│   │   ├── Enums/                           # UserRole (11 roles), AssetStatus, InvoiceStatus, GrnStatus
│   │   └── Events/                          # Domain Events (AssetDamagedEvent, DrinkFulfilledEvent, etc.)
│   │
│   ├── Magique.Application/                 # Application Use Cases & Business Rules
│   │   ├── Common/                          # Interfaces (IDbContext, IStorageService, ICurrentUserService)
│   │   ├── Behaviors/                       # MediatR ValidationBehavior, LoggingBehavior, TransactionBehavior
│   │   ├── Features/                        # CQRS Features grouped by module:
│   │   │   ├── Assets/                      # Commands (CheckoutWithPin, FlagDamage), Queries
│   │   │   ├── Bar/                         # Commands (ApproveGrn, FulfillDrinkOrder, CompleteHandover)
│   │   │   ├── Invoicing/                   # Commands (CreateInvoiceWizard, RecordPayment), Queries
│   │   │   ├── Liability/                   # Commands (SubmitAppeal, GeneratePayrollExport)
│   │   │   └── Auth/                        # Commands (Login, VerifyPin, ResetPin)
│   │   └── Validators/                      # FluentValidation rules
│   │
│   ├── Magique.Infrastructure/              # External Concerns (DB, Cloud, Crypto, Daemons)
│   │   ├── Persistence/
│   │   │   ├── MagiqueDbContext.cs          # EF Core DbContext with Npgsql
│   │   │   ├── Configurations/              # Fluent EntityTypeConfigurations
│   │   │   ├── Migrations/                  # EF Core Migrations
│   │   │   └── Sequences/                   # PostgreSQL Sequence Generators
│   │   ├── Security/
│   │   │   ├── Argon2PinHasher.cs           # Argon2id implementation for 4-digit PINs
│   │   │   └── JwtTokenGenerator.cs         # Signed JWT tokens with role claims
│   │   ├── Storage/
│   │   │   ├── AzureBlobStorageService.cs   # Azure Blob Storage for Master/Damage photos
│   │   │   └── LocalStorageService.cs       # Local file storage for dev/docker
│   │   ├── BackgroundJobs/
│   │   │   ├── InvoiceFraudDaemon.cs        # 15-min autonomous sequence gap detection
│   │   │   ├── StockReorderDaemon.cs        # Continuous threshold & restock ticket generator
│   │   │   └── MaintenanceDueDaemon.cs      # Service interval / odometer inspector
│   │   └── Realtime/
│   │       └── SignalRNotificationSender.cs # Dispatches events to clients via SignalR
│   │
│   └── Magique.Api/                         # Entry Point & HTTP/WebSocket Transport Layer
│       ├── Controllers/                     # REST API Controllers (Assets, Bar, Invoices, Auth, etc.)
│       ├── Hubs/
│       │   └── BarDisplayHub.cs             # Real-time WebSocket Hub (Waiter POS <-> BDS)
│       ├── Middleware/                      # ExceptionHandlingMiddleware, AuditLoggingMiddleware
│       ├── Program.cs                       # Dependency Injection, Middleware Pipeline
│       └── appsettings.json                 # DB Connection strings, JWT secrets, CORS
│
└── tests/
    ├── Magique.Domain.Tests/
    ├── Magique.Application.Tests/
    └── Magique.Integration.Tests/
```

---

## 2. Database & Data Modeling Strategy (PostgreSQL 16+)

### 2.1 Connection Architecture
- **Development / Local:** Local PostgreSQL 16 container via Docker (`Host=localhost;Port=5432;Database=magique_business_os;Username=postgres;Password=Secret123!`).
- **Production:** Azure Database for PostgreSQL Flexible Server with SSL (`Ssl Mode=Require;Trust Server Certificate=true`).

### 2.2 Core PostgreSQL Schema & Native Features
1. **Atomic Sequence Generation:**
   - Sequential, un-editable invoice numbering (`INV-YYYY-XXXX`) and GRN codes (`GRN-YYYY-XXXX`) will be driven by PostgreSQL native sequences with `CACHE 1` to prevent gap creation or race conditions:
   ```sql
   CREATE SEQUENCE IF NOT EXISTS seq_invoices_2026 START 1 INCREMENT 1 NO CYCLE CACHE 1;
   CREATE SEQUENCE IF NOT EXISTS seq_grn_2026 START 1 INCREMENT 1 NO CYCLE CACHE 1;
   CREATE SEQUENCE IF NOT EXISTS seq_po_2026 START 1 INCREMENT 1 NO CYCLE CACHE 1;
   ```
2. **Pessimistic Row-Level Locking (`SELECT FOR UPDATE`):**
   - Implemented via EF Core `FromSqlRaw("SELECT * FROM bar_products WHERE id = {0} FOR UPDATE", productId)` when dispensing drinks. Eliminates race conditions when multiple bartenders draw from the same bottle volume simultaneously.
3. **Append-Only Event Ledger with JSONB:**
   - Audit trail stored in `audit_vault_events` table using PostgreSQL `jsonb` data types with GIN indexing for fast querying and cryptographic SHA-256 block hash chaining.

---

## 3. Step-by-Step Implementation Roadmap

```
+----------------------------------------------------------------------------------------------------+
|                                    BACKEND BUILD SPRINT PIPELINE                                   |
+----------------------------------------------------------------------------------------------------+
|                                                                                                    |
|  [SPRINT 1: SCAFFOLDING, DOCKER & AUTHENTICATION]                                                  |
|  * Setup .NET 8 Solution, Projects & NuGet Packages                                                |
|  * Configure Docker Compose (PostgreSQL 16 + pgAdmin)                                              |
|  * Implement User Persona Model (11 Roles), JWT Auth & Argon2id PIN Hasher                         |
|                                                                                                    |
|  [SPRINT 2: ASSET MANAGEMENT & DIGITAL HANDSHAKE]                                                  |
|  * Asset Registry CRUD & 2D Barcode Serializer                                                     |
|  * Photo Upload & SHA-256 Digest (Master Photo & Damage Evidence)                                 |
|  * Dual-PIN Checkout Verification ("Digital Handshake")                                            |
|  * Exception-Based Damage Logging & Incident Claim Generation                                      |
|                                                                                                    |
|  [SPRINT 3: BAR STOCK, RECIPE ENGINE & SIGNALR BDS]                                                |
|  * 2-Tier GRN Receiving (Store Keeper 'Pending' -> Director 'Approve')                             |
|  * SignalR BarDisplayHub for Real-time Waiter POS -> BDS Queue                                     |
|  * Milliliter Recipe Auto-Depletion Engine with Concurrency Locks                                  |
|  * Blind Shift Handover Variance Calculation & Auto-Billing                                        |
|                                                                                                    |
|  [SPRINT 4: CORPORATE INVOICING & FRAUD DETECTION DAEMON]                                          |
|  * 5-Step Invoicing Wizard API & TRA 18% VAT Engine                                                |
|  * Atomic Sequence Lock Engine (INV-YYYY-XXXX)                                                     |
|  * BackgroundService: Autonomous 15-Minute Fraud Gap Daemon                                        |
|  * Bank Deposit Slip Reconciliation Ledger & Accounts Receivable Aging                             |
|                                                                                                    |
|  [SPRINT 5: LIABILITY ENGINE, PROCUREMENT & AUDIT VAULT]                                           |
|  * Employee Liability Ledger (Damage Claims + Shift Deficits -> Payroll Deductions)               |
|  * Procurement & 3-Way Matching Engine (PO == GRN == Supplier Invoice)                             |
|  * Cryptographic SHA-256 Audit Vault Event Chaining                                               |
|  * Swagger / OpenAPI Polish & Flutter Web Integration                                              |
+----------------------------------------------------------------------------------------------------+
```

---

## 4. Subsystem Detailed Specifications

### Subsystem A: Authentication, RBAC & Argon2id PIN Vault
* **Technology:** ASP.NET Core Identity / JWT, `Konscious.Security.Cryptography.Argon2`.
* **Endpoints:**
  * `POST /api/v1/auth/login` — Returns JWT with `Role`, `Department`, and `AuthorizedModules` claims.
  * `POST /api/v1/auth/verify-pin` — Validates 4-digit secret PIN against stored Argon2id hash.
  * `POST /api/v1/auth/change-pin` — Authenticated PIN modification.
  * `POST /api/v1/auth/unlock-user` — Admin endpoint to reset accounts locked due to 3 failed PIN attempts.

### Subsystem B: Asset Management & Digital Handshake
* **Endpoints:**
  * `POST /api/v1/assets` — Register asset with tamper-proof barcode and baseline Master Photo (multipart/form-data).
  * `GET /api/v1/assets/{code}` — Query asset by scanned 2D barcode.
  * `POST /api/v1/assets/requests` — Submit requisition (Requester).
  * `PATCH /api/v1/assets/requests/{id}/approve` — Authorize requisition (Department Head).
  * `POST /api/v1/assets/checkout` — Executes **Digital Handshake**:
    * Requires `AssetCode`, `RequesterId`, `StoreKeeperId`, `RequesterPin`.
    * Validates PIN with Argon2id; commits custody; flips status to `In Use`.
  * `POST /api/v1/assets/checkin` — Check-in verification:
    * Clean: Status $\rightarrow$ `Available`.
    * Exception: If `IsDamaged == true`, requires `DamagePhoto`, condition notes. Emits `AssetDamageDetectedEvent` to auto-bill borrower.

### Subsystem C: Bar Stock, Silent Recipe Engine & SignalR BDS
* **SignalR Real-Time Hub:** `/hubs/bar-display`
  * Client method `SendOrderToBar(OrderTicketDto ticket)` broadcast to Front Bar BDS screens.
  * Client method `FulfillTicket(Guid ticketId)` broadcast to waiter floor tablets.
* **Endpoints:**
  * `POST /api/v1/bar/grn` — Store Keeper logs incoming shipment (`Status: Pending`).
  * `PATCH /api/v1/bar/grn/{id}/approve` — Director approves GRN; commits units to `MainStoreUnits`.
  * `POST /api/v1/bar/orders/fulfill` — Bartender completes ticket:
    * Deducts $30\text{ml}$ / full unit per recipe item using PostgreSQL row locks.
  * `POST /api/v1/bar/handover/start` — Generates blind count sheet (expected quantities masked).
  * `POST /api/v1/bar/handover/complete` — Incoming bartender submits physical count + **4-digit PIN**:
    * Computes $\Delta = \text{Actual} - \text{Theoretical}$.
    * If $\Delta < 0$, generates billable liability record against outgoing bartender.

### Subsystem D: Corporate Invoicing & Fraud Gap Daemon
* **Endpoints:**
  * `POST /api/v1/invoices` — 5-Step creation wizard. Atomically executes `nextval('seq_invoices_2026')` and stamps `INV-2026-XXXX`.
  * `GET /api/v1/invoices/{id}/pdf` — Streams immutable signed PDF invoice.
  * `POST /api/v1/invoices/{id}/payments` — Records bank deposit reference and shifts state to `Partially Paid` or `Paid`.
  * `GET /api/v1/invoices/telemetry/aging` — Returns Accounts Receivable aging brackets (0-30, 31-60, 61-90, 90+ days).
* **Autonomous Fraud Gap Daemon (`InvoiceFraudDaemon.cs`):**
  * Implemented as an `IHostedService` running every 15 minutes.
  * Executes query:
    ```sql
    WITH numbered AS (
      SELECT regexp_replace(invoice_number, '\D','','g')::int AS num
      FROM invoices
    )
    SELECT prev + 1 AS missing_start, curr - 1 AS missing_end
    FROM (
      SELECT num AS curr, LAG(num) OVER (ORDER BY num) AS prev
      FROM numbered
    ) t
    WHERE curr > prev + 1;
    ```
  * If missing sequences exist, immediately sends high-priority notification to the Managing Director and flags the incident in the audit ledger.

### Subsystem E: Employee Liability & Payroll Recovery Engine
* **Endpoints:**
  * `GET /api/v1/liability/claims` — Lists claims from damaged assets or bar deficits.
  * `POST /api/v1/liability/claims/{id}/appeal` — Employee submits explanation/appeal.
  * `PATCH /api/v1/liability/claims/{id}/director-ruling` — Managing Director accepts/modifies claim.
  * `GET /api/v1/liability/payroll-deductions/export` — Generates monthly payroll deduction schedule (strictly adhering to max 25% salary cap).

---

## 5. Technology Dependencies & NuGet Packages

The .NET 8 solution will utilize the following enterprise packages:

| Package | Version | Purpose |
| :--- | :--- | :--- |
| `Npgsql.EntityFrameworkCore.PostgreSQL` | `8.0.x` | EF Core provider for PostgreSQL 16+ |
| `MediatR` | `12.x` | In-process mediator for CQRS pattern |
| `FluentValidation.AspNetCore` | `11.x` | Request validation pipeline |
| `Konscious.Security.Cryptography.Argon2`| `1.3.x` | Argon2id 4-digit PIN hashing |
| `Microsoft.AspNetCore.Authentication.JwtBearer` | `8.0.x` | JWT Bearer authentication |
| `Azure.Storage.Blobs` | `12.x` | Azure Blob Storage SDK for Master/Damage photos |
| `QuestPDF` | `2024.x`| Deterministic immutable PDF invoice generation |
| `Swashbuckle.AspNetCore` | `6.5.x` | OpenAPI / Swagger API explorer |
| `Serilog.AspNetCore` | `8.x` | Structured enterprise logging to PostgreSQL / console |

---

## 6. Dockerized Local Setup (`docker-compose.yml`)

```yaml
version: '3.8'

services:
  magique-postgres:
    image: postgres:16-alpine
    container_name: magique-postgres
    restart: unless-stopped
    environment:
      POSTGRES_USER: magique_user
      POSTGRES_PASSWORD: MagiqueSecretPassword2026!
      POSTGRES_DB: magique_business_os
    ports:
      - "5432:5432"
    volumes:
      - postgres_data:/var/lib/postgresql/data
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U magique_user -d magique_business_os"]
      interval: 5s
      timeout: 5s
      retries: 5

  magique-api:
    build:
      context: .
      dockerfile: src/Magique.Api/Dockerfile
    container_name: magique-api
    restart: unless-stopped
    environment:
      - ASPNETCORE_ENVIRONMENT=Development
      - ConnectionStrings__DefaultConnection=Host=magique-postgres;Port=5432;Database=magique_business_os;Username=magique_user;Password=MagiqueSecretPassword2026!
      - JwtSettings__Secret=MagiqueGroupSuperSecretKey2026EnterpriseLengthMustBeLongerThan32Chars!
      - JwtSettings__Issuer=MagiqueBusinessOS
      - JwtSettings__Audience=MagiqueClients
    ports:
      - "5000:8080"
    depends_on:
      magique-postgres:
        condition: service_healthy

volumes:
  postgres_data:
```

---

## 7. Next Actionable Step

To begin scaffolding the backend:
1. Initialize the solution structure `Magique.Backend.sln` under a `/backend` directory.
2. Create the 4 core projects (`Domain`, `Application`, `Infrastructure`, `Api`).
3. Setup `MagiqueDbContext` and run the initial migration targeting PostgreSQL.
4. Wire up the Flutter HTTP client to point to `http://localhost:5000/api/v1`.
