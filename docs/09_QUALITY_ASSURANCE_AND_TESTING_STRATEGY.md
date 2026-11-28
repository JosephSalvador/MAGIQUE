# Quality Assurance & Testing Strategy Specification
## Magique Business Operating System (MBOS)

| Document Control Field | Value |
| :--- | :--- |
| **Document ID** | `DOC-MBOS-009` |
| **Document Title** | Quality Assurance & Testing Strategy Specification |
| **Version** | `2.0.0` |
| **Status** | `Approved — Official Baseline` |
| **Classification** | `Confidential / Internal QA & Engineering` |
| **SDLC Phase** | `Phase 3: Verification, Quality Gates & Test Design` |
| **Effective Date** | `2026-11-24` |
| **Prepared By** | `Quality Assurance & Engineering Team` |
| **Parent Document** | [`DOC-MBOS-000` — Master System Documentation](../PROJECT_DOCUMENTATION.md) |

---

## 1. Verification Philosophy & Quality Gates

Every change merged to `main` must pass automated static analysis and regression test suites prior to deployment:

| Pipeline Gate | Scope | Blocking Failure Condition |
| :--- | :--- | :--- |
| **Backend CI Gate** | `dotnet test backend/Magique.Backend.slnx -c Release` | Any unit, security, RBAC, audit, or domain logic failure blocks Docker image build & Azure deployment. |
| **Frontend Static Gate** | `flutter analyze --no-fatal-infos` | Any Dart compiler error or lint warning blocks Cloudflare Pages deployment. |
| **Frontend Test Gate** | `flutter test` | Any widget, responsive layout, security hardening, Step-Up PIN, or peripheral test failure blocks release. |

---

## 2. Backend Automated Test Suites (`.NET 10 / xUnit`)

*Location:* `backend/tests/Magique.Application.Tests/`

| Test Suite File | Domain Covered | Verification Focus |
| :--- | :--- | :--- |
| `PasswordValidatorTests.cs` | Authentication Security | Password complexity enforcement and weak-password rejection. |
| `LoginBruteForceTests.cs` | Authentication Security | Consecutive failed login counting, account lockout triggers, and unlock recovery. |
| `RefreshTokenRotationTests.cs` | Session Security (RTR) | Single-use refresh token rotation, token family revocation on reuse breach, and `SecurityStamp` invalidation. |
| `StepUpPinVerificationTests.cs` | Step-Up PIN Security | Argon2id 4-digit PIN verification across privileged actions, failure lockout, and unauthorized actor rejection. |
| `PermissionAuthorizationTests.cs` | PBAC / RBAC | Granular `[HasPermission]` enforcement across all 11 roles and zero-permission default for unactivated users. |
| `StaffActivationTests.cs` | User Lifecycle | Holding gate (`PendingActivation`), admin activation, rejection, deactivation, and instant revocation. |
| `OnboardingAndCodeSequenceTests.cs` | Organization & HR | Cascading company onboarding options and atomic `EMP`/`CON`/`EXT` code sequence generation. |
| `SecurityAuditTests.cs` | Audit Vault | Automated security audit log recording on sensitive mutations and failures. |
| `AuditLedgerIntegrityTests.cs` | Cryptographic Ledger | SHA-256 hash-chain verification and mathematical tamper/deletion detection. |
| `AssetCheckoutTests.cs` | Asset Custody | Digital Handshake checkout, borrower PIN validation, and custody state transitions. |
| `MultiBusinessAssetTests.cs` | Multi-Tenant Isolation | Cross-subsidiary isolation guards and holding-level consolidated summary accuracy. |
| `PragmaticAssetManagementTests.cs` | Universal Assets | 30-second quick register, bulk vs. serialized dispatch, pragmatic check-in, and deferred workshop repair settlement. |
| `SecurityHardeningAndBarTests.cs` | Bar & Hardening | Bar GRN receipt, front-bar transfer, recipe ml depletion, blind shift variance, and security hardening regressions. |
| `EnterpriseDatabaseArchitectureTests.cs` | Database Schema | Multi-domain EF Core relationships, constraints, and `xmin` concurrency configuration. |
| `NotificationSystemTests.cs` | Real-Time Notifications | Notification persistence, unread counters, read/read-all actions, SSE broadcasting, and device token registration. |
| `SettingsAndHardwareTests.cs` | Settings & Hardware | Permission-scoped enterprise settings mutations, Step-Up PIN enforcement, and hardware device registry CRUD. |

---

## 3. Frontend Automated Test Suites (`Flutter / flutter_test`)

*Location:* `test/`

| Test Suite File | Domain Covered | Verification Focus |
| :--- | :--- | :--- |
| `test/security_hardening_test.dart` | Client Security | Token handling, privilege boundaries, and security guardrails. |
| `test/features/assets/step_up_pin_request_approval_test.dart` | Step-Up PIN UX | `MagiqueStepUpPinDialog` Auto-Sign flow on asset request approval/rejection. |
| `test/shared/widgets/intelligent_sidebar_privileges_test.dart` | RBAC Navigation | Verifies sidebar strictly exposes only modules authorized for active role. |
| `test/features/shell/main_shell_navigation_test.dart` | App Shell | Navigation shell routing, workspace switching, and active module states. |
| `test/responsive_ui_test.dart` | Responsive Design | Breakpoint adaptation across Desktop ($\ge 1024$px), Tablet, and Mobile ($< 768$px) viewports. |
| `test/shared/design_system/magique_data_table_test.dart` | Design System | Standardized `MagiqueDataTable` sorting, filtering, selection, and empty states. |
| `test/features/assets/asset_enterprise_features_test.dart` | Asset Workspace | Interactive KPI filtering, quick registration, dispatch, and repair settlement UI flows. |
| `test/features/assets/asset_sticker_test.dart` | Asset Labels | Sticker preview layouts (`Square50LayoutMode`), customization options, and tag payloads. |
| `test/features/assets/adaptive_segmented_control_test.dart` | UI Controls | Adaptive segmented control rendering and state toggles. |
| `test/industrial_label_test.dart` | Label Printing Engine | TSPL, ZPL, and PDF label generation across industrial thermal formats. |
| `test/peripheral_device_test.dart` | Hardware Peripherals | ESC/POS receipt byte formatting, cash drawer kick pulses, and HID barcode burst interception. |
| `test/features/invoices/invoice_pipeline_table_test.dart` | Corporate Invoicing | Invoice pipeline table rendering, status badges, and actions. |
| `test/features/users/users_access_table_test.dart` | Users & IAM UI | Staff directory, pending activation queue, and role badges. |
| `test/features/settings/settings_screen_test.dart` | Settings & Hardware UI | Permission-gated settings tabs and workstation hardware binding controls. |
| `test/widget_test.dart` | Smoke Test | Application bootstrap and root widget sanity check. |

---

## 4. Test Execution Commands

```powershell
# Run all Backend (.NET 10) unit & security tests
dotnet test backend/Magique.Backend.slnx --configuration Release --verbosity normal

# Run Flutter static analysis
flutter analyze --no-fatal-infos

# Run all Flutter unit, widget, security & peripheral tests
flutter test

# Run a specific Flutter test file (example: security hardening)
flutter test test/security_hardening_test.dart
```

---

## 5. Manual & Pre-Release Acceptance Checklist

Before promoting a major release to production:
1. Verify `GET /health` returns HTTP `200` on `https://magique-api.joberthix.xyz/health`.
2. Execute a live **Step-Up PIN** test on a non-production account and verify 3-strike lockout + Admin unlock.
3. Scan a printed `50mm × 50mm` QR/1D asset sticker with both a USB laser scanner and mobile camera to verify `GET /api/v1/assets/lookup/{tag}`.
4. Perform a test ESC/POS thermal print and verify RJ11 cash drawer pulse (if attached).
5. Run `GET /api/v1/audit/verify-integrity` and confirm `isValid: true` with zero broken hash links.
6. Verify the latest encrypted PostgreSQL backup exists in Cloudflare R2 (`mbos-backups/daily/`).

---

## 6. Revision History

| Version | Date | Author | Summary of Changes |
| :--- | :--- | :--- | :--- |
| `1.0.0` | `2026-11-24` | QA & Engineering Team | Initial official QA strategy and complete test suite catalog across backend (16 active suites) and Flutter client (15 suites). |
