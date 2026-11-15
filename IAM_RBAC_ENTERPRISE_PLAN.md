# Magique Business OS (MBOS) — Enterprise IAM & RBAC Master Architecture Plan

**Document Version:** 1.0.0-ENTERPRISE  
**System:** Magique Identity & Access Management (IAM) & Role-Based Access Control (RBAC)  
**Target:** Scalable Multi-Staff Authorization, Module-Gated Workspaces & Terminal Binding  
**Runtime:** C# .NET 8 (LTS) Web API + PostgreSQL 16+ + Flutter Client  

---

## 1. Executive Summary & Security Philosophy

Magique Group employs a diverse, multi-department workforce: executive leadership, media production crews, warehouse storekeepers, front-bar bartenders, service floor waiters, and corporate billing accountants. In a multi-staff enterprise, security cannot rely on trust or simple client-side visibility.

The **MBOS IAM & RBAC Subsystem** enforces four foundational security tenets:
1. **Principle of Least Privilege (PoLP):** Staff members can only see, access, and mutate records explicitly authorized for their operational role and department.
2. **Dual-Credential Accountability:**
   - **Password (Web/Desktop Portal):** High-entropy credential for initial session authentication.
   - **4-Digit Personal PIN (Argon2id):** Fast, non-repudiable biometric-equivalent signature required for high-risk physical events ("Digital Handshake" asset checkouts, blind shift count acceptances, high-value invoice approvals).
3. **Zero-Trust Backend Enforcement:** UI navigation filtering is for convenience; every API endpoint independently enforces claims, scopes, and database row-level security.
4. **Hardware & Terminal Scoping:** Mobile POS scanners and front-bar terminals are cryptographically bound to specific zones (e.g., a waiter cannot sign off warehouse inventory from a floor tablet).

---

## 2. Multi-Staff Entity Relationship Model (PostgreSQL)

To support hundreds of employees across multiple departments and future branches without architectural rework, the database schema separates **Identities**, **Roles**, **Granular Permissions**, and **Hardware Terminals**:

```
+--------------------+        +-------------------------+        +-----------------------+
|   employee_users   |------->| user_role_assignments   |<-------|      app_roles        |
+--------------------+        +-------------------------+        +-----------------------+
| Id (UUID)          |        | UserId (FK)             |        | Id (UUID)             |
| EmployeeCode (EMP) |        | RoleId (FK)             |        | Name (e.g. Bartender) |
| FullName           |        | AssignedAt              |        | Description           |
| Email              |        +-------------------------+        | IsSystemRole (bool)   |
| Department         |                                           +-----------------------+
| PasswordHash/Salt  |                                                       |
| PinHash/Salt       |                                                       v
| FailedPinAttempts  |        +-------------------------+        +-----------------------+
| IsLocked           |------->|  user_module_overrides  |        |    role_permissions   |
| SecurityStamp      |        +-------------------------+        +-----------------------+
+--------------------+        | UserId (FK)             |        | RoleId (FK)           |
          |                   | Module (AppModule)      |        | Module (AppModule)    |
          v                   | IsAllowed (bool)        |        | Action (ResourceAction|
+--------------------+        +-------------------------+        +-----------------------+
| terminal_bindings  |
+--------------------+
| TerminalId (UUID)  |
| AllowedRole / User |
| Mac / DeviceFinger |
+--------------------+
```

### 2.1 Database DDL Schema (PostgreSQL 16+)

```sql
-- 1. Master Staff Account Table with Activation Lifecycle
CREATE TABLE employee_users (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    employee_code VARCHAR(32) NOT NULL UNIQUE, -- e.g. EMP-017 or provisional REG-XXXX
    full_name VARCHAR(128) NOT NULL,
    initials VARCHAR(8) NOT NULL,
    email VARCHAR(256) NOT NULL UNIQUE,
    phone_number VARCHAR(32),
    department VARCHAR(64) NOT NULL,
    primary_role VARCHAR(64) NOT NULL, -- Core role (or 'Unassigned' while pending)
    account_status VARCHAR(32) NOT NULL DEFAULT 'PendingActivation', 
    -- Status options: PendingActivation, Active, Locked, Rejected, Deactivated
    password_hash VARCHAR(256) NOT NULL,
    password_salt VARCHAR(128) NOT NULL,
    pin_hash VARCHAR(256) NOT NULL,
    pin_salt VARCHAR(128) NOT NULL,
    failed_pin_attempts INT NOT NULL DEFAULT 0,
    is_locked BOOLEAN NOT NULL DEFAULT FALSE,
    pin_reset_due BOOLEAN NOT NULL DEFAULT FALSE,
    security_stamp UUID NOT NULL DEFAULT gen_random_uuid(), -- Rotates on role/status change to revoke active JWTs
    activated_by_user_id UUID,
    activated_at TIMESTAMPTZ,
    rejection_reason VARCHAR(512),
    last_login_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 2. Granular Role & Action Permissions Table
CREATE TABLE role_permissions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    role_name VARCHAR(64) NOT NULL,
    module VARCHAR(64) NOT NULL,       -- AssetManagement, BarInventory, InvoiceManagement, etc.
    action VARCHAR(64) NOT NULL,       -- Read, Create, Approve, Checkout, Fulfill, Void, etc.
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT uq_role_module_action UNIQUE (role_name, module, action)
);

-- 3. Hardware Terminal & Scanner Binding Table
CREATE TABLE terminal_bindings (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    terminal_identifier VARCHAR(64) NOT NULL UNIQUE, -- Serial / Hardware UUID
    terminal_name VARCHAR(128) NOT NULL,             -- e.g. "Main Store Barcode Scanner 01"
    assigned_zone VARCHAR(64) NOT NULL,              -- Warehouse, FrontBar, VIPLounge, FinanceOffice
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    last_heartbeat TIMESTAMPTZ
);

-- 4. Audit Trail for Security Events
CREATE TABLE security_audit_events (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    timestamp_utc TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    actor_user_id UUID NOT NULL,
    actor_email VARCHAR(256) NOT NULL,
    action_type VARCHAR(64) NOT NULL,  -- LOGIN_SUCCESS, PIN_FAILED, ACCOUNT_LOCKED, PERMISSION_ELEVATED
    ip_address VARCHAR(45),
    terminal_identifier VARCHAR(64),
    payload JSONB
);
```

---

## 3. Staff Self-Registration & Activation Gate ("Zero Access Until Activated")

To support self-onboarding while preventing unauthorized access to corporate gear, cash registers, or invoices, the platform enforces a **Strict Two-Stage Activation Gate**:

```
[New Staff Member]
        |
        |--- 1. Self-Registers on Portal (Name, Email, Phone, Dept, Password, 4-Digit PIN) ---> [Backend Engine]
        |                                                                                               |
        |                                                                           Creates Account:
        |                                                                           - Status: PendingActivation
        |                                                                           - Role: Unassigned
        |                                                                           - Authorized Modules: [] (EMPTY)
        |                                                                                               |
        |<=================== 2. Logs In: "Awaiting Admin Activation" Holding Screen ===================+
        |                     (Zero Module Access; Zero Barcode Scanning; Zero POS Access)
        |
[HR / System Administrator / Director]
        |
        |--- 3. Opens "Users & Access" -> "Pending Activations" Queue -------------------------> [Review Dashboard]
        |       - Verifies physical employee ID & contract
        |       - Assigns Official Employee Code (e.g., EMP-025)
        |       - Assigns Verified Department & System Role (e.g., FrontBarBartender)
        |
        +--- 4. Taps [Approve & Activate] -----------------------------------------------------> [System Ledger]
                                                                                                        |
                                                                                    State Machine Transition:
                                                                                    - Status: Active
                                                                                    - Authorized Modules: [BarInventory, ...]
                                                                                    - Permission Claims Embedded in JWT
                                                                                                        |
[Activated Staff Member] <================== 5. Unlocks Authorized Operational Workspace ===============+
```

### 3.1 The "Remain With Nothing" Zero-Trust Rule
Until an administrator explicitly activates the account:
- **Zero Module Visibility:** The `authorized_module` array in the JWT token is strictly empty (`[]`).
- **Zero API Access:** Every operational endpoint (`/api/v1/assets/*`, `/api/v1/bar/*`, `/api/v1/invoices/*`) checks for the required module claim. Attempted calls are rejected with `HTTP 403 Forbidden`:
  ```json
  {
    "statusCode": 403,
    "accountStatus": "PendingActivation",
    "message": "Access Denied. Your account is pending administrative verification. You have no authorized access."
  }
  ```
- **Flutter UI Holding Screen:** The client displays a dedicated **"Account Pending Activation"** view. All sidebars, top navigation bars, and Hub cards are disabled until approval.

### 3.2 Account Status State Machine

```
                        +----------------------+
                        |   Self-Registers     |
                        +----------------------+
                                   |
                                   v
                        +----------------------+
                        |  PendingActivation   |  <--- Access to NOTHING (0 modules)
                        +----------------------+
                                   |
                  +----------------+----------------+
                  |                                 |
     [Admin Approves & Assigns Role]     [Admin Rejects Application]
                  |                                 |
                  v                                 v
        +----------------------+          +----------------------+
        |        Active        |          |       Rejected       |  <--- Access to NOTHING
        +----------------------+          +----------------------+
                  |
        +---------+---------+
        |                   |
 [3 Failed PINs]     [Admin Deactivates]
        |                   |
        v                   v
+---------------+   +------------------+
|    Locked     |   |   Deactivated    |  <--- Access to NOTHING
+---------------+   +------------------+
```

---

## 4. The 11 Enterprise Persona Access & Permission Matrix

Every staff member is mapped to a primary persona. The following matrix governs both **Module Workspace Access** and **Action Capabilities**:

| Persona Role | Assigned Department | Accessible Workspaces | Authorized Granular Actions |
| :--- | :--- | :--- | :--- |
| **ManagingDirector** | Executive Governance | `SystemHub`, `ExecutiveDashboard`, `AssetManagement`, `BarInventory`, `InvoiceManagement`, `UsersAccess`, `Settings` | **Full Authority:** Approve GRNs, void invoices with credit note, review liability appeals, view complete AR financial telemetry, unlock locked staff accounts. |
| **EmployeeRequester** | Production & Media | `SystemHub`, `AssetManagement`, `Settings` | Browse available assets, submit equipment booking requests, view personal liability claims, enter PIN to checkout gear. |
| **DepartmentHead** | Production & Media | `SystemHub`, `AssetManagement`, `Settings` | Department requisition review & approval/rejection, team schedule oversight, incident initial review. |
| **AssetStoreKeeper** | Operations / Warehouse | `SystemHub`, `AssetManagement`, `Settings` | Register barcodes, capture/update Master Photos, scan checkouts (Digital Handshake), scan returns, **Flag Damage / Swapping**. |
| **MainStoreManager** | Logistics / Central Store | `SystemHub`, `BarInventory`, `Settings` | Log supplier deliveries (provisional GRN), dispatch stock to sub-stores, inspect warehouse bulk inventory. |
| **BarOperationsManager**| Hospitality | `SystemHub`, `BarInventory`, `Settings` | Configure drink recipes, investigate shift variance logs, review beverage consumption reports, manage bar inventory. |
| **WaiterFloorStaff** | Service Floor | `SystemHub`, `BarInventory` *(POS mode only)*, `Settings` | Select tables, take guest drink orders, dispatch tickets to Bar Display System (BDS), print guest bills. |
| **FrontBarBartender** | Dispense Bar | `SystemHub`, `BarInventory` *(BDS mode only)*, `Settings` | View live BDS order stream, tap "Fulfilled" (triggers recipe $ml$ depletion), complete blind shift stock counts. |
| **AccountantBilling** | Finance | `SystemHub`, `InvoiceManagement`, `Settings` | 5-Step invoice creation wizard, calculate TRA 18% VAT, register bank payment slips, generate aging reports. |
| **InventoryAuditor** | Independent Audit | `SystemHub`, `BarInventory`, `Settings` | Unannounced physical audits, trigger blind audit reveals, inspect variance logs and historical stock movements. |
| **SystemAdministrator**| IT & Security | `SystemHub`, `UsersAccess`, `Settings` | User provisioning, PIN resets, terminal hardware binding, unlock accounts with 3 failed attempts, audit ledger review. |

---

---

## 5. Dual-Credential Security & PIN Lockout Workflow

```
[Employee at Scanner / POS]
           |
           |--- 1. Initiates Sensitive Action (e.g., Asset Checkout / Shift Handover) ---> [Scanner UI]
           |                                                                                    |
           |<-- 2. System Prompts for Personal 4-Digit PIN ------------------------------------+
           |
           |--- 3. Employee Inputs PIN --------------------------------------------------------> [Backend API]
                                                                                                    |
                                                                                +-------------------+-------------------+
                                                                                |                                       |
                                                                        [PIN Is Valid]                     [PIN Is Invalid]
                                                                                |                                       |
                                                                        Reset Failed Attempts           Increment FailedAttempts++
                                                                        Commit Custody / Handover                       |
                                                                        Audit Event: PIN_VERIFIED       +---------------+---------------+
                                                                                                        |                               |
                                                                                               [Attempts < 3]                   [Attempts >= 3]
                                                                                                        |                               |
                                                                                               Return Warning Msg              Set IsLocked = TRUE
                                                                                               (e.g., "1 attempt left")        Revoke Active JWT
                                                                                                                               Alert Admin & Director
```

### Lockout Recovery SOP:
1. When an employee reaches 3 consecutive failed PIN attempts, `employee_users.is_locked` flips to `true`.
2. The user is barred from checkouts, order fulfillments, and shift sign-offs.
3. To recover, the employee must physically report to the **System Administrator** or **Department Head**.
4. The Admin verifies the employee's company physical ID badge and calls `POST /api/v1/users/{id}/unlock`.
5. The system resets `FailedPinAttempts = 0`, sets `PinResetDue = true`, forcing the employee to register a new 4-digit PIN upon next sign-in.

---

## 6. C# .NET 8 Policy-Based Authorization Architecture

### 6.1 JWT Token Claims Payload
When an employee signs in via `POST /api/v1/auth/login`, the backend issues a signed HMAC-SHA256 JWT containing granular identity claims:

```json
{
  "sub": "3fa85f64-5717-4562-b3fc-2c963f66afa6",
  "email": "joel@magicalnetwork.co.tz",
  "employee_code": "EMP-017",
  "full_name": "Joel Mrema",
  "department": "Production & Media",
  "role": "EmployeeRequester",
  "account_status": "Active",
  "security_stamp": "8e3c15d4-42b1-4f11-9a72-005bb7712345",
  "authorized_module": [
    "SystemHub",
    "AssetManagement",
    "Settings"
  ],
  "permission": [
    "Assets:Request",
    "Assets:AcceptCheckoutHandshake",
    "Assets:ViewCatalog"
  ],
  "exp": 1794931200
}
```

*Note: For `account_status == "PendingActivation"`, `authorized_module` is strictly empty `[]`, blocking access to all operational routes.*

### 6.2 ASP.NET Core Authorization Policies

We define declarative policies in `Program.cs` so endpoints can be secured with attributes:

```csharp
// Program.cs
builder.Services.AddAuthorization(options =>
{
    // Must be an active account
    options.AddPolicy("ActiveAccountOnly", policy =>
        policy.RequireClaim("account_status", "Active"));

    // Module-Level Policies (Requires Active Account + Module Claim)
    options.AddPolicy("AccessAssetManagement", policy =>
        policy.RequireClaim("account_status", "Active")
              .RequireClaim("authorized_module", AppModule.AssetManagement.ToString()));

    options.AddPolicy("AccessBarInventory", policy =>
        policy.RequireClaim("account_status", "Active")
              .RequireClaim("authorized_module", AppModule.BarInventory.ToString()));

    options.AddPolicy("AccessInvoiceManagement", policy =>
        policy.RequireClaim("account_status", "Active")
              .RequireClaim("authorized_module", AppModule.InvoiceManagement.ToString()));

    options.AddPolicy("AccessUsersAccess", policy =>
        policy.RequireClaim("account_status", "Active")
              .RequireClaim("authorized_module", AppModule.UsersAccess.ToString()));

    // High-Privilege Action Policies
    options.AddPolicy("CanApproveGrn", policy =>
        policy.RequireRole(UserRole.ManagingDirector.ToString()));

    options.AddPolicy("CanManageUsers", policy =>
        policy.RequireRole(UserRole.SystemAdministrator.ToString(), UserRole.ManagingDirector.ToString()));

    options.AddPolicy("CanApproveAssetRequisition", policy =>
        policy.RequireRole(UserRole.DepartmentHead.ToString(), UserRole.ManagingDirector.ToString()));
});
```

---

## 7. Frontend Dynamic UI & Terminal Enforcement (Flutter)

In the Flutter client:
1. **Dynamic Workspace Rendering:** The Main Shell sidebar ([`AppSidebar`](file:///C:/Users/hp/Documents/jolinx/Magique%20Group/lib/shared/widgets/app_sidebar.dart)) reads the user's `authorizedModules` claims. Only authorized module tabs are visible in the navigation tree.
2. **Holding Screen for Unactivated Users:** If `account_status == "PendingActivation"`, the sidebar is completely removed. The user sees an informational **"Account Pending Activation"** card with instructions to contact HR/IT.
3. **Terminal Enforcement:** The Waiter POS and Bar Display screens automatically detect the running device profile. A phone or tablet locked to "Floor Mode" disables all warehouse and invoicing interfaces.
4. **In-App PIN Modal (`PinVerificationDialog`):**
   - High-contrast, numeric touchpad.
   - Enforces 4 numeric digits.
   - Masked input with clear attempt feedback.
   - Triggers terminal lock screen if 3 failed attempts are reached.

---

## 8. Staff Management Operational Playbooks (SOP)

| Scenario | Operational Procedure | Actors Involved |
| :--- | :--- | :--- |
| **1. Staff Self-Registration** | Staff navigates to registration page, inputs credentials, password, and sets initial 4-digit PIN. System records status as `PendingActivation` with 0 modules. Staff is placed in pending holding state. | New Employee |
| **2. Admin Verification & Activation** | Admin navigates to **Users & Access** $\rightarrow$ **Pending Activations**. Admin verifies employment, assigns official `EMP-XXX`, sets role (e.g. `FrontBarBartender`), and taps **Activate**. System unlocks authorized modules. | System Administrator / Managing Director |
| **3. Staff Role Promotion / Transfer** | (e.g. Waiter promoted to Front Bar Bartender). Admin edits employee profile, updates role to `FrontBarBartender`. Backend rotates `security_stamp`, invalidating older JWTs and granting instant access to BDS fulfillment. | System Administrator, Department Head |
| **4. Registration Rejection** | Unknown or fraudulent applicant registers. Admin clicks **Reject Registration** with notes. Account status flips to `Rejected`. User retains zero access. | System Administrator |
| **5. Employee Forgets PIN** | Employee presents physical company ID badge to Admin or Department Head. Admin triggers **PIN Reset**. Employee is prompted on scanner to choose a new 4-digit PIN. | Employee, Administrator |
| **6. Emergency Termination / Lockout** | (e.g. Theft suspicion or sudden exit). Admin taps **Lock Account** or **Deactivate**. Backend immediately sets `is_locked = true` and rotates `security_stamp`. Active sessions on all mobile scanners and desktops terminate within $<5$ seconds. | Managing Director, System Administrator |

---

## 9. Implementation Steps & API Endpoint Surface

The updated REST endpoints for the Self-Registration and Activation lifecycle:

| Method | Endpoint | Authorization | Description |
| :--- | :--- | :--- | :--- |
| `POST` | `/api/v1/auth/register` | Anonymous | Prospective staff self-registers (`Status = PendingActivation`, 0 modules). |
| `POST` | `/api/v1/auth/login` | Anonymous | Returns JWT; if pending, returns status `PendingActivation` and empty modules. |
| `GET` | `/api/v1/users/pending` | Admin, Director | Lists all unactivated applicants awaiting review. |
| `POST` | `/api/v1/users/{id}/activate` | Admin, Director | Activates staff member; assigns `EMP-XXX`, `UserRole`, and `Department`. |
| `POST` | `/api/v1/users/{id}/reject` | Admin, Director | Rejects applicant with reason; keeps account disabled. |
| `POST` | `/api/v1/users/{id}/deactivate` | Admin, Director | Deactivates existing employee; immediately revokes all active sessions. |
| `POST` | `/api/v1/users/{id}/unlock` | Admin, Director | Clears 3-failed-attempts lockout. |

