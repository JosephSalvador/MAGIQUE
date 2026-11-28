# Security, IAM, RBAC & Audit Specification
## Magique Business Operating System (MBOS)

| Document Control Field | Value |
| :--- | :--- |
| **Document ID** | `DOC-MBOS-005` |
| **Document Title** | Security, IAM, RBAC & Audit Specification |
| **Version** | `2.0.0` |
| **Status** | `Approved — Official Baseline` |
| **Classification** | `Confidential / Internal Security & Engineering` |
| **SDLC Phase** | `Phase 2: Security Architecture & Authorization Design` |
| **Effective Date** | `2026-11-24` |
| **Prepared By** | `Security & IAM Engineering Team` |
| **Parent Document** | [`DOC-MBOS-000` — Master System Documentation](../PROJECT_DOCUMENTATION.md) |

---

## 1. Zero-Trust Security Philosophy

MBOS operates under a **Zero-Trust Security Architecture** designed to prevent internal collusion, unauthorized privilege escalation, credential theft, and ledger tampering:

1. **Zero Permissions by Default:** Newly registered staff accounts start in `AccountStatus.PendingActivation` and receive **0 authorized modules** and **0 API permissions** (`RolePermissionMatrix` strictly returns empty arrays whenever `status != AccountStatus.Active`).
2. **Defense-in-Depth Authorization:** UI navigation filtering (`intelligent_sidebar`) is complemented by server-side `[HasPermission("resource:action")]` PBAC policies (`PermissionPolicyProvider` + `PermissionAuthorizationHandler`) and tenant scope checks.
3. **Dual-Credential Accountability:** Login credentials (high-entropy password) are cryptographically separated from action signatures (4-digit Step-Up PIN).
4. **Instant Session Revocation:** Every authenticated HTTP request validates the JWT's `security_stamp` claim against live database state via `SecurityStampValidationMiddleware`.

---

## 2. Authentication, Token Lifecycle & Brute-Force Protection

### 2.1 Dual-Credential Cryptography
| Credential Type | Hashing Algorithm | Purpose | Lockout Policy |
| :--- | :--- | :--- | :--- |
| **Account Password** | **PBKDF2** (`Pbkdf2PasswordHasher`) | Initial session login (`POST /api/v1/auth/login`) | Configurable `MaxLoginAttempts` locks account until Admin unlock. |
| **4-Digit Security PIN** | **Argon2id** (`Argon2PinHasher`) | Step-Up authorization & Digital Handshake (`verify-pin`, privileged mutations) | Configurable `MaxPinAttempts` (default 3 failures) triggers lockout. |

### 2.2 JWT & Single-Use Refresh Token Rotation (RTR)
```mermaid
sequenceDiagram
    participant Client as Flutter Client
    participant API as Magique API (/auth)
    participant DB as PostgreSQL (RefreshTokens)

    Client->>API: POST /api/v1/auth/login (Email + Password)
    API->>DB: Validate PBKDF2 hash & AccountStatus == Active
    API->>DB: Store RefreshToken (FamilyId, Expiry 7d)
    API-->>Client: Short-lived JWT (15 min) + RefreshToken

    Note over Client,API: Access token expires after 15 minutes (ClockSkew = 0)
    Client->>API: POST /api/v1/auth/refresh (RefreshToken)
    API->>DB: Check token status (Active vs Already Revoked)
    alt Valid Unused Token
        API->>DB: Mark old token Used/Revoked & issue new token in same Family
        API-->>Client: New JWT + New RefreshToken
    else Previously Used Token (Reuse Breach Detected!)
        API->>DB: Revoke ENTIRE Token Family + Rotate User SecurityStamp
        API-->>Client: 401 Unauthorized (Session Compromised)
    end
```

### 2.3 Network, Rate-Limiting & Transport Hardening
- **Sliding-Window IP Rate Limiter (`AuthRateLimit`):** Applied to `/api/v1/auth/*` — permits max **10 requests per 1-minute sliding window** (6 segments) per validated client IP (resolved after `UseForwardedHeaders`). Excess traffic receives HTTP `429 Too Many Requests` with `Retry-After: 60`.
- **Strict CORS Policy (`AllowFlutterClients`):** Explicitly restricts cross-origin access to `https://magique.joberthix.xyz` and configured `Cors:AllowedOrigins` (wildcards such as `*.pages.dev` are forbidden; `localhost` allowed only in `Development`).
- **HTTP Security Headers:** `X-Content-Type-Options: nosniff`, `X-Frame-Options: DENY`, `Referrer-Policy: strict-origin-when-cross-origin`, HSTS in Production, and `Content-Security-Policy: default-src 'none'; sandbox` on static uploaded files.
- **File Upload Hardening (`AssetsController.UploadPhoto`):** Enforces 10 MB cap, folder allowlist (`master-photos`, `damage-photos`, `repair-invoices`, `receipts`), extension allowlist (`.jpg`, `.jpeg`, `.png`, `.webp`, `.pdf`), and **binary magic-byte signature verification** before saving to R2 or local storage.

---

## 3. Step-Up PIN Verification ("Auto-Sign" Architecture)

Privileged administrative, custodial, and financial operations require real-time re-authentication via the **Step-Up Digital Signature** pattern:
- **Client Component:** `MagiqueStepUpPinDialog` (`lib/shared/widgets/step_up_pin_dialog.dart`) displays an explicit summary receipt of the action (target entity, amount/role, actor label) and automatically submits the signature when the 4th PIN digit is typed.
- **Server Service:** `IStepUpPinVerifier` (`StepUpPinVerifier.cs`) validates the caller's (or borrower's) Argon2id PIN hash atomically inside the MediatR command handler before mutating state.
- **Operations Protected by Step-Up PIN:**
  - User Lifecycle: `ActivateStaff`, `RejectStaff`, `DeactivateStaff`, `UnlockUser`
  - Asset Governance: `CheckoutHandshake` (borrower PIN), `ApproveAssetRequest`, `RejectAssetRequest`, `SettleRepairInvoice`
  - Bar Operations: `ReceiveBarStock`, `TransferToFrontBar`, `SubmitBlindShiftAudit`
  - Corporate Invoicing: `RegisterPayment`, `ConvertProFormaToTaxInvoice`
  - Enterprise Configuration: `UpdatePolicySettings`, `UpdateFinanceSettings`, `DeleteHardwareDevice`

---

## 4. Official RBAC & Fine-Grained PBAC Matrix

### 4.1 Granular Permission Catalog (`33 Permissions` in `Permissions.cs`)
| Domain | Permission Strings |
| :--- | :--- |
| **IAM (`7`)** | `users:read`, `users:register`, `users:activate`, `users:reject`, `users:deactivate`, `users:unlock`, `users:manage-roles` |
| **Organization (`2`)** | `business-units:read`, `business-units:manage` |
| **Assets (`8`)** | `assets:read`, `assets:read-all`, `assets:create`, `assets:request`, `assets:approve`, `assets:checkout`, `assets:checkin`, `assets:transfer` |
| **Bar (`5`)** | `bar:read`, `bar:order-create`, `bar:dispense`, `bar:grn-manage`, `bar:audit` |
| **Invoicing (`3`)** | `invoices:read`, `invoices:create`, `invoices:approve` |
| **Audit (`1`)** | `audit:read` |
| **Settings & Hardware (`7`)** | `settings:read`, `settings:org-manage`, `settings:security-manage`, `settings:finance-manage`, `settings:notifications-manage`, `hardware:bind-local`, `hardware:registry-manage` |

### 4.2 Role-to-Module & Role-to-Permission Entitlements (`RolePermissionMatrix.cs`)

| Role | Authorized UI Modules | Key Backend Permission Scope |
| :--- | :--- | :--- |
| **`ManagingDirector`** | SystemHub, ExecutiveDashboard, AssetManagement, BarInventory, InvoiceManagement, UsersAccess, Settings | Full global permissions across IAM, Business Units, Assets (incl. `read-all`, `transfer`), Bar, Invoices, Audit, Settings, and Hardware. |
| **`SystemAdministrator`** | SystemHub, UsersAccess, Settings | Full IAM lifecycle, Business Units, `assets:read`/`read-all`/`create`, `audit:read`, Org/Security/Notification settings, Hardware registry. |
| **`InventoryAuditor`** | SystemHub, BarInventory, Settings | Read-only cross-company inspection (`assets:read-all`, `bar:read`, `bar:audit`, `audit:read`, `users:read`, `settings:read`). |
| **`DepartmentHead`** | SystemHub, AssetManagement, Settings | `assets:read`, `assets:request`, `assets:approve`, `users:read`, `business-units:read`, `settings:read`. |
| **`AssetStoreKeeper`** | SystemHub, AssetManagement, Settings | `assets:read`, `create`, `request`, `approve`, `checkout`, `checkin`, `hardware:bind-local`, `hardware:registry-manage`. |
| **`EmployeeRequester`** | SystemHub, AssetManagement, Settings | `assets:read`, `assets:request`, `users:read`, `business-units:read`, `settings:read`. |
| **`BarOperationsManager`** | SystemHub, BarInventory, Settings | Full Bar permissions (`read`, `order-create`, `dispense`, `grn-manage`, `audit`) + Hardware registry/binding. |
| **`MainStoreManager`** | SystemHub, BarInventory, Settings | `bar:read`, `bar:grn-manage`, `hardware:bind-local`. |
| **`FrontBarBartender`** | SystemHub, BarInventory, Settings | `bar:read`, `bar:dispense`, `hardware:bind-local`. |
| **`WaiterFloorStaff`** | SystemHub, BarInventory, Settings | `bar:read`, `bar:order-create`. |
| **`AccountantBilling`** | SystemHub, InvoiceManagement, Settings | `invoices:read`, `create`, `approve`, `settings:finance-manage`, `hardware:bind-local`. |

---

## 5. Staff Onboarding & Zero-Trust Holding Gate Lifecycle

```mermaid
stateDiagram-v2
    [*] --> PendingActivation: POST /auth/register\n(0 modules, 0 permissions)
    PendingActivation --> Active: Admin Activate + Step-Up PIN\n(Assigns EMP/CON/EXT code, Role, BU, Dept)
    PendingActivation --> Rejected: Admin Reject + Step-Up PIN\n(0 access retained)
    Active --> Locked: Failed Password/PIN >= Threshold
    Locked --> Active: Admin Unlock + Step-Up PIN
    Active --> Deactivated: Admin Deactivate + Step-Up PIN\n(SecurityStamp rotated; instant revocation)
```

---

## 6. Tamper-Evident Cryptographic Audit Vault

Every sensitive authentication, IAM, custody, stock, invoice, and settings event appends a record to `SecurityAuditLogs`:
- **Hash Chaining:** Each entry stores `PreviousHash` and `EntryHash = SHA-256(PreviousHash || RecordCanonicalPayload)`.
- **Independent Verification:** Auditors and Directors invoke `GET /api/v1/audit/verify-integrity` to recompute every hash sequentially from genesis and prove mathematically that zero rows were modified, backdated, or deleted.

---

## 7. Related Official Documents

- [`DOC-MBOS-002` — System Architecture Design](./02_SYSTEM_ARCHITECTURE_DESIGN.md)
- [`DOC-MBOS-004` — API Interface Specification](./04_API_INTERFACE_SPECIFICATION.md)
- [`DOC-MBOS-009` — QA & Testing Strategy](./09_QUALITY_ASSURANCE_AND_TESTING_STRATEGY.md)
- Historical IAM Design Blueprints: [`IAM_RBAC_ENTERPRISE_PLAN.md`](../IAM_RBAC_ENTERPRISE_PLAN.md), [`ENTERPRISE_RBAC_IAM_DEEP_PLAN.md`](../ENTERPRISE_RBAC_IAM_DEEP_PLAN.md).

---

## 8. Revision History

| Version | Date | Author | Summary of Changes |
| :--- | :--- | :--- | :--- |
| `1.0.0` | `2026-10-01` | IAM Architecture Team | Initial planned RBAC & IAM specifications. |
| `2.0.0` | `2026-11-24` | Security & IAM Team | Formalized as-built security specification including PBAC matrix, RTR breach detection, Step-Up PIN Auto-Sign, SecurityStamp revocation, magic-byte validation, and SHA-256 audit chain. |
