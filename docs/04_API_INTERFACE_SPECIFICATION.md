# API & Real-Time Interface Specification
## Magique Business Operating System (MBOS)

| Document Control Field | Value |
| :--- | :--- |
| **Document ID** | `DOC-MBOS-004` |
| **Document Title** | API & Real-Time Interface Specification |
| **Version** | `2.0.0` |
| **Status** | `Approved — Official Baseline` |
| **Classification** | `Confidential / Internal Engineering & Management` |
| **SDLC Phase** | `Phase 2: Interface & Contract Design` |
| **Effective Date** | `2026-11-24` |
| **Prepared By** | `Backend Engineering Team` |
| **Parent Document** | [`DOC-MBOS-000` — Master System Documentation](../PROJECT_DOCUMENTATION.md) |

---

## 1. Interface Conventions & Transport Standards

| Attribute | Specification |
| :--- | :--- |
| **Production Base URL** | `https://magique-api.joberthix.xyz` |
| **API Versioning Prefix** | `/api/v1/{resource}` |
| **Serialization Format** | JSON (`application/json`), camelCase properties, string & numeric Enum interoperability (`JsonStringEnumConverter`) |
| **Authentication Scheme** | `Authorization: Bearer <JWT_ACCESS_TOKEN>` (15-minute expiry + rotating refresh tokens) |
| **Real-Time Push Protocol** | Server-Sent Events (`text/event-stream`) at `GET /api/v1/notifications/stream` |
| **Rate Limiting** | `AuthRateLimit` policy on `/api/v1/auth/*` (10 req/min sliding window per client IP; HTTP `429` with `Retry-After: 60`) |
| **OpenAPI / Swagger** | Interactive UI available at `/` in `Development` environment only (disabled in `Production`) |
| **Health Probe** | `GET /health` — Unauthenticated liveness probe returning `{ status, service, timestampUtc }` |

### Standard HTTP Status Codes
- `200 OK` / `201 Created`: Operation succeeded.
- `400 Bad Request`: Validation error, business rule violation, or invalid state transition.
- `401 Unauthorized`: Missing/expired JWT, revoked `SecurityStamp`, or failed Step-Up PIN verification.
- `403 Forbidden`: Authenticated user lacks required PBAC `[HasPermission("...")]` claim or tenant scope.
- `404 Not Found`: Target entity or barcode tag does not exist.
- `429 Too Many Requests`: Sliding-window IP rate limit exceeded.

---

## 2. Authentication & Session Endpoints (`/api/v1/auth`)
*Controller:* `AuthController.cs` — Rate-limited (`AuthRateLimit`).

| Method | Route | Access / Permission | Description |
| :--- | :--- | :--- | :--- |
| `POST` | `/api/v1/auth/login` | `AllowAnonymous` | Authenticates email & password; returns JWT access token, refresh token, authorized modules, and permissions. |
| `POST` | `/api/v1/auth/register` | `AllowAnonymous` | Creates provisional staff account (`PendingActivation`, 0 permissions) awaiting admin activation. |
| `POST` | `/api/v1/auth/verify-pin` | `Authorize` | Verifies 4-digit Argon2id PIN (self, or another user during Digital Handshake by authorized keeper/admin). Locks after consecutive failures. |
| `POST` | `/api/v1/auth/change-pin` | `Authorize` | Updates authenticated caller's own PIN (identity strictly bound to JWT `sub` claim to prevent IDOR). |
| `POST` | `/api/v1/auth/refresh` | `AllowAnonymous` | Single-use Refresh Token Rotation (RTR); issues fresh JWT + new refresh token and detects token reuse breaches. |
| `POST` | `/api/v1/auth/revoke` | `Authorize` | Explicitly revokes a refresh token on logout. |

---

## 3. User Lifecycle & Access Control Endpoints (`/api/v1/users`)
*Controller:* `UsersController.cs` — All endpoints require JWT authentication.

| Method | Route | Required Permission | Step-Up PIN | Description |
| :--- | :--- | :--- | :---: | :--- |
| `GET` | `/api/v1/users` | `users:read` | No | Lists registered employee personas (optional `?status=PendingActivation`). |
| `GET` | `/api/v1/users/pending` | `users:activate` | No | Lists accounts in the administrative activation holding queue. |
| `POST` | `/api/v1/users/{id}/activate` | `users:activate` | **Yes** | Activates pending staff; assigns official code, role, department, business unit, scope, and unlocks modules. |
| `POST` | `/api/v1/users/{id}/reject` | `users:reject` | **Yes** | Rejects self-registration application with formal reason; retains zero access. |
| `POST` | `/api/v1/users/{id}/deactivate` | `users:deactivate` | **Yes** | Terminates/deactivates user and immediately revokes all sessions via `SecurityStamp` rotation. |
| `POST` | `/api/v1/users/{id}/unlock` | `users:unlock` | **Yes** | Unlocks a user account locked due to brute-force password or PIN failures. |

---

## 4. Organization & Multi-Business Unit Endpoints (`/api/v1/business-units`)
*Controller:* `BusinessUnitsController.cs`

| Method | Route | Required Permission | Description |
| :--- | :--- | :--- | :--- |
| `GET` | `/api/v1/business-units` | `business-units:read` | Lists all subsidiaries under Magique Group Holding with asset counts and capitalized value. |
| `POST` | `/api/v1/business-units` | `business-units:manage` | Registers a new subsidiary business unit or regional branch. |
| `PUT` | `/api/v1/business-units/{id}` | `business-units:manage` | Updates subsidiary profile (name, address, TIN, VRN, currency, active status). |
| `GET` | `/api/v1/business-units/{id}/onboarding-options` | `users:activate` | Returns cascading onboarding data: company departments, assignable roles, and next official code previews (`EMP`/`CON`/`EXT`). |
| `GET` | `/api/v1/business-units/{id}/departments` | `business-units:read` | Lists active departments within a subsidiary. |
| `POST` | `/api/v1/business-units/{id}/departments` | `business-units:manage` | Creates a new department within a subsidiary. |
| `GET` | `/api/v1/business-units/{id}/locations` | `business-units:read` | Lists physical locations (warehouses, offices, lounges, bars) for a subsidiary. |
| `POST` | `/api/v1/business-units/{id}/locations` | `business-units:manage` | Creates a new physical location within a subsidiary. |

---

## 5. Asset & Equipment Management Endpoints (`/api/v1/assets`)
*Controller:* `AssetsController.cs`

| Method | Route | Required Permission | Step-Up PIN | Description |
| :--- | :--- | :--- | :---: | :--- |
| `GET` | `/api/v1/assets/owner-summary` | `assets:read-all` | No | Consolidated holding-level valuation and asset breakdown across all subsidiaries. |
| `GET` | `/api/v1/assets` | `assets:read` | No | Queries assets with optional `businessUnitId`, `category`, `status`, and `search` filters. |
| `GET` | `/api/v1/assets/{code}` | `assets:read` | No | Exact lookup by full 2D barcode code (e.g., `AST-CAM-0048`). |
| `GET` | `/api/v1/assets/lookup/{query}` | `assets:read` | No | Universal scanner lookup matching compact `ShortTag` (`MQ-0042`), full `Code`, or `SerialNumber`. |
| `POST` | `/api/v1/assets` | `assets:create` | No | Standard asset registration scoped to a business unit. |
| `POST` | `/api/v1/assets/quick-register` | `assets:create` | No | Fast 30-second registration supporting Serialized & Bulk tracking with automatic compact `ShortTag` generation. |
| `POST` | `/api/v1/assets/upload-photo` | `assets:create` | No | Multipart upload ($\le 10\text{MB}$) to allowlisted folders (`master-photos`, `damage-photos`, `repair-invoices`, `receipts`) with magic-byte verification (`JPG`/`PNG`/`WEBP`/`PDF`); returns URL & SHA-256 hash. |
| `POST` | `/api/v1/assets/checkout` | `assets:checkout` | **Yes (Borrower)** | Digital Handshake checkout validating borrower's Argon2id PIN and company isolation. |
| `POST` | `/api/v1/assets/checkin` | `assets:checkin` | No | Standard exception-based return; flags damage and logs repair liability when damaged. |
| `POST` | `/api/v1/assets/dispatch` | `assets:checkout` | No | Pragmatic field dispatch for concerts/gigs, personal staff custody, or venue mounting (serialized & bulk). |
| `POST` | `/api/v1/assets/pragmatic-checkin` | `assets:checkin` | No | Pragmatic return restoring bulk quantities and routing damaged gear to `AtWorkshopRepair` (`DamagePendingAssessment = true`). |
| `POST` | `/api/v1/assets/{tagOrCode}/settle-repair` | `assets:create` | **Yes** | Deferred workshop repair settlement recording actual fundi invoice/cost and restoring asset to `Available`. |
| `GET` | `/api/v1/assets/requests` | `assets:read` | No | Lists employee asset booking requisitions (optional `?status=`). |
| `POST` | `/api/v1/assets/requests` | `assets:request` | No | Submits a new booking requisition for an asset. |
| `POST` | `/api/v1/assets/requests/{id}/approve` | `assets:approve` | **Yes** | Approves pending request by GUID or human-readable `RequestCode` (e.g., `AR-2026-041`). |
| `POST` | `/api/v1/assets/requests/{id}/reject` | `assets:approve` | **Yes** | Rejects pending request with reason. |
| `GET` | `/api/v1/assets/checkout-logs` | `assets:read` | No | Retrieves historical custody & checkout audit logs (optional `?assetId=`). |

---

## 6. Bar Stock & Hospitality Endpoints (`/api/v1/bar`)
*Controller:* `BarController.cs`

| Method | Route | Required Permission | Step-Up PIN | Description |
| :--- | :--- | :--- | :---: | :--- |
| `GET` | `/api/v1/bar/products` | `bar:read` | No | Lists beverage SKUs with Main Store and Front Bar stock balances. |
| `POST` | `/api/v1/bar/products` | `bar:grn-manage` | No | Registers a new bar product SKU with volume (ml), pricing, and reorder point. |
| `POST` | `/api/v1/bar/products/{id}/receive` | `bar:grn-manage` | **Yes** | Receives supplier delivery units into Main Store against a GRN reference. |
| `POST` | `/api/v1/bar/products/{id}/transfer` | `bar:grn-manage` | **Yes** | Transfers units from Main Store to Front Bar inventory. |
| `GET` | `/api/v1/bar/recipes` | `bar:read` | No | Lists configured drink recipes and ingredient milliliter formulas. |
| `POST` | `/api/v1/bar/dispense` | `bar:dispense` | No | Fulfills a drink recipe order, atomically deducting exact ingredient volumes from Front Bar stock. |
| `POST` | `/api/v1/bar/blind-audit` | `bar:audit` | **Yes** | Submits physical count during blind shift handover and computes theoretical vs. physical variance. |

---

## 7. Corporate Invoicing & Clients Endpoints (`/api/v1/invoices`, `/api/v1/clients`)
*Controllers:* `InvoicesController.cs`, `ClientsController.cs`

| Method | Route | Required Permission | Step-Up PIN | Description |
| :--- | :--- | :--- | :---: | :--- |
| `GET` | `/api/v1/clients` | `invoices:read` | No | Lists corporate client profiles (optional `?search=`). |
| `POST` | `/api/v1/clients` | `invoices:create` | No | Creates a verified corporate client profile (TIN, VRN, address, credit limit). |
| `GET` | `/api/v1/invoices` | `invoices:read` | No | Lists invoices scoped by user permissions and optional `businessUnitId`. |
| `POST` | `/api/v1/invoices` | `invoices:create` | No | Issues a new Pro-Forma or Tax Invoice with atomic sequential numbering. |
| `POST` | `/api/v1/invoices/{id}/payments` | `invoices:create` | **Yes** | Registers a verified payment receipt against an invoice and updates settlement status. |
| `POST` | `/api/v1/invoices/{id}/convert` | `invoices:approve` | **Yes** | Converts an approved Pro-Forma into a sequentially numbered Tax Invoice. |
| `GET` | `/api/v1/invoices/clients/{clientId}/statement` | `invoices:read` | No | Generates date-range Client Account Statement (defaults to trailing 90 days). |

---

## 8. Enterprise Settings & Hardware Registry Endpoints (`/api/v1/settings`)
*Controller:* `SettingsController.cs`

| Method | Route | Required Permission | Step-Up PIN | Description |
| :--- | :--- | :--- | :---: | :--- |
| `GET` | `/api/v1/settings` | `settings:read` | No | Returns permission-scoped settings payload and actor UI capability flags. |
| `PUT` | `/api/v1/settings/organization` | `settings:org-manage` | No | Updates Holding Name, HQ Address, TIN, VRN, contact info, and default currency. |
| `PUT` | `/api/v1/settings/policies` | `settings:security-manage` | **Yes** | Updates dual-PIN checkout rules, lockout thresholds, blind audit, and credit-hold policies. |
| `PUT` | `/api/v1/settings/finance` | `settings:finance-manage` | **Yes** | Updates default VAT %, payment terms, base currency, TRA EFD toggle, and invoice footer. |
| `PUT` | `/api/v1/settings/notifications` | `settings:notifications-manage` | No | Configures SSE, SMTP email, and outbound webhook settings. |
| `POST` | `/api/v1/settings/notifications/test` | `settings:notifications-manage` | No | Dispatches a live test notification through configured channels. |
| `GET` | `/api/v1/settings/hardware` | `settings:read` | No | Lists registered hardware devices (optional `?businessUnitId=`). |
| `POST` | `/api/v1/settings/hardware` | `hardware:registry-manage` | No | Registers a new thermal receipt printer, label printer, or scanner in the centralized registry. |
| `PUT` | `/api/v1/settings/hardware/{id}` | `hardware:registry-manage` | No | Updates an existing hardware device configuration. |
| `DELETE` | `/api/v1/settings/hardware/{id}` | `hardware:registry-manage` | **Yes** | Deletes a registered hardware device. |
| `POST` | `/api/v1/settings/hardware/{id}/test-result` | `hardware:bind-local` | No | Logs local workstation hardware test print/ping result. |
| `GET` | `/api/v1/settings/health` | `settings:security-manage` | No | Returns internal infrastructure & database health telemetry. |

---

## 9. Security Audit & Real-Time Notification Endpoints (`/api/v1/audit`, `/api/v1/notifications`)
*Controllers:* `AuditController.cs`, `NotificationsController.cs`

| Method | Route | Required Permission | Description |
| :--- | :--- | :--- | :--- |
| `GET` | `/api/v1/audit` | `audit:read` | Queries tamper-evident audit logs filtered by `category`, `action`, `businessUnitId`, `isSuccess`, `limit`. |
| `GET` | `/api/v1/audit/verify-integrity` | `audit:read` | Executes full SHA-256 hash-chain mathematical verification across the entire audit ledger. |
| `GET` | `/api/v1/notifications` | `Authorize` | Returns caller's persisted notification feed and unread count (`?unreadOnly=&limit=`). |
| `POST` | `/api/v1/notifications/{id}/read` | `Authorize` | Marks a single notification as read. |
| `POST` | `/api/v1/notifications/read-all` | `Authorize` | Marks all caller notifications as read. |
| `GET` | `/api/v1/notifications/stream` | `Authorize` | **SSE Real-Time Stream** (`text/event-stream`, `X-Accel-Buffering: no`) emitting `event: connected`, `event: notification`, and `: ping` every 25 seconds. |
| `POST` | `/api/v1/notifications/devices` | `Authorize` | Registers an FCM / APNs / Web Push token for the caller's device. |
| `DELETE` | `/api/v1/notifications/devices/{token}` | `Authorize` | Removes a device push token on logout. |

---

## 10. Revision History

| Version | Date | Author | Summary of Changes |
| :--- | :--- | :--- | :--- |
| `1.0.0` | `2026-10-01` | Backend Team | Initial API blueprint in `BACKEND_IMPLEMENTATION_PLAN.md`. |
| `2.0.0` | `2026-11-24` | Backend Engineering Team | Complete as-built specification across all 10 controllers, SSE stream, Step-Up PIN flags, and PBAC requirements. |
