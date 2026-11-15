# Magique Business OS: Enterprise RBAC & IAM Hardening Architecture Plan

## Executive Overview
To elevate the **Role-Based Access Control (RBAC)**, **Identity & Access Management (IAM)**, and **User Lifecycle Management** of Magique Group to top-tier financial/defense-grade standards, the system must evolve beyond coarse role checks (`[Authorize(Roles="...")]`) into a **Multi-Tenant Fine-Grained Policy and Scope Engine (ABAC + PBAC)** with immutable audit logging, non-repudiation, dual-credential validation, and zero-trust session revocation.

---

## 1. Architectural Foundations: From Roles to Fine-Grained Permissions (PBAC)

### 1.1 Permission String Design (`resource:action`)
Coarse roles cause permission creep. We introduce discrete, granular permission codes:

| Module | Permission Code | Description | Minimum Role |
| :--- | :--- | :--- | :--- |
| **IAM** | `users:read` | View employee directory and status | All Staff |
| **IAM** | `users:register` | Submit provisional self-registration | Anonymous |
| **IAM** | `users:activate` | Assign employee code, role, company, activate account | Admin, Owner |
| **IAM** | `users:deactivate` | Revoke user access permanently | Admin, Owner |
| **IAM** | `users:unlock` | Unlock account locked by failed PIN/password | Admin, Owner |
| **IAM** | `users:manage-roles` | Modify role and permission assignments | Admin, Owner |
| **Assets** | `assets:read` | View equipment catalogue (scoped to company) | All Staff |
| **Assets** | `assets:read-all` | View cross-company equipment (holding overview) | Owner, Auditor |
| **Assets** | `assets:create` | Register new equipment with barcode & master photo | Store Keeper, Admin |
| **Assets** | `assets:request` | Submit asset borrowing request | Requester, Staff |
| **Assets** | `assets:approve` | Approve/reject department equipment requisitions | Dept Head, Owner |
| **Assets** | `assets:checkout` | Execute dual-PIN physical handover handshake | Store Keeper |
| **Assets** | `assets:checkin` | Inspect returned gear, clear custody, log damages | Store Keeper |
| **Assets** | `assets:transfer` | Inter-company permanent asset transfer | Owner, Logistics Mgr |
| **Audit** | `audit:read` | View tamper-evident security and checkout logs | Owner, Auditor, Admin |

### 1.2 Multi-Tenant Hierarchy & Tenant Isolation
```
                     ┌────────────────────────────────────────┐
                     │          Magique Group Holding         │
                     │  (UserScope.Global / Owner Consolidated│
                     └───────────────────┬────────────────────┘
                                         │
        ┌────────────────────────────────┼────────────────────────────────┐
        ▼                                ▼                                ▼
┌──────────────────┐            ┌──────────────────┐            ┌──────────────────┐
│   MQ-MEDIA       │            │   MQ-LOUNGE      │            │   MQ-EVENTS      │
│ Media Studios    │            │ Luxury Lounge    │            │ Events & Sound   │
│ Masaki HQ        │            │ Oysterbay        │            │ Mikocheni        │
└──────────────────┘            └──────────────────┘            └──────────────────┘
```

- **Scope Rules**:
  1. `UserScope.Global`: Global queries retrieve aggregated data across all subsidiaries.
  2. `UserScope.BusinessUnit`: Data query filters are strictly injected into Entity Framework Core queries using Global Query Filters (`EF.Property<Guid>("BusinessUnitId") == currentTenantId`).
  3. **Cross-Company Guard**: No operation (checkout, requisition, transfer) can occur across two different `BusinessUnitId`s unless executed by a user with `UserScope.Global` or via an explicit `AssetTransferWorkflow`.

---

## 2. Zero-Trust Staff Lifecycle & Holding Gate

```
[Staff Registration] 
        │
        ▼ (AccountStatus.PendingActivation, Code: REG-2026-XXX)
┌───────────────────────────────────────────────┐
│              THE HOLDING QUEUE                │
│ - JWT generated with authorized_module: []    │
│ - 0 Permissions in Claims                     │
│ - All operational endpoints return 403        │
│ - UI displays "Awaiting Activation Screen"    │
└───────────────────────┬───────────────────────┘
                        │
            [Admin / Owner Review]
         Identifies candidate, validates ID
                        │
        ┌───────────────┴───────────────┐
        ▼                               ▼
  [REJECT / BLOCK]              [ACTIVATE STAFF]
  - Reason documented           - Official Code (EMP-XXX)
  - Status = Rejected           - Assigned Role & Permissions
  - Never allowed in            - Assigned Subsidiary (MQ-MEDIA, etc.)
                                - Scope (Global vs BusinessUnit)
                                - Status = Active
                                        │
                                        ▼
                               [Full Access Unlocked]
```

### Invalidation & Real-Time Revocation (SecurityStamp)
- Every user entity maintains a `SecurityStamp` (`Guid`).
- The `SecurityStamp` is baked into the JWT claims (`security_stamp`).
- Whenever a user is **deactivated**, **locked**, **role-changed**, or **password/PIN reset**, their `SecurityStamp` regenerates:
  ```csharp
  user.SecurityStamp = Guid.NewGuid();
  ```
- An ASP.NET Core Middleware or Action Filter validates the `security_stamp` claim against the database/cache on critical operations. If mismatched, the token is instantly rejected (0-second revocation without waiting for token expiration).

---

## 3. Dual-Credential Security: Password + Argon2id Handshake PIN

### 3.1 Separation of Credential Concerns
1. **Web/Desktop Login Password**:
   - Complex alphanumeric (e.g., minimum 8 chars, mixed case, numbers, special characters).
   - Hashed using PBKDF2 HMAC-SHA256 (100,000 iterations) with cryptographic 16-byte random salt.
2. **On-Site Operational PIN (Digital Handshake)**:
   - Secret 4-digit PIN known exclusively to the employee.
   - Hashed using **Argon2id** (64 MB memory cost, 3 iterations, 1 parallelism thread).
   - Used exclusively for non-repudiation in physical transactions:
     - Asset checkout/handshake.
     - Bar order ticket dispensing approval.
     - Cash drop / GRN stock receipt.

### 3.2 Lockout & Brute-Force Defense
- **Max Attempts**: 3 consecutive failed PIN attempts.
- **Lockout Action**: Account automatically transitions to `AccountStatus.Locked` and `IsLocked = true`.
- **Notification**: Security alert logged in the administrative audit log.
- **Remediation**: Only an Administrator or Managing Director can unlock via `/api/v1/users/{id}/unlock`.

---

## 4. Tamper-Evident Security & Audit Trail Engine

### 4.1 Database Audit Entity: `SecurityAuditLog`
Every security-sensitive event must be immutably recorded:

```csharp
public class SecurityAuditLog
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public DateTime Timestamp { get; set; } = DateTime.UtcNow;
    public Guid? ActorUserId { get; set; }
    public string ActorEmployeeCode { get; set; } = string.Empty;
    public string ActorName { get; set; } = string.Empty;
    public string Action { get; set; } = string.Empty; // LOGIN, PIN_VERIFY, PIN_LOCKED, ACTIVATE_STAFF, CHECKOUT, etc.
    public string Resource { get; set; } = string.Empty; // USER, ASSET, BUSINESS_UNIT, BAR_STOCK
    public string? ResourceId { get; set; }
    public Guid? BusinessUnitId { get; set; }
    public string BusinessUnitName { get; set; } = string.Empty;
    public string IpAddress { get; set; } = string.Empty;
    public string UserAgent { get; set; } = string.Empty;
    public bool IsSuccess { get; set; }
    public string? FailureReason { get; set; }
    public string? MetadataJson { get; set; } // Detailed payload/changes
}
```

### 4.2 Audit Event Types
- `AUTH_LOGIN_SUCCESS` / `AUTH_LOGIN_FAILURE`
- `STAFF_REGISTERED` (Provisional account created)
- `STAFF_ACTIVATED` (Promoted to official code & business unit)
- `STAFF_REJECTED` / `STAFF_DEACTIVATED`
- `PIN_VERIFIED_CHECKOUT` (Digital handshake signed)
- `PIN_FAILURE` (Increment failed attempts counter)
- `ACCOUNT_LOCKED` (Triggered upon 3rd failure)
- `ACCOUNT_UNLOCKED` (Admin unlock)
- `CROSS_BUSINESS_ACCESS_BLOCKED` (Security violation intercepted)

---

## 5. UI/UX Architectural Blueprint (Flutter Web & Desktop)

### 5.1 Staff Holding Screen (`PendingActivationScreen`)
- If a user logs in with `AccountStatus.PendingActivation`, the app router bypasses all navigation and renders a dedicated **Pending Verification Screen**:
  - Displays: Full Name, Provisional Registration Code (`REG-2026-001`), Desired Department, and Desired Company.
  - Explanatory message: *"Your account is currently in the security holding queue awaiting verification by an Executive Director or System Administrator."*
  - Includes a real-time "Check Status" button and automatic logout.

### 5.2 Advanced Users & Access Management Screen
- **Tabs**:
  1. **Active Directory**: Staff filtered by Company, Department, and Role.
  2. **Holding Queue (Pending Activations)**: Red/amber badge with direct actions: **Activate** (dialog with official code and company selection) or **Reject**.
  3. **Locked Accounts (Security Incident Queue)**: Shows employees with 3x failed PIN attempts, failure timestamp, and one-click **Unlock Account** button.
  4. **Security Audit Log**: Real-time chronological audit trail of all logins, PIN verifications, lockouts, and permissions changes.

---

## 6. Phased Implementation Roadmap

### Phase 1: Core Domain & Data Layer Hardening
- [x] Add `SecurityAuditLog` entity and configuration in `Magique.Domain` & `Magique.Infrastructure`.
- [x] Add `Permission` enum / constants in `Magique.Domain/Constants/Permissions.cs`.
- [x] Update `RolePermissionMatrix` to return granular permissions (`IReadOnlyList<string>`) alongside module access.
- [x] Implement EF Core Global Query Filter for automatic multi-tenant business unit isolation.
- [x] Generate EF Core migration: `AddSecurityAuditAndFineGrainedPermissions`.

---

## 7. Advanced Enterprise Security Defenses

### 7.1 Cryptographic Tamper-Proof Audit Hash Ledger (Implemented)
- Every audit log row is cryptographically chained to its predecessor using SHA-256:
  $$\text{CurrentHash} = \text{SHA256}(\text{Seq} + "|" + \text{PreviousHash} + "|" + \text{Timestamp} + "|" + \text{Action} + "|" + \text{Category} + "|" + \text{Actor} + "|" + \text{Resource} + "|" + \text{ResourceId} + "|" + \text{IsSuccess} + "|" + \text{Metadata})$$
- Mathematical tamper-verification endpoint (`GET /api/v1/audit/verify-integrity`) recalculates the chain and detects row alterations, deletions, or injected backdoors.
- **Universal Scope**: Applied across all future modules (Assets, Bar Stock depletion, Invoicing/Billing adjustments).

### 7.2 Single-Use Refresh Token Rotation (RTR) & Reuse Detection Breach Protocol (Implemented)
- JWT access tokens shortened to **15 minutes**.
- Cryptographically random 64-byte refresh tokens with 7-day expiration.
- **Automated Breach Protocol**: If an already-revoked refresh token is re-submitted (signature of token theft/replay attack), the backend revokes **all** active refresh tokens for that user and regenerates their `SecurityStamp`, instantly revoking all active sessions across the network.

### 7.3 Step-Up PIN Authentication for Privileged IAM Operations (Implemented)
- Administrative actions (`ActivateStaff`, `RejectStaff`, `DeactivateStaff`, `UnlockUser`) mandate entering the administrator's **Argon2id 4-digit PIN**.
- Protects against unattended terminals and unauthorized desk takeovers.
- 3 consecutive failed admin PIN entries locks the administrator's account.

### 7.4 Sliding-Window HTTP Rate Limiting & DoS Shield (Implemented)
- Native sliding-window rate limiter (5 requests / 60 seconds per IP) on `/api/v1/auth/login`, `/api/v1/auth/register`, and `/api/v1/auth/verify-pin`.
- Blocks brute-force dictionary attacks and automated bot credential stuffing without consuming database query resources.

### 7.5 Maker-Checker (Dual-Control / Four-Eyes Principle) Architecture (Roadmap for Growth)
For future scaling when company staffing expands, high-risk administrative operations will enforce Maker-Checker dual control:
```mermaid
sequenceDiagram
    autonumber
    actor Admin1 as Admin 1 (Maker)
    participant API as MBOS API Gateway
    participant DB as PostgreSQL Ledger
    actor Admin2 as Admin 2 / MD (Checker)

    Admin1->>API: Initiate Role Promotion / Asset Write-Off
    API->>DB: Record Stage: PENDING_CHECKER_APPROVAL
    API-->>Admin1: 202 Accepted (Ticket #CHG-2026-0042)
    API->>Admin2: Real-time Dispatch Alert (Privileged Change Request)
    Admin2->>API: Review Diff & Sign with Argon2id PIN
    API->>DB: Apply Mutation & Seal Hash Chain Record (ACTION_COMMITTED)
    API-->>Admin2: Success (Audit Log Sealed)
```

- **Target Operations**:
  1. Role promotion to `ManagingDirector` or `SystemAdministrator`.
  2. Permanent deactivation of Department Heads.
  3. Asset write-offs exceeding 5,000,000 TZS.
  4. Manual override of locked bar inventory variances.

### Phase 2: Application Handlers & Policy Engine
- [ ] Implement `IActiveUserSession` / `ICurrentUserService` interface to extract user ID, tenant ID, scope, and permissions from `ClaimsPrincipal`.
- [ ] Implement ASP.NET Core Authorization Policy Provider (`RequirePermissionAttribute`).
- [ ] Add `GetSecurityAuditLogsQuery` with filtering by date, user, business unit, and action type.
- [ ] Integrate automated audit logging into:
  - `LoginCommandHandler`
  - `RegisterStaffCommandHandler`
  - `ActivateStaffCommandHandler`
  - `CheckoutHandshakeCommandHandler` (log successful PIN vs failed PIN attempt vs account lockout).

### Phase 3: Frontend Flutter Real-Time IAM & Holding Gates
- [ ] Implement `PendingActivationView` in `lib/features/auth/` for unactivated accounts.
- [ ] Update `UsersAccessScreen` with 4-tab interface:
  - Directory
  - Holding Queue
  - Locked Accounts & PIN resets
  - Live Security Audit Log
- [ ] Unit & integration test coverage for all new security scenarios.
