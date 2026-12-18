# Magique Business OS — Deep Project Review

**Review date:** 17 December 2026  
**Reviewed branch:** `staging`  
**Base commit:** `108d2aa2150d80adeb50a41a740cd24c5782c105`  
**Scope:** Current working tree, including existing modified and untracked source.

## 1. Executive conclusion

**This is a substantial, functioning business-platform implementation, but the reviewed working tree is not ready for an unrestricted production release.**

The architecture has useful foundations: four purpose-specific Flutter applications, six reusable packages, a layered .NET backend, PostgreSQL schemas, permission policies, accounting workflows, hardware integration, and automated delivery. The API release build and Flutter static analysis pass.

However, the review found release-blocking authentication and privilege-escalation paths, inconsistent business-unit isolation, fragile offline synchronization, financial integrity problems, and 55 failing Flutter tests. Passing backend tests currently give incomplete assurance: one authentication test explicitly expects an insecure email-only Google SSO flow to succeed.

### Most urgent findings

1. **Google SSO can issue a session without verifying a Google token.**
2. **Startup provisions a privileged account with embedded credentials and reactivates/unlocks that account on subsequent starts.**
3. **Bar-audit permission can be used to reach staff provisioning without the intended role restrictions.**
4. **Initial passwords/PINs are retrievable across user boundaries; initial PINs also escape audit-log redaction.**
5. **Several asset, bar, payroll, and treasury operations trust supplied identifiers without checking the caller's business-unit access.**
6. **The Flutter test baseline is failing: 132 passed, 55 failed.**

**Recommended direction:** Stabilize identity, authorization, transactional correctness, and tests before expanding features further.

## 2. Review method and evidence boundaries

Work performed:

- Inspected repository layout, workspace manifests, backend projects, feature directories, controllers, persistence configuration, migrations, authentication and authorization paths.
- Followed representative asset, bar/POS, guest, billing, finance/payroll, client-portal, offline, audit, notification, and hardware flows.
- Reviewed CI/CD, Docker, Azure provisioning, Android signing, backup configuration, and documentation.
- Built the API in Release mode, ran the backend suite, ran Flutter static analysis, and ran every Flutter workspace member that has a `test/` directory.
- Reviewed failure logs and traced representative failures to current UI/test contracts.

The repository already contained **158 tracked modified entries and 36 untracked entries** at inventory time. Untracked entries can represent directories containing multiple files. Findings describe that working tree, not just the base commit.

This is a repository-wide structural review with targeted deep code-path analysis, not a claim that every line was manually audited. Security findings below are source-supported unless explicitly identified as execution results. Live production exposure, database migration execution against PostgreSQL, physical printers/scanners, mobile release builds, load tests, and backup restoration were not exercised. Dependency vulnerability scanning and legal/tax certification were outside the executed checks.

Line references describe the reviewed snapshot and may move as development continues.

## 3. Correct module count and project inventory

### 3.1 Current application modules: **9**

The authoritative current code is `backend/src/Magique.Domain/Enums/AppModule.cs:3-13`, corroborated by the portal shell and permission matrix.

| # | Module | Main purpose |
|---|---|---|
| 1 | System Hub | Role-aware entry point and operational navigation |
| 2 | Executive Dashboard | Consolidated business metrics and oversight |
| 3 | Asset Management | Registration, custody, dispatch, returns, repairs, labels, valuation |
| 4 | Bar Inventory | Stock, POS orders, counters, kitchen/bar queues, shifts, settlement, guest services |
| 5 | Invoice Management | Clients, quotations/pro-formas/tax invoices, payments, statements, credit notes |
| 6 | Finance & Accounting | Requests/vouchers, GL, treasury, AP, payroll, budgets, reports |
| 7 | Audit Logs | Security events, entity changes, integrity inspection |
| 8 | Users & Access | Staff onboarding, roles, account lifecycle, credentials |
| 9 | Settings | Organization, security, finance, notifications, hardware |

**Correction to the earlier answer:** Four was the number of operational groupings in the older SOP document. The implementation currently defines nine application modules. Authentication, notifications, organization, client self-service, and guest QR capabilities also appear as backend feature areas or application surfaces; those are different counting schemes.

### 3.2 Applications: **4**

| Application | Location | Intended users |
|---|---|---|
| Management portal | `apps/magique_portal` | Management, finance, administration, operational staff |
| Bar/POS | `apps/magique_pos` | Waiters, bartenders, cashiers, kitchen and bar managers |
| Field/asset operations | `apps/magique_ops` | Storekeepers, requesters and field teams |
| Client portal | `apps/magique_client` | External corporate clients |

The public guest QR interface is hosted inside the management portal application, selected from URL parameters/path in `apps/magique_portal/lib/main.dart:74-101`.

### 3.3 Shared Flutter packages: **6**

| Package | Responsibility |
|---|---|
| `magique_core` | Models, API client, state, localization, local storage, synchronization |
| `magique_ui` | Shared design system, navigation, dialogs, panels, themes |
| `magique_bar_ui` | POS, bar stock, floor-map and hospitality components |
| `magique_ops_ui` | Asset custody, dispatch, return and scanner components |
| `magique_billing_ui` | Billing presentation/PDF support |
| `magique_hardware` | Scanners, thermal labels/receipts, network and native printer support |

### 3.4 Backend and repository size

| Item | Observed count |
|---|---:|
| Backend production projects | 4: Domain, Application, Infrastructure, API |
| Backend test projects | 1 |
| Application feature directories | 12 |
| API controllers | 14 |
| HTTP method attributes in controllers | 180 |
| Declared `DbSet<>` properties | 72 |
| Database schema domains | 6: org, iam, assets, finance, hospitality, audit |
| Migration implementation files | 20 |
| User-role enum members | 14 |
| Permission string constants | 59 |
| Dart source/test files in measured roots | 205 |
| C# source/test files in measured roots | 232 |
| Dart nonblank lines | 86,011 |
| C# nonblank lines | 33,515 |
| Dart test files | 39 |
| C# test source files | 26 |
| GitHub Actions workflows | 8 |

Source measurements cover `apps`, `packages`, `backend/src`, and `backend/tests`; build/cache/generated directories and migrations were excluded from source-line counts. Nonblank lines include comments. HTTP attributes are a source inventory, not a runtime OpenAPI count. `DbSet` count is not a claim that a deployed database contains exactly 72 tables.

## 4. Verification results

### 4.1 Toolchain

- Flutter **3.50.0**, stable.
- Dart **3.14.0**.
- .NET SDK **10.0.404**.

### 4.2 Executed checks

| Check | Result |
|---|---|
| API Release build | **Passed**, 0 warnings, 0 errors |
| Backend tests | **123 passed**, 0 failed, 0 skipped |
| Flutter analysis across packages/apps | **Passed**, no issues found |
| All existing Flutter test directories | **132 passed, 55 failed** |

Flutter breakdown:

| Workspace member | Passed | Failed |
|---|---:|---:|
| `magique_client` | 4 | 0 |
| `magique_ops` | 6 | 0 |
| `magique_portal` | 84 | 45 |
| `magique_pos` | 12 | 0 |
| `magique_bar_ui` | 2 | 4 |
| `magique_core` | 13 | 0 |
| `magique_ui` | 11 | 6 |
| **Total** | **132** | **55** |

`magique_billing_ui`, `magique_hardware`, and `magique_ops_ui` have no package-local `test/` directory. Some shared components are tested from the portal.

### 4.3 Meaning of the Flutter failures

Observed patterns:

- English-text expectations fail against changed labels or Swahili-default state. For example, sidebar tests instantiate `AppState()` and expect English labels, while `AppState` defaults to Swahili (`app_state.dart:204`).
- Bar setup/product/GRN tests expect labels or presets that the current UI does not render.
- Staff-dialog tests trigger Flutter assertions about `ListTile` backgrounds/ink being obscured by a colored `DecoratedBox`.
- The quick-stepper test measures a **36-pixel** chip where its test contract requires **48 pixels**.
- Other tests fail when widget predicates or expected state no longer match.

These are not all demonstrated production functional failures; some are stale test contracts or fixtures. They still make the verification baseline unusable until reconciled with intended behavior. Do not resolve them simply by deleting assertions.

### 4.4 Reproduction and retained evidence

```powershell
dotnet build backend/src/Magique.Api/Magique.Api.csproj --configuration Release --no-restore
dotnet test backend/Magique.Backend.slnx --configuration Release
flutter analyze --no-fatal-infos packages apps
```

Run `flutter test --reporter expanded` from each of the seven workspace members listed above.

Local evidence:

- Backend TRX: `C:\Users\hp\AppData\Local\Temp\opencode\magique-review-backend\project-review.trx`
- Full Flutter run: `C:\Users\hp\.local\share\opencode\shell\4d2e1d40e4519ed103edf3329d64a4978c6ae31b\sh_282e0b23b0010mcLvCKjBGrH17.out`

## 5. Architecture and functional assessment

### 5.1 Strengths

- **Useful separation of concerns:** Four backend layers and shared Flutter packages provide a workable foundation for continued development.
- **Real domain implementation:** This is more than a UI scaffold. It contains custody state transitions, recipe/stock movements, receivables, accounting entries, payroll calculations, and operational workflows.
- **Several good security primitives:** Salted PBKDF2 passwords, Argon2id PINs, constant-time comparisons, hashed refresh tokens, security-stamp checks, and permission policies are present.
- **External client separation:** Dedicated client-portal policies and actor-derived client queries are stronger than the inconsistent internal business-unit checks.
- **Persistence safeguards:** PostgreSQL `xmin` concurrency is configured for selected high-contention entities. Invoice payments check business-unit scope and prevent overpayment.
- **Accounting foundations:** Balanced-entry validation, locked-period checks, and maker/checker checks exist in selected finance flows.
- **Upload controls:** Asset uploads validate extension, size, folder and file signature; local storage constrains folder paths.
- **Operational UX:** Responsive components, English/Swahili support, role-aware navigation, terminal interfaces and hardware abstractions are implemented.
- **Deployment foundation:** API images run as a non-root user; production Compose requires database/JWT secrets and does not publish PostgreSQL directly.

### 5.2 Domain status

| Area | Implementation observed | Main concern |
|---|---|---|
| Assets | Serialized/bulk gear, requests, checkout/dispatch, returns, repair settlement, labels, depreciation | Business-unit checks, offline replay, audit truthfulness |
| Bar/POS | Multi-counter tickets, stock receipt/restock, floor map, shifts, cashier and recipe operations | Guest ownership, ticket numbering, concurrent updates |
| Billing | Document lifecycle, client statements, receipts, payments, credit notes and GL links | Atomicity and cross-entity financial-account validation |
| Finance | Requests, approvals, treasury, reconciliation, vendor bills, payroll, budgets, reports | Uneven authorization, reconciliation logic, payroll/depreciation edge cases |
| IAM | Password/Google/PIN login, onboarding, roles and account lifecycle | Critical authentication/provisioning flaws |
| Client portal | Separate login/shell and client-scoped endpoints | Limited end-to-end coverage; logout revocation gap |
| Guest experience | Public menu/hub, bills, service requests, loyalty, vouchers and ordering | Public lookup exposes more than table-scoped data |
| Audit | Security hash chain and entity before/after changes | Race-prone append, PIN redaction gap, inaccurate metadata |
| Offline | Persistent action queue and cached operational data | Queue ownership, durability, retries and idempotency |
| Notifications | Persisted feeds, SSE, scheduled/external delivery infrastructure | Process-local fan-out and long-lived authorization |
| Hardware | Windows spooler/COM, TCP printing, barcode input, PDFs/labels | Physical-device acceptance remains unverified |

## 6. Detailed findings

Severity reflects likely business impact in the reviewed implementation. **Critical/High findings should be treated as release blockers for the affected capabilities.**

### F01 — Critical: Google SSO permits unverified identity

**Evidence:** `backend/src/Magique.Application/Features/Auth/Commands/GoogleSsoCommand.cs:46-145,233-271`; `backend/src/Magique.Api/Controllers/AuthController.cs:56-71`.

Google verification only runs when `IdToken` is present and does not start with `MOCK_` or `TEST_`. Otherwise, caller-supplied email/subject proceeds to a registered-user lookup and token issuance. There is no development-only gate on this bypass. A supplied Google subject can also be written onto the account.

**Impact:** A registered, eligible user's identity can be asserted without proving control of that Google account. This includes privileged accounts when their status permits login.

**Supporting executed evidence:** `IntelligentAuthAndTerminalTests.cs:38-58` explicitly calls this handler with an email and no ID token and expects success; the backend suite passed.

**Fix:** Require a verified Google identity in every production authentication path. Derive email/subject only from verification results. Inject a fake identity-verification service in tests instead of embedding bypasses in production code. Add HTTP-level tests rejecting missing, mock, expired, wrong-audience, and mismatched-subject credentials.

### F02 — Critical: Startup overrides privileged-account lifecycle

**Evidence:** `backend/src/Magique.Api/Program.cs:261-304`.

Startup independently provisions a specific owner account with embedded password/PIN values. Existing matching accounts are assigned ManagingDirector/global access, made active, and unlocked. This runs before, and independently of, the `Seed:EnableInitialSeed` switch.

**Impact:** Embedded credentials can create privileged access; legitimate deactivation, demotion or locking can be reversed by an application restart.

**Fix:** Replace this with an explicit one-time bootstrap using externally supplied credentials and forced enrollment. Normal startup must not change account privileges or lockout state. Rotate any deployed credentials derived from this code and review affected account activity.

### F03 — Critical: Staff invitation can escalate bar-audit users

**Evidence:** `UsersController.cs:61-90`; `InviteStaffCommand.cs:49-108`; `RolePermissionMatrix.cs:144-153,243-250`.

The controller permits callers with `BarAudit` to invite staff. The handler restricts target roles only when the caller's primary role is exactly `BarOperationsManager`. InventoryAuditor and BarSupervisor also receive `BarAudit`, but do not enter that restrictive branch.

**Impact:** Such callers can reach provisioning of roles outside the intended bar-staff subset, including privileged roles. The handler also accepts additional business-unit IDs without the same bar-manager boundary checks.

**Fix:** Create a dedicated staff-provisioning permission and enforce allowed target roles, caller scope and every requested business unit in the handler. Add negative tests for auditors, supervisors, secondary-role sessions and cross-business invitations.

### F04 — High: Initial credentials are overexposed and PINs enter audit history

**Evidence:**

- `UsersController.cs:320-344`
- `Features/Users/Queries/GetInitialCredentialsQuery.cs:19-44`
- `InviteStaffCommand.cs:174-182,256-287`
- `Infrastructure/Security/AuditSaveChangesInterceptor.cs:19-22,77-96`

The initial-credentials endpoint allows bar-audit callers, accepts any target user ID and does not enforce actor/target scope. The query returns stored plaintext initial credentials. The values are not consumed by retrieval. Login does not clear them; they are cleared by the respective change-credential commands.

The audit interceptor redacts `Password`, `PinHash` and `PinSalt`, but **not `PendingInitialPin`**. User inserts/updates can therefore preserve plaintext initial PINs in entity-change audit JSON even after the user record is cleared.

**Impact:** Credentials can be exposed to unauthorized administrative users and retained in audit exports/backups.

**Fix:** Prefer expiring, single-use enrollment/reset tokens. If credential delivery is retained temporarily, require tightly scoped authorization, reauthentication, explicit expiry, noncacheable responses and audited one-time retrieval. Use explicit sensitive-field metadata for redaction and investigate existing audit records containing PINs.

### F05 — High: Internal business-unit authorization is inconsistent

**Evidence:**

- `AssetsController.cs:46-74` and `Features/Assets/Queries/GetAssetsQuery.cs:25-53`
- `Features/Finance/Commands/PayrollBudgetAndStatements.cs:11-57,69-78`
- `Features/Finance/Commands/TreasuryAndApCommands.cs:34-60,81-104`
- `Features/Finance/Services/GeneralLedgerService.cs:464-481,852-860`

Asset listing accepts an optional business-unit filter without deriving allowed scope from the actor. Compensation updates have no actor context. Several finance mutations accept business/account IDs without checking actor membership or matching ownership. Cash-transfer and payment-account resolution can load accounts by ID alone.

**Impact:** A module permission can become access to another subsidiary's data or financial records. UI filtering does not enforce an API boundary.

**Fix:** Introduce a shared, server-side actor/scope authorization service and require it in every handler. Validate ownership of related entities as well as the primary business unit. The existing scoped invoice-payment flow is a useful starting pattern (`RegisterPaymentCommand.cs:71-77`).

### F06 — High: Guest QR access is not consistently table/order scoped

**Evidence:** `Features/Bar/BarGuestAndOffersOperations.cs:657-693,791-823,845-879`; `BarHospitalityOperations.cs:1048-1072,1126-1149`.

Bill lookup discards the resolved table and searches across the venue by phone, tab label or order number. Loyalty lookup returns an existing profile's email, birthday, spending, notes and voucher information using a phone number, without ownership verification.

Guest ordering passes caller-supplied `ActiveOrderId` into the general order handler. That handler loads the order by ID without requiring it to belong to the resolved QR table/business. Product/recipe lookup is also by ID without a matching business-unit condition.

**Impact:** A public venue/table token can reveal other guests' information or be used to target another open tab when its identifier is known. Enabling self-ordering in any zone also permits the current handler's ordering check to pass for other zones.

**Fix:** Separate public DTOs from staff DTOs, bind guest sessions to a table/visit/order, verify loyalty ownership before revealing personal data, and validate order/product/recipe scope on every request.

### F07 — High: Credential-change and session lifecycle are incomplete

**Evidence:** `Features/Auth/Commands/ChangePasswordCommand.cs:26-57`; `LoginCommand.cs:142-149`; `Infrastructure/Security/JwtTokenGenerator.cs:72-91`; `Api/Middleware/SecurityStampValidationMiddleware.cs:32-43`; `packages/magique_core/lib/core/state/domain_states.dart:220-230`.

Password changes do not rotate `SecurityStamp` or revoke refresh tokens. Initial password-change status is returned to the UI, but active users still receive ordinary permission-bearing tokens and the middleware does not enforce this enrollment restriction. Client-portal logout clears local tokens without invoking server-side revocation.

**Impact:** Existing sessions can remain valid after a password change, and direct API calls can bypass a mandatory first-change UI dialog.

**Fix:** Apply an explicit session revocation policy on credential changes, enforce restricted enrollment sessions server-side, and consistently revoke refresh tokens on logout. Consolidate password validation rather than keeping a separate six-character-only change rule.

### F08 — High: Offline queue is neither safely isolated nor reliably durable

**Evidence:** `packages/magique_core/lib/core/services/offline_sync_queue.dart:19-53,108-146,176-180,215-231`; `local_first_storage_service.dart:120-140`; `core/state/app_state.dart:1750-1764`.

Problems visible in the implementation:

- Queue entries have no submitting-user/session identity and replay using the currently active global API session.
- Logout does not clear or quarantine the queue.
- `processSyncQueue()` iterates a mutable list across network awaits; `enqueue()` can modify that list concurrently.
- `_isSyncing` is not reset in a `finally` block, so an iterator-level exception can leave synchronization stuck.
- Persistence failures are swallowed and enqueue persistence is not awaited.
- There is no transmitted idempotency key or backend replay-deduplication mechanism identified for these actions.
- Retry attempts are counted but do not drive bounded retry/backoff or a dead-letter state.
- PIN-bearing payloads are supported by stock-transfer replay and serialized to ordinary shared preferences.
- Dispatch replay does not forward the newer due-return/duration fields.

**Impact:** Cross-user action attribution, repeated business mutations after ambiguous network responses, lost queued work, stuck synchronization and inconsistent online/offline behavior.

**Fix:** Use a transactional local outbox with actor/business ownership, immutable batch processing, durable acknowledgements, structured errors and server-side idempotency. Require fresh authorization for privileged replay rather than storing raw PINs.

### F09 — High: Migration failures are hidden and startup modifies schema manually

**Evidence:** `Api/Program.cs:154-205,306-309`; `Infrastructure/DependencyInjection.cs:35-40`.

Migration exceptions are logged as nonfatal. Startup then runs many manual `ALTER TABLE` statements, and failures in that block are also swallowed. EF's pending-model-changes warning is explicitly ignored.

**Impact:** An API can start against an incomplete or divergent schema. A successful process or `/health` response does not establish migration success.

**Fix:** Make migrations a controlled deployment step with failure propagation. Move schema changes into reviewed migrations, reconcile the snapshot/history, enable model-drift checks, and test clean-install plus upgrade paths against real PostgreSQL.

### F10 — High: Security audit chain append is race-prone

**Evidence:** `Infrastructure/Security/SecurityAuditService.cs:47-54,92-99`; `Persistence/Configurations/SecurityAuditLogConfiguration.cs:18-19`.

Each writer reads the latest sequence and computes `+1`. Concurrent writers can choose the same number/hash predecessor. The database has a unique sequence index, while write failures are caught and only logged.

**Impact:** Concurrent requests can lose security audit events. Hash chaining does not by itself make appends concurrency-safe or the store immutable.

**Fix:** Serialize chain updates with a database lock/transaction or durable single-writer/outbox design. Add concurrent append tests against PostgreSQL and explicit alerting/recovery for failed audit persistence.

### F11 — High: Finance helpers can commit business state before posting completes

**Evidence:** `RegisterPaymentCommand.cs:117-123`; `GeneralLedgerService.cs:814-833,891-931`; application pipeline registration in `Application/DependencyInjection.cs:16-20`.

Handlers mutate tracked business entities and then call GL helpers. Helpers creating accounts or fiscal periods call `SaveChangesAsync()` on the same context. No encompassing transaction is established by the inspected handler/pipeline path.

**Impact:** On a first-use/missing-period path, a payment or status update can be committed before journal creation finishes. A later error can leave financial state and the ledger inconsistent.

**Fix:** Define one explicit transaction/unit-of-work boundary for each business operation. Avoid hidden saves in helpers or prepare master data separately. Test injected failures between business mutation, account/period initialization and journal posting.

### F12 — High: Financial edge cases can produce incorrect records

**Evidence:**

- Reconciliation: `TreasuryAndApCommands.cs:100-115`
- Payroll: `PayrollBudgetAndStatements.cs:80-107,178-192`
- Depreciation: `TreasuryAndApCommands.cs:303-325`

Specific issues:

1. Bank reconciliation matches a payment by reference **or amount** without constraining business unit, financial account, transaction date, currency conversion or prior matching. Multiple lines can match the same payment.
2. Payroll sums all disbursed salary advances for an employee, clamps net pay to zero, and approval retires all matching disbursed advances. It does not model partial recovery/carry-forward. Advances added after draft calculation can also enter the retirement query.
3. Depreciation treats zero current book value as an uninitialized value and substitutes original cost. A fully depreciated zero-salvage asset can therefore start depreciating again in a later period.

**Fix:** Introduce deterministic scoped reconciliation, explicit per-advance recovery allocations, and unambiguous depreciation initialization/remaining-value rules. Add boundary tests for equal-amount unrelated payments, partial advance recovery, late advances, and fully depreciated assets. Tax-rate correctness was not independently certified in this review.

### F13 — High: POS ticket numbering can collide across days and concurrent requests

**Evidence:** `BarHospitalityOperations.cs:1098-1102,1203-1218`; `BarHospitalityConfigurations.cs:130-134`.

Order/ticket numbers use row counts. Ticket counts reset by creation date, but ticket numbers contain station prefix and sequence **without a date**, while `TicketNumber` has a global unique index.

**Impact:** A later day's ticket can reuse a previous day's number for the same station. Concurrent requests can also select the same sequence. Selected `xmin` coverage does not protect this allocation pattern.

**Fix:** Allocate numbers through a database-backed atomic sequence scoped consistently with their unique key. Protect order append/payment transitions with appropriate concurrency control and test multiple simultaneous POS terminals.

### F14 — High: Flutter verification baseline is failing

**Evidence:** Executed results in section 4; representative files:

- `apps/magique_portal/test/shared/widgets/intelligent_sidebar_privileges_test.dart`
- `apps/magique_portal/test/features/users/users_access_table_test.dart`
- `packages/magique_bar_ui/test/bar_ux_upgrades_test.dart`
- `packages/magique_ui/test/milestone1_shared_ui_test.dart`
- `packages/magique_ui/test/workstation_terminal_dialog_test.dart`

**Impact:** The project cannot currently demonstrate a clean workspace regression baseline. Portal workflows and shared UI changes are particularly difficult to trust.

**Fix:** Make locale and preferences explicit in test fixtures, align label contracts with approved UI behavior, prefer stable keys for behavioral tests, and fix the actual Material/touch-target issues. Retain meaningful assertions and run the entire seven-member suite in CI.

### F15 — Medium: Proxy trust weakens IP-based protections

**Evidence:** `Api/Program.cs:26-33,73-99`.

Forwarded-header known-network/proxy lists are cleared, and rate limiting relies on the resulting remote IP.

**Impact:** If the API can be reached through an untrusted path or the upstream proxy does not sanitize headers, supplied forwarding information can affect rate-limit partitioning and audit attribution. Actual exploitability depends on ingress configuration.

**Fix:** Configure the exact trusted proxy/network boundary and verify direct-ingress/header handling in staging.

### F16 — Medium: Notification design does not match multi-replica and revocation claims

**Evidence:** `Infrastructure/Notifications/NotificationBroadcaster.cs:14-27,48-55`; `Api/Controllers/NotificationsController.cs:104-136`; `deploy/azure/setup-azure.ps1:116-118`.

SSE fan-out is process-local, while production provisioning permits two replicas. Notifications generated on another replica do not automatically reach a subscriber's process. Existing streams do not recheck token expiry/security stamps during their loop. The setup also permits scale-to-zero, which requires an explicit plan for in-process scheduled jobs.

**Impact:** Delayed/missing live updates and sessions that remain connected beyond the request-start security check; scheduled work depends on an instance being active.

**Fix:** Use distributed event delivery or a deliberately single-instance model, reconcile through the persisted feed, revalidate/terminate long-running streams, and move scheduled work to an always-on or independently scheduled execution model.

### F17 — High: Published Android release builds use debug signing

**Evidence:** `apps/magique_pos/android/app/build.gradle.kts:36`, `apps/magique_ops/android/app/build.gradle.kts:36`, `apps/magique_client/android/app/build.gradle.kts:36`; production publication in `.github/workflows/build-pos-app.yml:30-64`.

Release variants explicitly use the debug signing configuration. Production APK workflows build and publish those release variants.

**Impact:** Production signing identity is not deliberately controlled; runner-generated debug keys can disrupt upgrades and do not provide an appropriate release-signing process.

**Fix:** Configure a persistent protected release-signing key, verify certificate identity during CI, and test upgrades from the last distributed APK before distributing a replacement.

### F18 — Medium: CI, backup and artifact configuration have gaps

**Evidence:**

- `.github/workflows/ci-workspace.yml:21-26`
- `.github/workflows/backup-postgres-r2.yml:26-33,45-57`
- `backend/Dockerfile:5-18`

The workspace job tests core plus the four apps, omitting `magique_ui` and `magique_bar_ui`; both omitted packages failed this review. Flutter versions follow floating stable rather than an explicitly recorded release.

The backup workflow references `secrets.AZURE_CREDENTIALS` directly in step `if` expressions, a GitHub Actions expression-context problem; expose presence through an allowed environment context instead and validate the workflow. Its dump/compress/encrypt pipeline does not explicitly enable `pipefail`, allowing an earlier pipeline failure to be masked under the default shell behavior.

The Docker build copies project files and `src/`, but not root `backend/Directory.Build.props`, so repository-wide assembly/package metadata is omitted from the container build context's project hierarchy.

**Fix:** Discover all test-bearing workspace members automatically, pin toolchains, lint workflows, explicitly fail backup pipelines on every stage, validate restoration, and copy shared build properties into the image build.

### F19 — Medium: Health and readiness checks are superficial

**Evidence:** `Api/Program.cs:388-409`; `.github/workflows/deploy-backend-azure.yml:86-89`.

`/health` always returns a static healthy response without checking database reachability or schema readiness. Deployment verification calls this endpoint. Build/version values are hardcoded.

**Impact:** Deployment can be reported healthy while business endpoints fail; incident identification is harder when runtime identity does not match the deployed commit.

**Fix:** Separate liveness from readiness, add database/schema readiness checks, and inject build/commit metadata at build time. Include representative authenticated smoke tests in staging.

### F20 — Medium: Audit metadata can misrepresent activity

**Evidence:** `Features/Assets/Commands/DispatchAssetCommand.cs:97-118`; `AuditSaveChangesInterceptor.cs:132-136`; `JwtTokenGenerator.cs:50-51`.

Pragmatic dispatch records `PinVerified = true` without verifying a PIN in that handler. The entity audit interceptor looks for `employeeCode`/`fullName` claims while tokens emit `employee_code`/`full_name`.

**Impact:** Custody records can falsely imply PIN verification, and actor display metadata may fall back to email/system values.

**Fix:** Record explicit authorization method separately from actual PIN verification, and centralize claim names shared by token production and audit consumption.

### F21 — Medium: Large shared state/API files and stale documentation raise change risk

**Evidence:** `packages/magique_core/lib/core/services/api_service.dart`, `core/state/app_state.dart`, `Features/Bar/BarHospitalityOperations.cs`, `README.md:24-32`, `docs/06_OPERATIONAL_MODULES_AND_SOPS.md:20-24`.

Largest measured files include:

| File | Nonblank lines |
|---|---:|
| `api_service.dart` | 3,243 |
| `app_state.dart` | 3,047 |
| `BarHospitalityOperations.cs` | 2,356 |
| `users_access_screen.dart` | 2,203 |
| `settings_screen.dart` | 2,026 |
| `finance_accounting_screen.dart` | 1,790 |

Shared slices frequently forward the root notifier, limiting state isolation. Broad exception-to-null/false behavior in the API/storage layer obscures network, authorization, validation and persistence failures.

Documentation still references four operational modules, ten controllers, eleven roles, thirty-three permissions and thirty-one entities. Current inventory is materially larger. Root quick-start instructions also assume a runnable root Flutter app, whereas the root manifest is now a workspace.

**Fix:** Extract domain API clients/repositories and focused state incrementally, introduce typed result/error handling, and update module/API/data/role documentation from current source. Document running Flutter from the chosen app directory.

## 7. Testing and assurance gaps

The 123 backend tests are useful but are concentrated in one project using EF Core InMemory. Its project references Domain/Application/Infrastructure, not the API project.

That means the passing result does not by itself validate:

- HTTP routing, controller authorization combinations, forwarded headers, rate limiting or startup behavior.
- PostgreSQL migrations, foreign keys, unique constraints, native concurrency and transaction semantics.
- Concurrent audit-chain append, refresh-token consumption, ticket-number allocation or payment submission.
- All business-unit/role combinations, especially newly added guest and finance flows.
- Offline queue persistence failure, user switching, concurrent enqueue/replay and response-loss duplication.

Priority regression scenarios:

1. Missing/invalid Google identity proof must never issue a session.
2. Restart must preserve privileged-account deactivation, lock and role changes.
3. Auditors/supervisors must not provision elevated roles or read unrelated initial credentials.
4. Every scoped handler must reject foreign business units and foreign related-entity IDs.
5. A QR session must not read or append to another visit's tab.
6. Credential changes must have explicit, tested session-revocation behavior.
7. Business records and journals must commit or roll back together.
8. Reconciliation must not match unrelated equal-amount payments or reuse one payment.
9. Payroll must preserve unrecovered advances; zero-book-value assets must remain fully depreciated.
10. Concurrent orders and next-day tickets must receive unique numbers.
11. Queue retries after response loss must not duplicate a mutation.
12. English/Swahili UI suites must have deterministic preferences and meaningful interaction assertions.

Use real PostgreSQL integration tests for persistence-sensitive cases and HTTP-hosted tests for authorization/startup boundaries.

## 8. Prioritized repair roadmap

### Phase 1 — Identity and access boundaries

**Focus:** F01-F07.

- Require verified Google identity; remove runtime test bypasses.
- Remove implicit privileged-account provisioning/reactivation.
- Correct invitation and initial-credential permissions.
- Prevent PIN leakage into audit records.
- Enforce actor/business/related-entity authorization.
- Restrict guest sessions and implement credential-change session policy.

**Exit evidence:** Negative HTTP tests for each identified bypass; startup tests proving account state is preserved; no plaintext initial PINs in new audit records.

### Phase 2 — Data and financial integrity

**Focus:** F08-F13 and F20.

- Rebuild queue ownership, durability and deduplication.
- Make migrations fail visibly and validate against PostgreSQL.
- Make audit append concurrency-safe.
- Add operation-level transaction boundaries.
- Correct reconciliation, advance recovery, depreciation and ticket numbering.
- Correct custody/audit metadata.

**Exit evidence:** PostgreSQL concurrency/rollback tests and offline response-loss/user-switch tests pass.

### Phase 3 — Release and regression reliability

**Focus:** F14-F19.

- Resolve all 55 Flutter failures against intended UX.
- Include all shared-package tests in CI.
- Configure production Android signing.
- Correct backup/workflow/build metadata issues.
- Establish readiness checks, verified proxy trust and an explicit SSE/scheduler scaling model.

**Exit evidence:** Clean workspace CI, tested upgradeable signed APKs, a successful restore drill, and staging smoke tests identifying the deployed commit.

### Phase 4 — Maintainability and documentation

**Focus:** F21.

- Split the largest API/state/operation files around domain boundaries.
- Consolidate authorization, claims, validation and error contracts.
- Refresh the architecture, module, API, database and operator documentation.
- Add representative end-to-end workflows and physical hardware acceptance records.

## 9. Final assessment

| Dimension | Assessment |
|---|---|
| Feature breadth | Substantial implementation across nine application modules |
| Architectural foundation | Useful layered backend and multi-app workspace |
| Build/static quality | API build and Flutter analysis pass |
| Automated regression state | Backend green; Flutter baseline failing |
| Authentication/authorization | Release-blocking defects |
| Data/financial integrity | Several high-priority correctness and concurrency gaps |
| Offline reliability | Requires redesign of critical queue guarantees |
| Deployment maturity | Working foundation with signing/readiness/backup gaps |
| Production recommendation | Stabilize and verify the identified boundaries before broad release |

**Bottom line:** The project has enough implemented functionality to justify strengthening the existing architecture. Its immediate need is a focused security, integrity and regression-stabilization phase.
