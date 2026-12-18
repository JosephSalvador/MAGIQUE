# In-App Notification Engine — Architecture & Implementation Plan

**Document ID:** `DOC-MBOS-011`  
**Status:** Proposed (planning only — no code changes in this document)  
**Date:** 2026-12-18  
**Scope:** In-app notifications for every Magique user cohort, role, application surface, business unit, client-portal user, and future subscription plan tier  
**Related documents:** `docs/02_SYSTEM_ARCHITECTURE_DESIGN.md`, `docs/03_DATA_MODEL_AND_DATABASE_DESIGN.md`, `docs/04_API_INTERFACE_SPECIFICATION.md`, `docs/06_OPERATIONAL_MODULES_AND_SOPS.md`, `docs/PROJECT_DEEP_REVIEW_2026-12-17.md` (finding F16)

---

## 1. Executive summary

Magique already has a working notification foundation: persisted PostgreSQL rows (`audit.notifications`), role/user targeting (`INotificationService`), a Server-Sent Events stream (`GET /api/v1/notifications/stream`), a daily/time-based sweeper (`NotificationSchedulerService`), optional SMTP/webhook/push dispatch, and a notification bell in `TopHeaderBar` used by the management portal.

However, the current implementation is a **notification utility**, not a complete **notification engine**. It lacks:

- A central event/template layer, audience resolver, and delivery/outbox model.
- Broadcast/all-users targeting and per-user preferences.
- Coverage for every app surface (POS and Ops only show a toast; Client Portal has no notification UI).
- Server-side filtering by current authorization and business-unit scope.
- Multi-replica fan-out, stream session revalidation, and reliable reconnect/gap-fill (deep-review F16).
- Cursor pagination, archive/delete, retention, delivery observability, and test coverage for non-admin roles.
- An explicit model for "all user plans": in-app notifications must work for every active cohort and plan tier, with entitlement hooks for future paid features rather than hard-coded role assumptions.

This plan defines the target architecture, data model, API contract, Flutter integration, security/reliability requirements, phased delivery, and acceptance criteria for an in-app notification engine that serves **all users on all plans**.

---

## 2. Current-state inventory

### 2.1 Existing assets (keep and evolve)

| Layer | Existing implementation | Notes |
|---|---|---|
| Domain | `backend/src/Magique.Domain/Entities/Notification.cs` (`Notification`, `UserDeviceToken`) | Single recipient row; type/severity/title/message/module/tab/entity/dedupe/read timestamps. |
| Persistence | `backend/src/Magique.Infrastructure/Persistence/Configurations/NotificationConfiguration.cs` | Schema `audit`; indexes on `(RecipientUserId, IsRead, CreatedAt)` and `(RecipientUserId, DedupeKey)`. |
| Engine | `backend/src/Magique.Infrastructure/Notifications/NotificationService.cs` | `NotifyRolesAsync` (primary role + primary BU scope) and `NotifyUserAsync`; persists, SSE-publishes, background-dispatches external channels. |
| Realtime | `NotificationBroadcaster.cs` (in-process `System.Threading.Channels`) + `NotificationsController.Stream` | SSE per user, 25s heartbeat; process-local fan-out. |
| Scheduler | `NotificationSchedulerService.cs` | Overdue invoices, preventive maintenance, pending staff; daily dedupe keys. |
| External | `ExternalNotificationDispatcher.cs` | SMTP/webhook/push no-op when unconfigured; fire-and-forget `Task.Run`. |
| API | `backend/src/Magique.Api/Controllers/NotificationsController.cs` | Feed, mark read, read-all, stream, device token register/unregister. Settings test endpoint in `SettingsController`. |
| App settings | `SettingsOperations.cs` (`NotificationSettingsDto`, update/test commands) + portal Settings → Alerts | Global channel switches only (SSE/email/webhook); no per-user preferences. |
| Flutter core | `packages/magique_core/lib/core/services/notification_stream_service.dart`, `ApiService` notification methods, `AppNotification` in `app_models.dart`, notification state in `AppState` | 30-item feed, 100-item in-memory cap, optimistic read updates. |
| Flutter UI | `packages/magique_ui/lib/shared/widgets/top_header_bar.dart` bell/popup; `main_shell.dart` snackbar; `ops_shell.dart` / `pos_shell.dart` toasts | Portal has bell + popup; POS/Ops have no inbox; Client Portal (`apps/magique_client/lib/client_shell.dart`) has none. |
| Tests | `backend/tests/Magique.Application.Tests/NotificationSystemTests.cs`; portal `security_hardening_test.dart` | Covers admin/staff isolation, damaged asset/low-stock dedupe, scheduler, device tokens; no multi-replica/stream revocation/broadcast/preferences/all-role matrix. |

### 2.2 Gaps and defects to resolve

1. **Incomplete audience resolution**
   - `NotifyRolesAsync` matches only `u.Role`; secondary roles (`EmployeeUser.GetAllAssignedRoles`) are ignored.
   - Business-unit matching checks only `u.BusinessUnitId`; `AdditionalBusinessUnitIdsCsv` (`GetAllBusinessUnitIds`) is ignored.
   - There is no permission-based targeting, no "all active users" broadcast, and no client-portal recipient path.
2. **No plan/tier model**
   - No subscription-plan or entitlement entity exists in the backend today. Notifications must therefore be enabled for **all active users by default**, with a resolver seam for future plan gating instead of embedding role/plan checks in event handlers.
3. **In-app feed correctness**
   - `GetMyNotificationsQuery` does not filter by current module authorization or business-unit scope; the Flutter bell hides unauthorized modules client-side, but unread count and API data still include them.
   - Feed replacement (`syncNotificationsFromApi`) can lose optimistic read state; no cursor pagination beyond `limit` (max 100); no archive/delete/filter APIs.
4. **Realtime reliability/security (F16)**
   - SSE fan-out is process-local; production can run multiple replicas, so events generated on another replica are missed.
   - Long-lived streams do not revalidate JWT expiry, account status, or `SecurityStamp` after connection.
   - No replay/`Last-Event-ID`; reconnect relies only on eventual feed refresh.
   - SSE toggle (`notifications.sse_enabled`) exists in settings but is not enforced by the service/controller.
5. **Dispatch correctness**
   - Deduplication is check-then-insert without a unique constraint, so concurrent triggers can duplicate rows.
   - External dispatch uses `Task.Run` without a durable outbox, retry policy, or failure tracking; errors are only logged.
   - No central event catalog; callers pass free-form types/strings, and deep-link tab mapping is hard-coded in Flutter (`openNotification`).
6. **User experience/coverage**
   - No per-user notification preferences (categories, quiet hours, in-app vs external channels).
   - No inbox screen/notification center with pagination, filters, archive/delete, or bulk actions.
   - POS/Ops show a transient toast only; Client Portal users receive nothing.
   - English/Swahili text is authored inside handlers; no localized template keys or payload variables.
   - Global callback `state.onRealtimeNotificationReceived` is a single mutable slot shared by shells (last writer wins).
   - No admin broadcast/compose workflow, no system announcements, no retention policy.

---

## 3. Goals, non-goals, and definitions

### 3.1 Goals

- **Single source of truth:** every notification trigger goes through one engine that resolves audience, preferences, templates, dedupe, persistence, in-app delivery, and optional external channels.
- **All users covered:** every active internal role (all 16 `UserRole` values, primary and secondary roles), every business unit/global scope, every app surface (Portal, POS, Ops), and Client Portal users (`UserType.ClientPortal`).
- **All plans enabled:** in-app delivery and security-critical alerts are available on every user plan/tier; future plan tiers may gate optional capabilities (email/webhook/push, digest frequency, retention extensions) through one entitlement resolver, never by removing the inbox.
- **Trustworthy in-app state:** unread count, read/archive/delete, deep links, and realtime updates are consistent across devices, tabs, and replica instances.
- **Productivity-first:** notifications are actionable work items, not passive messages — assigned to the right on-shift person, with one-tap actions, SLAs, escalation, handover, aggregation, and measurable response times.
- **Secure by construction:** actor/target isolation, server-side authorization/scope filtering, stream session revalidation, safe internal links, audited admin broadcasts.
- **Operable:** durable outbox, observable delivery, bounded retention, clean upgrade path from existing endpoints/rows.

### 3.2 Non-goals (initial delivery)

- Marketing/campaign automation and drip sequences.
- Rich-media chat/inbox.
- Building a native push transport (existing push gateway seam remains; FCM/APNs integration can follow).
- Redesigning unrelated finance/asset/bar workflows.
- Implementing subscription billing plans (only the entitlement seam is defined).

### 3.3 Who is "all users / all plans"?

| Cohort | Identifier today | In-app surface | Delivery target |
|---|---|---|---|
| Executive/management | `UserRole.ManagingDirector`, `ExecutiveOwner`, `DirectorOfOperations`, `SystemAdministrator`, `GroupBarManager` | Portal | Bell, inbox, banner/toast |
| Finance/accounting | `AccountantBilling`, plus users with finance permissions | Portal | Bell, inbox |
| Assets/operations | `AssetStoreKeeper`, `MainStoreManager`, `DepartmentHead`, `EmployeeRequester`, `InventoryAuditor` | Portal + Ops | Bell/inbox in Portal; banner/inbox in Ops |
| Bar/hospitality | `BarOperationsManager`, `BarSupervisor`, `BarCashier`, `FrontBarBartender`, `WaiterFloorStaff`, `KitchenChef` | Portal + POS | Bell/inbox in Portal; inbox/chip + toast in POS |
| External clients | `EmployeeUser.UserType == ClientPortal` (linked client profile) | Client Portal | App-bar bell + inbox |
| Blocked/pending/locked users | `PendingActivation`, `Deactivated`, `Locked`, `Rejected` | None | No new notifications; existing unread hidden on deactivation |
| System/guest terminals | No user login (guest QR hub, terminal sessions) | Not a notification recipient | Out of scope for user inbox |

**Plan tiers:** because no plan entity exists yet, the engine introduces `INotificationEntitlementResolver`. The default implementation returns the full in-app feature set for every active user. When plan tiers are introduced, the resolver evaluates `(user, planCode)` capability keys (e.g., `notifications.in_app`, `notifications.preferences`, `notifications.broadcast`, `notifications.email`, `notifications.retention.days`). In-app inbox and mandatory security alerts must remain `true` on every plan.

---

## 4. Target architecture

### 4.1 Component view

```mermaid
flowchart LR
    Trigger[Domain command / scheduler / admin API] --> Engine[INotificationEngine]
    Engine --> Catalog[NotificationEventCatalog<br/>type, category, severity, template, default audience]
    Catalog --> Resolver[RecipientResolver<br/>user / roles / permissions / BU / audience / plan]
    Resolver --> Prefs[PreferenceResolver<br/>org policy + user prefs + mandatory rules]
    Prefs --> Template[TemplateRenderer<br/>EN/SW + variables + safe deep link]
    Template --> Dedupe[Dedupe + Idempotency]
    Dedupe --> DB[(audit.notifications<br/>audit.notification_events<br/>audit.notification_deliveries<br/>audit.notification_preferences)]
    DB --> Outbox[NotificationOutboxProcessor]
    Outbox --> Realtime[RealtimePublisher]
    Realtime --> Backplane[(PostgreSQL NOTIFY or Redis backplane)]
    Backplane --> SSE[Replica SSE endpoints]
    SSE --> Client[Flutter NotificationController]
    DB --> Feed[Feed API: cursor, read, archive, delete, prefs]
    Feed --> Client
    Outbox --> External[External channels: SMTP / webhook / push<br/>idempotent, retried, observable]
    Worker[Scheduled worker / sweeper] --> Engine
```

### 4.2 Backend responsibilities

| Layer | Components to add/refactor | Responsibility |
|---|---|---|
| Domain | Extend `Notification`; add `NotificationEvent`, `NotificationDelivery`, `NotificationPreference`, `NotificationTemplate` (or catalog in code), `NotificationCategory`/`NotificationAudience` enums | Entities, invariants (`MarkAsRead`, `Archive`, `SoftDelete`). |
| Application | `INotificationEngine`, `NotificationEvent` record, `NotificationEventCatalog`, `INotificationRecipientResolver`, `INotificationPreferenceResolver`, `INotificationTemplateRenderer`, `INotificationRealtimePublisher`, `INotificationEntitlementResolver`; feed/preference/broadcast commands and queries | Orchestration, validation, authorization, DTOs. Keep existing `INotificationService` as a compatibility facade delegating to the engine. |
| Infrastructure | `NotificationEngine` (replaces logic in `NotificationService`), `RecipientResolver`, `PreferenceResolver`, `TemplateRenderer`, `NotificationOutboxProcessor` (hosted service), distributed realtime publisher, `NotificationSchedulerService` refactor | EF persistence, transactional outbox, backplane, retries, background processing. |
| API | Extend `NotificationsController`; add admin broadcast endpoints (or `NotificationAdminController`); extend `SettingsController` | Authenticated user endpoints + permission-gated admin endpoints. |

### 4.3 Core engine contract

`INotificationEngine.PublishAsync(NotificationEvent evt, CancellationToken ct)` accepts a **catalog event** (not free-form strings):

```
NotificationEvent (
  Type: catalog key, e.g. "ASSET_DAMAGED",
  Category: Security | Approvals | Finance | Assets | BarOps | System | Announcements,
  Severity: Info | Warning | Critical,
  Audience: explicit users | roles | permissions | business unit scope | all-active | client-portal | plan | composite,
  TemplateKey: e.g. "assets.damaged",
  Variables: locale-neutral payload values,
  TargetModule / TargetRoute / EntityId,
  DedupeKey?, ExpiresAt?, CorrelationId?, ActorUserId?,
  Mandatory: bool (security/critical cannot be opted out)
)
```

The engine executes in this order:

1. Validate event against catalog and resolve effective severity/category.
2. Resolve recipients server-side (active, not locked, role/permission/BU/plan/audience rules; dedupe user IDs).
3. Apply preferences: mandatory/security always on; optional categories checked against org defaults and user prefs; respect quiet hours only for non-critical realtime surfaces (still persist to inbox).
4. Deduplicate using a unique constraint on `(RecipientUserId, DedupeKey)` where `DedupeKey` is non-empty, plus event idempotency on `NotificationEvent.Id`.
5. Render localized title/message from template key + variables (`en`, `sw`) at read time or persist both localized values (recommended: persist `Title`/`Message` for default locale plus `TitleSw`/`MessageSw` or render on demand from `TemplateKey` + `VariablesJson`).
6. Persist notifications + event + delivery rows in **one transaction** (outbox pattern).
7. After commit, notify the realtime backplane and let the outbox processor handle external channels asynchronously.

### 4.4 Trigger migration

- Keep all current callers working by making `NotificationService.NotifyRolesAsync/NotifyUserAsync` delegate to the engine.
- Migrate call sites incrementally to catalog events: `RegisterStaffCommand`, `VerifyPinCommand`, `TerminalPinLoginCommand`, `StaffActivationCommands`, `PragmaticCheckInCommand`, `BarOperations`, `StepUpPinVerifier`, `SettingsOperations`, `NotificationSchedulerService`.
- Add new triggers (proposed): finance approval pending/decided, voucher submission, bar guest bill/service request (to assigned waiter/cashier, not all users), shift variance posted, low stock restock completed, staff activation/rejection result, security lockout/unlock, system announcement.

### 4.5 Event catalog (initial)

| Type | Category | Default audience | Default severity | Target |
|---|---|---|---|---|
| `STAFF_REGISTERED` | Approvals | MD, SystemAdministrator (+ permission `users:manage` holders) | Warning | UsersAccess / holding_queue |
| `ACCOUNT_LOCKED` | Security | MD, SystemAdministrator, BarOperationsManager (as today) | Critical | UsersAccess / locked_accounts |
| `ACCOUNT_ACTIVATED` | Security | Target user | Info | SystemHub |
| `ASSET_DAMAGED` | Assets | Scoped storekeeper/manager roles | Warning | AssetManagement / repairs |
| `ASSET_REQUEST` | Approvals | Scoped approvers | Info | AssetManagement / requisitions |
| `MAINTENANCE_DUE` | Assets | MD, AssetStoreKeeper, DepartmentHead (scoped) | Warning/Critical | AssetManagement / maintenance |
| `BAR_LOW_STOCK` | BarOps | Scoped bar managers | Warning | BarInventory / stock_alerts |
| `BAR_GUEST_REQUEST` *(new)* | BarOps | Assigned venue/station staff | Warning | BarInventory / floor |
| `INVOICE_OVERDUE` | Finance | MD, AccountantBilling (scoped) | Warning | InvoiceManagement / overdue_invoices |
| `FINANCE_APPROVAL` *(new)* | Finance/Approvals | Approver roles/permission | Info/Warning | FinanceAccounting / requests |
| `SYSTEM_ANNOUNCEMENT` *(new)* | Announcements | Admin-selected: all active / role / BU / client portal | Info | SystemHub |
| `SECURITY_POLICY_CHANGED` *(new)* | Security | MD, SystemAdministrator | Warning | Settings / policies |
| `SYSTEM_TEST_ALERT` | System | Acting admin only | Info | Settings |

Catalog metadata includes default template keys, default audience, allowed overrides, and whether a user may mute the category.

---

## 5. Data model

### 5.1 Evolve `audit.notifications`

Additive columns (existing rows remain valid):

| Column | Type | Purpose |
|---|---|---|
| `EventId` | `Guid?` | Link to `notification_events` for traceability/idempotency. |
| `Category` | `varchar(32)` | Security, Approvals, Finance, Assets, BarOps, System, Announcements. |
| `TemplateKey` | `varchar(80)?` | Localization/template lookup. |
| `VariablesJson` | `jsonb?` | Safe template variables for re-render/audit. |
| `TargetRoute` | `varchar(160)?` | Declarative deep link (`module:tab:entityId`) replacing hard-coded Flutter mapping. |
| `IsMandatory` | `bool` | Security/critical notifications that cannot be muted/deleted before read. |
| `Status` | `varchar(24)` | `Unread`, `Read`, `Acknowledged`, `InProgress`, `Resolved`, `Expired` — enables actionable work queues. |
| `AssignedToUserId` | `Guid?` | Current owner (waiter/cashier/supervisor) for actionable items. |
| `DueAt` / `SlaSeconds` | `timestamptz?` / `int?` | Acknowledge/resolve deadline used by escalation and productivity metrics. |
| `ActionsJson` | `jsonb?` | Allowed one-tap actions for this notification (catalog-derived, permission-checked server-side). |
| `ResolutionCode` / `ResolvedAt` | `varchar(40)?` / `timestamptz?` | How/when the work item was completed (for audit and KPI reporting). |
| `ExpiresAt` | `timestamptz?` | Optional expiry for ephemeral alerts. |
| `ArchivedAt` / `DeletedAt` | `timestamptz?` | Soft archive/delete; deleted hidden from feed. |
| `Priority` | `smallint` | Ordering tie-breaker for critical alerts. |

Indexes/constraints:

- Partial unique index on `(RecipientUserId, DedupeKey)` where `DedupeKey IS NOT NULL` (fixes concurrent duplicate inserts).
- Index `(RecipientUserId, DeletedAt, ArchivedAt, CreatedAt DESC)` for cursor feed.
- Index `(RecipientUserId, Category, IsRead)` for filters/summary.
- Index `(RecipientUserId, Status, DueAt)` for the "My Work / Do now" queue.
- Index `(AssignedToUserId, Status, DueAt)` for supervisor handover and escalation sweeps.
- Index `(CreatedAt)` for retention jobs.

### 5.2 New tables (schema `audit`)

| Table | Key columns | Purpose |
|---|---|---|
| `notification_events` | `Id`, `Type`, `Category`, `Severity`, `ActorUserId?`, `BusinessUnitId?`, `VariablesJson`, `DedupeKey?`, `CorrelationId?`, `CreatedAt`, `ExpiresAt?` | One row per logical trigger; idempotency and audit trace. |
| `notification_deliveries` | `Id`, `NotificationId`, `Channel` (`in_app`, `sse`, `email`, `webhook`, `push`), `Status` (`pending`, `sent`, `failed`, `skipped`, `dead_letter`), `Attempts`, `LastError?`, `NextAttemptAt?`, `DeliveredAt?` | Outbox/observability per recipient/channel; retries/backoff. |
| `notification_actions` | `Id`, `NotificationId`, `ActionType`, `LabelKey`, `State`, `RequiredPermission?`, `Endpoint`, `PayloadJson?`, `CompletedByUserId?`, `CompletedAt?` | One-tap actions (`ACKNOWLEDGE`, `CLAIM`, `OPEN_TABLE`, `CREATE_RESTOCK`, `OPEN_PAYMENT`, `ASSIGN_INVESTIGATION`, etc.) with server-side permission and audit. |
| `notification_preferences` | `UserId`, `Category`, `InAppEnabled`, `EmailEnabled`, `PushEnabled`, `MutedUntil?`, `UpdatedAt` (PK `UserId, Category`) | Per-user category preferences; absent row = org/default. |
| `notification_templates` (optional DB-backed) | `Key`, `Locale`, `Subject`, `Body`, `UpdatedAt` | Runtime-editable localization; can start as code constants + defaults. |

### 5.3 Retention and cleanup

- Default retention: active feed 180 days (configurable via `notifications.retention_days`); read items 90 days; critical/security audit-linked events retained per audit policy.
- Nightly cleanup job deletes/archive-anonymizes expired rows in batches; delivery rows pruned after 30 days.
- User deactivation: no new notifications; unread/feed hidden from API. Hard delete cascades via existing FK.

---

## 6. Targeting, authorization, and plan entitlements

### 6.1 Recipient resolution rules

- Use `GetAllAssignedRoles()` (primary + secondary roles), not only `Role`.
- Use `GetAllBusinessUnitIds()` plus `Scope == Global` for business-unit matching; additional BUs are first-class.
- Only `AccountStatus.Active && !IsLocked`, except security lockout alerts targeted to admins.
- Permission-based audiences use `RolePermissionMatrix.GetPermissions` / `HasPermission`; never duplicate role lists in trigger code.
- Client portal recipients: audience `ClientPortalScoped(clientProfileId)` resolves to the linked active `UserType.ClientPortal` user(s); never send internal module links to client users. Client deep links use client routes (e.g., `client:invoices:overdue`).
- Broadcast audience `AllActiveInternal` excludes `ClientPortal` users by default; `AllActive` is explicit and audited. Broadcast preview returns resolved recipient count before send.
- User-supplied recipient IDs are allowed only on admin broadcast/test endpoints with permission checks; normal triggers derive targets server-side.

### 6.2 Server-side feed authorization

`GetMyNotificationsQuery` must:

- Load actor's current role permissions / authorized modules and business-unit scope.
- Filter out notifications whose `TargetModule` is not authorized or whose `BusinessUnitId` is outside actor scope (unless `Global`), and hide soft-deleted/expired rows.
- Compute `UnreadCount` from the filtered set; return per-category counts for inbox tabs.
- Keep strict `RecipientUserId == actorId` predicate (existing read-isolation test remains).

### 6.3 All-user-plan behavior

| Capability | All plans (default today) | Future gated tiers (optional) |
|---|---|---|
| In-app feed, read state, unread badge, SSE live updates | Enabled for every active user | Never gated |
| Security/critical mandatory alerts | Always on, cannot mute | Never gated |
| Per-user optional category preferences | Enabled | May be read-only on entry tier |
| Admin broadcast/announcements | Enabled for `settings:notifications-manage` holders | Never gated for in-app; audience limits may vary |
| External channels (email/webhook/push) | Enabled when org config + user consent exist | May be gated by plan |
| Retention extension / digest analytics | Default retention applies | May be gated by plan |

`INotificationEntitlementResolver.IsEnabledAsync(userId, capability, ct)` is called by the engine/preferences API. Default implementation returns `true` for all in-app capabilities. Security alert delivery bypasses all plan/entitlement checks.

---

## 7. API contract

### 7.1 User endpoints (authenticated, actor-derived)

Base: `/api/v1/notifications`

| Method & path | Purpose | Notes |
|---|---|---|
| `GET /` | Cursor-paginated feed | Params: `cursor`, `limit` (default 30, max 50), `unreadOnly`, `category`, `includeArchived`. Response: `unreadCount`, `categoryCounts`, `items`, `nextCursor`. Backward compatible with existing `unreadOnly`/`limit` clients. |
| `GET /summary` | Lightweight badge/counts | `unreadCount`, `categoryCounts`, `latestCreatedAt`; used on app resume/poll fallback. |
| `POST /{id}/read` | Mark one read | Actor-owned only; idempotent. |
| `POST /read-all` | Mark all visible read | Optional `category` filter. |
| `POST /{id}/acknowledge` | Acknowledge actionable item | Stops SLA escalation; records actor/time. |
| `POST /{id}/claim` / `POST /{id}/assign` | Take ownership / supervisor reassignment | Permission-checked; emits realtime assignment update. |
| `POST /{id}/resolve` | Complete work item | Body: `resolutionCode`, optional note; validates allowed action and closes linked action rows. |
| `POST /{id}/snooze` | Defer non-critical work | Body: `until`; critical/security items reject snooze. |
| `POST /{id}/actions/{actionType}` | Execute catalog action | Server validates permission, runs the action handler, returns result + updated state. |
| `POST /{id}/archive` / `POST /{id}/unarchive` | Archive state | New; hidden from default feed. |
| `DELETE /{id}` | Soft delete | Mandatory unread security alerts cannot be deleted until read (or return 409). |
| `GET /preferences` | Get org defaults + user overrides + entitlements | Includes `lockedCategories` for mandatory ones. |
| `PUT /preferences` | Update category/channel preferences | Validates allowed categories; ignores attempts to mute mandatory. |
| `GET /stream` | SSE stream | Supports `Last-Event-ID` header/query, sends `id:`, `event: notification`, `event: sync`, heartbeats; revalidates session. |
| `POST /devices`, `DELETE /devices/{token}` | Existing device registry | Keep; audit token ownership (already user-scoped on delete). |

### 7.2 Admin endpoints (permission-gated)

| Method & path | Permission | Purpose |
|---|---|---|
| `POST /api/v1/notifications/broadcast` | `settings:notifications-manage` | Create announcement/broadcast; body: title/message or template key + variables, category, severity, audience (`AllActiveInternal`, `Roles`, `BusinessUnits`, `ClientPortal`, `Users`), target route, scheduleAt?, expiresAt?, dedupeKey?, requiresStepUpPin + pin. Returns event ID, resolved count, status. |
| `GET /api/v1/notifications/broadcast/{eventId}` | `settings:notifications-manage` | Delivery summary by channel/status. |
| `POST /api/v1/notifications/broadcast/{eventId}/cancel` | `settings:notifications-manage` | Cancel scheduled broadcast. |
| `GET /api/v1/notifications/admin/templates` / `PUT /{key}` | `settings:notifications-manage` | Optional template overrides/localization. |
| `GET /api/v1/notifications/admin/dead-letters` / `POST /{id}/retry` | `settings:notifications-manage` | Ops recovery for failed external deliveries. |

Admin broadcast of Critical severity or org-wide audience requires Step-Up PIN verification (reuse `IPinVerifier`/`IStepUpPinVerifier`) and writes a `SecurityAuditLog` entry. Rate-limit broadcasts and forbid empty/duplicate active broadcasts.

### 7.3 SSE and multi-replica delivery

- **Transport:** PostgreSQL `LISTEN/NOTIFY` (payload: notification ID + recipient ID; subscriber loads/receives DTO) is the lowest-infrastructure option; Redis Pub/Sub can be added behind the same `INotificationRealtimePublisher` if scale requires.
- **Fallback:** if backplane is unavailable/single-instance dev, current in-process channel behavior remains; feed API remains authoritative.
- **Reconnect/gap-fill:** client stores last seen notification `createdAt`/ID (or `Last-Event-ID`); on reconnect it calls `GET /summary` + feed cursor sync before resuming stream to avoid missed items. SSE events include stable `id:`.
- **Session revalidation:** each stream loop periodically (e.g., every 30–60s and before sending) checks token expiry, user status, `SecurityStamp`, and `notifications.sse_enabled`. On failure/revision, emit `event: revoke` and close; client refreshes token or logs out. Never rely on request-start authorization alone.
- **Scheduler:** move `NotificationSchedulerService` to an independently runnable worker (or ensure exactly one active scheduler instance via leader lock/DB advisory lock) so scale-to-zero/multi-replica does not duplicate sweeps; safeguard all sweeps with dedupe keys.

---

## 8. Flutter architecture and UI

### 8.1 Shared core (`packages/magique_core`)

- Introduce `NotificationController`/`NotificationRepository` (ChangeNotifier) decoupled from the 3,000-line `AppState`:
  - Holds feed pages, cursor, `unreadCount`, `categoryCounts`, connection state, preferences.
  - Streams via `NotificationStreamService` with `Last-Event-ID`/gap-fill and exponential backoff + jitter; pauses when app backgrounded; resumes and syncs on foreground.
  - Optimistic read/archive/delete with rollback on API failure; dedupe incoming realtime items by ID.
  - Replaces single `onRealtimeNotificationReceived` callback slot with a broadcast `Stream<AppNotification>` or listener list so multiple widgets (shell, bell, toast) can subscribe without overwriting each other.
- Extend `AppNotification` with `category`, `isMandatory`, `archived`, `actionRoute`, `templateKey` while tolerating legacy JSON.
- Add API methods: cursor feed, summary, archive/delete, preferences get/update, broadcast admin, SSE `Last-Event-ID`.
- Local persistence (shared preferences/local cache) for last synced feed/summary so app launch shows cached badge quickly; clear on logout (existing behavior).

### 8.2 Shared widgets (`packages/magique_ui`)

| Widget | Purpose |
|---|---|
| `NotificationBell` | Badge + popup preview (existing `TopHeaderBar` behavior extracted). Shows unread count, category tabs/filters, "mark all", "view all", "preferences", connection indicator. Handles empty/loading/error/offline states. |
| `NotificationCenterScreen` / panel | Full inbox with cursor pagination, category filters (All, Approvals, Finance, Assets, Bar, Security, Announcements), read/unread, archive, delete, bulk mark-read. Adds **My Work** tab (`Do now`, `Today`, `FYI`) with assigned owner, SLA countdown, acknowledge/claim/resolve/assign actions, and shift-handover grouping. Responsive: side panel on desktop, full screen on mobile. |
| `NotificationPreferencesSheet` | Per-category in-app/email/push toggles, quiet hours, locked mandatory categories, plan-gated capability notes. |
| `NotificationToast/Banner` | Unified severity-styled in-app alert with **primary action** (e.g., `Open table`, `Acknowledge`, `Create restock`) and secondary `View`; critical alerts persistent until dismissed/opened; dedupe against already-seen ID. |
| `MyWorkQueueWidget` | Compact "Do now" strip for POS/Ops: count of open assigned items, oldest SLA, one-tap acknowledge/claim; prevents the bell from becoming a passive log. |
| `BroadcastComposerDialog` | Admin compose: title/message (EN/SW), audience picker with resolved count preview, severity, schedule/expiry, test-send, step-up PIN for critical/org-wide. |

Deep links use a shared `NotificationRouteResolver`:
- Map `targetModule`/`targetTab`/`route` to existing `AppState.navigateToModule` / sub-screen indexes, with registry so new tabs don't require editing `openNotification` switch chains.
- Unauthorized target: mark read and show non-intrusive "no longer available" message instead of navigating.
- Client portal routes map to client tabs (`invoices`, `statement`, `profile`) — no internal `AppModule` navigation.

### 8.3 Per-app rollout

| App | Integration |
|---|---|
| `apps/magique_portal` | Replace bell inside `TopHeaderBar` with shared `NotificationBell`; open `NotificationCenterScreen` via side panel route; wire toast/banner for critical; add Settings → Alerts for admin channels + broadcast history; add "Notifications" entry in user profile menu for preferences. |
| `apps/magique_pos` | Add app-bar bell + unread badge; inbox as bottom sheet/full-screen (touch-friendly 48px targets); toast/banner for live events; filter to BarOps/Inventory/System categories; respect terminal idle lock (do not show sensitive previews on locked terminal). |
| `apps/magique_ops` | Add app-bar bell + unread badge; inbox screen/panel; live toast; offline outbox unaffected; queue notification reads for retry when offline if needed (or keep local optimistic state + sync on reconnect). |
| `apps/magique_client` | Extend `ClientPortalSlice` (or shared controller) + API endpoints for client notifications; bell + inbox in `ClientShell` app bar; only client-safe categories/routes (invoice issued, payment received, statement ready, account/portal announcement); no internal user/module data. |
| Guest QR hub / terminals | Not recipients; guest service events create notifications for staff recipients. No guest inbox. |

### 8.4 Localization & accessibility

- Add EN/SW template keys in `magique_core` localization (`AppStrings`/l10n) for titles/messages, category labels, preference labels, empty states, time-relative strings.
- Server templates support `en` and `sw`; client displays according to current language, falling back to persisted title/message.
- Semantic labels for bell badge, unread state, severity; keyboard focus order; popup/panel dismiss behavior; text scaling; contrast in light/dark themes.

---

## 9. Reliability, security, and operations

### 9.1 Reliability

- Transactional outbox: notification rows + deliveries written with trigger's `SaveChangesAsync` when possible; for independent background jobs, event row commits before dispatch. Outbox processor claims pending deliveries with `FOR UPDATE SKIP LOCKED`, retries with capped exponential backoff, dead-letters after max attempts.
- Idempotency: unique dedupe index + event ID; replayed sweeps/retries cannot create duplicates.
- Broadcast fan-out: insert in batches (e.g., 500–1000 rows), stream notifications to backplane in chunks; avoid loading all users' device tokens at once. Track progress on event row.
- Bounded resources: SSE channel capacity per connection; slow/disconnected clients dropped with reconnect+feed sync; max connections per user configurable.
- Timeouts/cancellation: propagate request cancellation where safe; background dispatch uses scoped services, never `Task.Run` capturing request-scoped DbContext.

### 9.2 Security

- Actor identity strictly from JWT claims; reject empty/mismatched IDs.
- Feed/summary/mark/archive/delete always scoped to `RecipientUserId == actorId` plus server-side module/BU authorization filter.
- Broadcast requires `settings:notifications-manage`; critical/org-wide requires Step-Up PIN and audit log with actor, audience, counts, event ID.
- Template variables HTML/JSON-sanitized; client renders plain text (no WebView/HTML injection); deep links restricted to allowlisted internal routes.
- No secrets/tokens/PINs/passwords in notification payloads or logs; audit existing callers to ensure messages don't leak sensitive values.
- Rate limits: per-user read/archive endpoints, admin broadcast endpoint, SSE connections; abuse detection logged.
- Stream validates session/security stamp/account status continuously; revoke event closes stream; settings `notifications.sse_enabled` enforced.
- Retention/cleanup honors data-protection policy; deletion/archival available to user; security audit trail retained separately.

### 9.3 Observability

- Metrics: events created, notifications persisted, recipients resolved by cohort, deduped count, SSE active connections, SSE reconnects/revocations, outbox pending/failed/dead-letter, dispatch latency p95, feed query latency, broadcast fan-out progress.
- Structured logs with event ID/correlation ID (no PII beyond user ID).
- Health/readiness: notification outbox lag and backplane status exposed to `/health/ready` or health endpoint.
- Admin diagnostics: delivery status per broadcast/event, dead-letter retry UI/endpoint.

### 9.4 Configuration

Extend `appsettings`/settings keys (org settings table, global scope):

- `notifications.sse_enabled`
- `notifications.retention_days` (default 180)
- `notifications.outbox_batch_size`, `notifications.max_attempts`
- `notifications.broadcast_max_recipients` (safety guard)
- Existing SMTP/webhook/push keys remain under `Notifications:*`; move runtime toggles to `SystemSettings` where already established, with env/config fallback.

---

## 10. Phased implementation plan

> Effort is indicative for one backend + one Flutter engineer; refine during estimation. Each phase ends with passing builds/tests and no breaking change to existing notification endpoints.

### Phase 0 — Contracts, catalog, and baseline tests (1–2 days)

**Deliverables**
- Freeze this plan, event catalog v1, DTO/API contract, error/status conventions.
- Add baseline tests for current behavior (feed isolation, SSE publish, scheduler dedupe) before refactor; identify `NotificationService` call sites.
- Decide backplane choice (recommend PostgreSQL `LISTEN/NOTIFY` first; Redis adapter seam) and retention defaults.

**Acceptance**
- Reviewed API contract and event catalog; tests green on current code.

### Phase 1 — Domain/persistence and core engine (4–6 days)

**Deliverables**
- Migration: additive `notifications` columns, partial unique dedupe index, new tables (`notification_events`, `notification_deliveries`, `notification_preferences`); update `MagiqueDbContext`/snapshot/provider.
- `NotificationEventCatalog`, `NotificationEngine`, recipient resolver (secondary roles, additional BUs, permissions, client portal, all-active, plan entitlement seam), template renderer (EN/SW), preference resolver, dedupe/idempotent insert.
- Refactor `NotificationService` into compatibility facade; migrate existing call sites to catalog events.
- Permission-scoped feed filtering (`GetMyNotifications` hides unauthorized/out-of-scope/expired/deleted; counts match visible items).
- Audit/admin broadcast command with audience preview, validation, step-up for critical/org-wide, rate limit; background outbox processor with retries.
- Add scheduled broadcast/expiry handling; ensure scheduler single-writer/leader-safe.

**Acceptance**
- Backend tests cover: every `UserRole` recipient resolution, secondary role and additional BU matching, client-portal audience, all-active broadcast excludes deactivated/locked/client users by default, mandatory security cannot be muted, concurrent dedupe creates one row, feed authorization filtering, broadcast permission/step-up/audit, outbox retry/dead-letter.
- Existing `NotificationSystemTests` still pass (existing DTO fields preserved or mapped).

### Phase 2 — API and realtime hardening (3–5 days)

**Deliverables**
- Feed cursor pagination/filters/summary/archive/delete/preferences endpoints; admin broadcast status/cancel/templates/dead-letter endpoints.
- Distributed realtime publisher (Postgres `LISTEN/NOTIFY` or Redis) + SSE `Last-Event-ID`, chunked fan-out, heartbeat, `revoke` event.
- Stream session revalidation (token expiry, account status, SecurityStamp, SSE toggle); backplane unavailable fallback; scheduler worker/leader lock.
- Integration tests with two API instances (or simulated backplanes) verifying cross-replica delivery and unauthorized stream closure.

**Acceptance**
- SSE reconnect/dedup/gap-fill test; revoked/locked/expired session stream terminates; cross-replica event reaches subscriber; feature flag can disable v2 and fall back safely.
- Load smoke test: 1,000-recipient broadcast completes within target (e.g., <10s persistence, no request-blocking) and feed latency remains acceptable.

### Phase 3 — Shared Flutter core + Portal UI (4–6 days)

**Deliverables**
- `magique_core`: `NotificationController`/repository, extended `AppNotification`, stream reconnect/gap-fill, preferences/archive/delete APIs, broadcast admin APIs, local cache, logout cleanup, listener list/stream replacing single callback.
- `magique_ui`: `NotificationBell`, `NotificationCenterScreen`/panel, `NotificationPreferencesSheet`, unified toast/banner, route resolver, localized strings EN/SW.
- Portal integration: header bell/popup replaced with shared widgets, inbox panel, settings → preferences + admin broadcast composer/history, live updates not overwriting between widgets.
- Widget/unit tests for pagination, optimistic updates, reconnect, deep links, authorization-hidden tabs, mandatory preference lock, EN/SW.

**Acceptance**
- Portal bell/inbox/preferences/broadcast work end-to-end against API; existing portal notification tests updated and passing; no duplicate toasts; unread badge consistent after reconnect/read-all.

### Phase 4 — POS, Ops, and Client Portal rollout (4–6 days)

**Deliverables**
- POS shell: bell/unread badge + touch-friendly inbox sheet + live alerts; terminal lock-safe previews; bar category filter.
- Ops shell: bell/unread badge + inbox + live alerts; offline-safe read sync; no impact on offline queue.
- Client portal: backend client-scoped notification queries/preferences (reuse engine with `ClientPortalScoped` audience; authorize by client profile, not internal permissions); `ClientShell` bell/inbox; client-safe categories/routes and EN/SW.
- Role/cohort acceptance matrix tests across all apps.

**Acceptance**
- A notification targeted to each cohort can be created, persisted, streamed/received, read, archived, and deep-linked in the appropriate app(s); cross-cohort/cross-BU/cross-client data never appears. Client portal cannot access internal notification IDs/routes.

### Phase 5 — External channels, retention, and operations polish (3–5 days)

**Deliverables**
- Move SMTP/webhook/push dispatch to outbox deliveries with per-user channel preferences/consent, template rendering, retries/backoff/dead-letter, delivery status metrics.
- Retention cleanup job + configurable policies; expired/deleted handling; broadcast delivery status UI.
- Observability dashboards/logs/health; rate limits; admin dead-letter retry UI.
- Plan entitlement resolver wiring (default allow-all) + documented capability matrix.

**Acceptance**
- External channel failures don't affect in-app persistence/delivery; retries observable and configurable; retention job dry-run/verified; health endpoint reports outbox/backplane status.

### Phase 6 — Rollout, documentation, and hardening (2–3 days)

**Deliverables**
- Feature flag rollout (`Notifications:EngineV2`), staged enablement (staging → production), migration verification against PostgreSQL, rollback procedure (v1 service facade remains).
- Update docs `02`, `03`, `04`, `06`, `09` and runbooks; security review against F16 and F04/F05 patterns; final load/soak test.
- Post-launch metrics review and catalog expansion backlog.

**Acceptance**
- Clean install + upgrade migration succeeds in CI/staging; flag can toggle v1/v2; documented runbook for dead-letters, broadcast incidents, retention, and stream revocation.

---

## 11. Testing strategy

### 11.1 Backend automated tests

- **Unit:** catalog validation, template rendering EN/SW + variable escaping, preference resolution, audience rules, entitlement default-allow.
- **Integration (prefer PostgreSQL Testcontainer/real Postgres for partial indexes/JSONB/LISTEN):**
  - Recipient matrix across all 16 roles, secondary roles, global vs BU vs additional BUs, client portal linked users, active/locked/deactivated/pending.
  - Concurrent `NotifyRolesAsync`/duplicate triggers → single notification due to unique dedupe index.
  - Feed cursor pagination ordering/stability, category filters, read/archive/delete isolation, unread/category counts match authorized visible rows.
  - Broadcast permissions, step-up PIN, audit entry, audience preview, cancellation, scheduling, large fan-out batching.
  - SSE stream revalidation (expired JWT, changed SecurityStamp, locked/deactivated, SSE disabled), `Last-Event-ID` replay/gap-fill, cross-replica delivery, backplane failure fallback.
  - Outbox retry/backoff/dead-letter and idempotency.
- **API-level HTTP tests:** status codes/validation, no cross-user ID access, client portal scoping, rate limits.

### 11.2 Flutter tests

- Unit: `NotificationController` state (optimistic read/archive/delete rollback, dedupe realtime ID, reconnect + sync gap-fill, logout clear, category counts).
- Widget: bell badge and popup, inbox pagination/filters/actions, preferences mandatory locks and plan notes, toast action/deep link, EN/SW labels, responsive layouts, POS touch targets/terminal lock, Client Portal rendering.
- Existing suites: update `security_hardening_test.dart` and add tests in `magique_core`, `magique_ui`, `magique_portal`, `magique_pos`, `magique_ops`, `magique_client`.

### 11.3 Manual/staging acceptance

- Verify each app with at least one representative account per cohort; confirm live update within target latency across two API replicas; verify stream closes on PIN/password/account revocation; verify no notification data leaks across BUs/clients; check Swahili/English; check offline/reconnect behavior in Ops/POS.

---

## 12. Migration, compatibility, and rollback

- **Database:** additive migration only; existing `audit.notifications` rows backfilled with `Category = derived from Type` (or `System`), `TargetRoute` derived from existing `TargetModule`/`TargetTab`, `IsMandatory = (Severity == Critical)`; existing `DedupeKey` rows checked for duplicates before creating unique index (clean duplicates first).
- **API compatibility:** existing endpoints/paths/fields stay; new fields additive; existing Flutter clients continue to work during rollout. `GetMyNotifications` response remains `{ unreadCount, items }` plus optional fields (`categoryCounts`, `nextCursor`).
- **Dual-run:** `NotificationService` facade routes through v2 by default or v1 behind flag; switch after staging validation.
- **Rollback:** disable `Notifications:EngineV2` (fall back to v1 writer/feed); v2 tables/columns remain inert (no destructive down migration required immediately); stop outbox processor if needed; existing rows still readable by v1.
- **Data protection:** retention job must start in dry-run/report mode before deletion enabled.

---

## 13. Risks and mitigations

| Risk | Impact | Mitigation |
|---|---|---|
| Multi-replica backplane unavailable / misconfigured | Missed live updates | Keep persisted feed authoritative; reconnect → summary/feed sync; health check + alert; in-process fallback. |
| Broadcast to all users causes load spike | Slow API/DB, lock contention | Async event + batched inserts, separate worker, batch size/rate limits, fan-out progress, load test before enabling. |
| Stream authorization regression (F16) | Revoked user keeps receiving data | Periodic session revalidation + `revoke` event; integration tests for all revocation paths. |
| Notification leakage across BU/client | Compliance/security incident | Server-side scope/module filter; client portal scoped endpoints; negative tests; no client-supplied recipient IDs. |
| Duplicate notifications under concurrency/retries | User trust | Unique dedupe index + event idempotency + outbox claim semantics. |
| Template/injection or unsafe deep links | Security | Plain-text rendering, variable escaping, route allowlist, no secrets in payloads. |
| Plan gating accidentally hides core alerts | Safety/operational risk | Mandatory/security bypass entitlements; default resolver allow-all; tests assert all roles/plans receive security alerts. |
| Scope creep into full omnichannel platform | Delay | Phase in-app first; external channels/outbox in Phase 5 behind existing interfaces; non-goals explicit. |
| Existing Flutter test baseline instability (F14) | Regressions masked | Add focused tests per package; run all seven members in CI; avoid relying on global mutable state. |

---

## 14. Open decisions

1. **Backplane:** PostgreSQL `LISTEN/NOTIFY` (lowest ops) vs Redis Pub/Sub (higher throughput, extra infrastructure). Recommendation: start with Postgres notify + adapter interface.
2. **Template storage:** code-defined catalog + localization files first vs DB-editable templates from day one. Recommendation: code/catalog defaults with optional DB override table later.
3. **Client portal scope:** include client notifications in this program (recommended) or defer to a separate client engagement module.
4. **Retention durations:** confirm legal/operational retention for finance/security notifications (proposed defaults in §5.3).
5. **Future plan mapping:** define actual plan codes/capability matrix when subscription plans are implemented; until then entitlement resolver returns full in-app access.
6. **Critical alert behavior:** confirm whether unread critical security notifications can ever be deleted/archived (proposed: read required first, archive allowed after read).

---

## 15. Definition of done

- [ ] One engine (`INotificationEngine`) handles all triggers; no direct notification inserts outside the engine.
- [ ] Every active user cohort/role/app (Portal, POS, Ops, Client Portal) has an in-app bell/inbox and receives authorized notifications in EN/SW.
- [ ] All-user broadcast works with permission + step-up + audit + preview + delivery status.
- [ ] Feed is server-authoritative, cursor-paginated, module/BU/client-scoped, with read/archive/delete/preferences.
- [ ] Realtime delivery works across replicas, revalidates sessions, and reconnects without gaps/duplicates.
- [ ] Dedupe/idempotency, transactional outbox, retries/dead-letter, retention, and health metrics are implemented and tested.
- [ ] In-app notifications are enabled on every plan; future plan capability checks cannot block in-app or mandatory security alerts.
- [ ] Existing notification endpoints/tests remain compatible; new backend/Flutter test suites pass; staging acceptance matrix completed.

---

## Appendix A — Bar module worked example (concrete)

This appendix shows how the engine behaves in the bar/hospitality module for real events that already exist in the code, plus the two missing high-value events (guest service ping and shift/cash alerts).

### A.1 Current behavior vs target behavior

| Bar event | Current implementation | Target behavior |
|---|---|---|
| Low front-bar stock after recipe dispense | `BarOperations.cs:552-573` calls `NotifyRolesAsync` for MD, BarOperationsManager, MainStoreManager; primary role/BU only; daily dedupe; no BarSupervisor/auditor; no user preference. | Catalog event `BAR_LOW_STOCK`; resolves all assigned roles + secondary roles + additional BUs; notifies scoped managers/supervisors/auditors; optional category preference; daily dedupe per product/BU; POS + Portal inbox. |
| Guest taps “Call Waiter” / “Request Bill” | `BarGuestAndOffersOperations.cs:699-737` and `BarSetupCommands.cs:399-428` only set `WaiterCallRequested`/`BillRequested` and `ServiceRequestedAtUtc`. POS polls the snapshot and shows a chip; no notification, no push, no escalation. | New `BAR_GUEST_CALL` / `BAR_BILL_REQUEST` events; notify assigned waiter (from active order) or on-shift supervisor if unassigned; live SSE to POS; inbox row; deep link to table; auto-archive on clear; escalate if unacknowledged. |
| Cash handover discrepancy | `BarCounterRules.cs:159-198` inserts `Notification` rows directly with `db.Notifications.Add`, bypassing `NotificationService`/SSE; only primary `BarSupervisor`/`BarOperationsManager`; no dedupe/outbox/preferences. | New `BAR_CASH_DISCREPANCY` critical event through the engine; scoped supervisors/managers (+ MD/auditor by threshold); realtime SSE; mandatory unread; audit + delivery tracking; dedupe per custody batch. |
| Blind shift variance / overnight shortage | Variance is calculated in `BarHospitalityOperations.cs` and audited, but no notification is emitted. | New `BAR_SHIFT_VARIANCE` event when shortage exceeds tolerance; critical severity; notify manager, auditor, MD; deep link to shift/variance; dedupe per shift. |
| Bar announcement to all bar staff | Not supported; no broadcast/inbox in POS. | Admin broadcast to all active bar roles across BUs, all plans; EN/SW rendered; POS bell/inbox + Portal bell; delivery summary. |

### A.2 End-to-end example: guest calls a waiter from the QR hub

**Scenario:** Guest at table `T-12` in Magique Lounge taps **“Call Waiter”** in the guest QR hub. Waiter `Amina` (`WaiterFloorStaff`, BU Lounge) owns the open tab. Bar supervisor `Rehema` is on shift.

```mermaid
sequenceDiagram
    participant G as Guest QR Hub
    participant API as GuestBarController / SubmitGuestServicePing
    participant DB as PostgreSQL
    participant E as NotificationEngine
    participant R as RecipientResolver
    participant P as PreferenceResolver
    participant B as Realtime Backplane
    participant POS as Amina's POS
    participant WEB as Rehema's Portal

    G->>API: POST service ping (CallWaiter, qrToken)
    API->>DB: set table.WaiterCallRequested=true, ServiceRequestedAtUtc=now
    API->>E: Publish BAR_GUEST_CALL (tableId, requestAtUtc, BU, orderId)
    E->>R: resolve recipients
    R-->>E: assigned waiter Amina + supervisor Rehema (fallback/oversight)
    E->>P: check BarOps preferences + shift/quiet rules
    P-->>E: in-app enabled for both; toast allowed for Amina
    E->>DB: insert notification rows + event + delivery(outbox)
    E->>B: publish notification IDs for Amina and Rehema
    B-->>POS: SSE event: notification
    B-->>WEB: SSE event: notification
    POS-->>POS: bell badge + toast "T-12 is calling" + table chip
    WEB-->>WEB: bell badge + inbox item
    Note over POS: Amina opens table, marks read
    POS->>API: clear table status (AcknowledgeCalls)
    API->>E: resolve/archive BAR_GUEST_CALL for requestAtUtc
    E->>DB: archive linked notifications
```

**Event contract (illustrative):**

```json
{
  "type": "BAR_GUEST_CALL",
  "category": "BarOps",
  "severity": "Warning",
  "businessUnitId": "bu-lounge",
  "audience": {
    "assignedWaiterOfOrder": "order-20261218-0042",
    "fallbackRoles": ["BarSupervisor", "BarOperationsManager"]
  },
  "templateKey": "bar.guest_call",
  "variables": {
    "tableLabel": "T-12",
    "zoneName": "Lounge",
    "requestedAtUtc": "2026-12-18T18:42:10Z"
  },
  "targetModule": "BarInventory",
  "targetRoute": "bar:floor:T-12",
  "entityId": "order-20261218-0042",
  "dedupeKey": "BAR_GUEST_CALL:table-T12:2026-12-18T18:42:10Z",
  "mandatory": true
}
```

**Resulting notification rows (one per recipient):**

| Recipient | Title (EN) | Message (EN) | Target | Mandatory | Dedupe |
|---|---|---|---|---|---|
| Amina (waiter) | `T-12 is calling` | `Guest at T-12 requested service. Open the table to acknowledge.` | `bar:floor:T-12` | Yes | `BAR_GUEST_CALL:table-T12:2026-12-18T18:42:10Z` |
| Rehema (supervisor) | `T-12 needs service` | `Waiter Amina has not acknowledged the call yet.` | `bar:floor:T-12` | Yes | `BAR_GUEST_CALL:table-T12:2026-12-18T18:42:10Z` |

**Swahili rendering (same rows, `sw`):**

| Title (SW) | Message (SW) |
|---|---|
| `T-12 inaita` | `Mgeni wa T-12 ameomba huduma. Fungua meza kuthibitisha.` |
| `T-12 inahitaji huduma` | `Mhudumu Amina hajathibitisha wito bado.` |

**Escalation rule:** if the assigned waiter has not marked it read/acknowledged within 3 minutes, the scheduler publishes `BAR_GUEST_CALL_ESCALATED` to the on-shift `BarSupervisor`/`BarOperationsManager` (dedupe per request). After 8 minutes, escalate to `BarOperationsManager` as `Critical`. The original table flag remains the source of truth; notifications mirror it.

**Clearing:** when the waiter acknowledges the call (`clearBarTableStatus` with `AcknowledgeCalls`) or the table is paid/closed, the engine marks the related notification read and archives it for all recipients. A new guest call gets a new `requestAtUtc`, so the dedupe key does not block future calls.

### A.3 Recipient matrix for bar events

| Event | Waiter | Bartender | Cashier | Bar Supervisor | Bar Ops Manager | Main Store Manager | Inventory Auditor | MD | Client Portal |
|---|---|---|---|---|---|---|---|---|---|
| `BAR_GUEST_CALL` / `BAR_BILL_REQUEST` | Assigned waiter only | — | Bill requests for their station/zone | Fallback + escalation | Escalation | — | — | — | — |
| `BAR_LOW_STOCK` | — | Optional stock notice for own station | — | Yes (scoped) | Yes | Yes | Yes (oversight) | Yes (summary) | — |
| `BAR_CASH_DISCREPANCY` | — | — | Yes if batch owner | Yes (critical) | Yes (critical) | — | Yes (critical) | Yes if threshold exceeded | — |
| `BAR_SHIFT_VARIANCE` | — | — | — | Yes | Yes | — | Yes | Yes if above threshold | — |
| `BAR_ANNOUNCEMENT` | Yes | Yes | Yes | Yes | Yes | Yes if selected | Yes if selected | Yes if selected | Only if client-safe announcement explicitly targets clients |

Rules:

- **Assigned waiter** is resolved from the active `BarOrder.WaiterUserId`; if no order/waiter exists, fall back to on-shift supervisor/cashier for that BU.
- **Secondary roles** count: a user whose primary role is `BarCashier` but secondary role is `BarSupervisor` receives supervisor-level bar alerts.
- **Additional BUs** count: a group supervisor with `AdditionalBusinessUnitIdsCsv` receives alerts for every assigned BU, not only the primary BU.
- **Client Portal** users never receive internal bar operations notifications. A client-safe “your bill is ready” notification uses a separate `CLIENT_BILL_READY` event and client route.
- **All plans:** every active bar role receives in-app notifications regardless of plan. Plan gating may affect email/push/digest only; it cannot hide the in-app inbox or critical cash/variance alerts.

### A.4 Example: low stock during service

**Trigger:** bartender dispenses the last two bottles of Absolut Vodka 750ml; `FrontBarUnits` (2) ≤ `MinReorderPoint` (5).

**Engine call (replaces the current `NotifyRolesAsync` block in `BarOperations.cs`):**

```
Publish BAR_LOW_STOCK
  category: BarOps
  severity: Warning
  businessUnitId: lounge BU
  audience: roles [BarOperationsManager, BarSupervisor, MainStoreManager, InventoryAuditor]
            + permission [bar:read] with BU scope
            + MD summary (global)
  template: bar.low_stock
  variables: productName, frontBarUnits, reorderPoint, unit
  targetRoute: bar:stock_alerts:<productId>
  dedupeKey: BAR_LOW_STOCK:<productId>:<businessUnitId>:<yyyy-MM-dd>
```

**What each user sees:**

| User | Surface | What they see |
|---|---|---|
| Bar supervisor | POS bell + inbox | `Low Front Bar stock: Absolut Vodka 750ml` — `Only 2 bottles left (reorder at 5).` Tap opens Stock Alerts. |
| Bar Ops manager | Portal bell + POS | Same, plus daily roll-up if multiple products are low. |
| Main store manager | Portal bell + inbox | Same; tap opens restock/GRN workflow. |
| Inventory auditor | Portal | Same; read-only oversight. |
| Managing Director | Portal | Daily digest-style summary (not one row per product) if configured. |
| Waiter/bartender | POS | Only an optional station-level “stock low” chip if they have the stock tab; no manager inbox spam. |

Dedupe prevents a new row on every drink dispense; the existing row is updated/remains unread until restocked. When stock is replenished above threshold, the engine resolves/archives the alert.

### A.5 Example: cash handover discrepancy

**Trigger:** cashier counts TZS 480,000 but the collector submitted TZS 500,000; shortage TZS 20,000 (`BarCounterRules.cs`).

**Target behavior:**

1. `BAR_CASH_DISCREPANCY` event created in the same transaction as `BarRevenueInvestigation`.
2. Severity `Critical`; `mandatory = true`; recipients: batch cashier, scoped BarSupervisor, BarOperationsManager, InventoryAuditor, and MD if shortage ≥ configured threshold (e.g., TZS 50,000).
3. Target route: `bar:cash_custody:<batchId>`.
4. Dedupe: `BAR_CASH_DISCREPANCY:<batchId>` — one event per custody batch.
5. SSE to POS/Portal immediately; inbox row cannot be muted; toast is red/critical and stays until acknowledged.
6. Audit entry + delivery rows for in-app and any configured external channels.
7. When the investigation is resolved, mark notification read/archived and record resolution in delivery metadata.

This removes the current direct `db.Notifications.Add` path, which bypasses SSE and therefore does not reliably reach the supervisor in real time.

### A.6 Example: all-bar-staff announcement (“all users, all plans”)

**Admin action (Portal → Alerts → Broadcast):**

```
Audience: all active users with any role in
  [BarOperationsManager, BarSupervisor, BarCashier,
   FrontBarBartender, WaiterFloorStaff, KitchenChef]
Scope: all business units
Category: Announcements
Severity: Info
Title EN: "New cocktail menu goes live Friday"
Title SW: "Menyu mpya ya cocktail ianza Ijumaa"
Target: bar:floor
Channels: in-app only
Plans: all plans
```

**Engine behavior:**

- Resolver expands primary + secondary roles, additional BUs, active/non-locked users only.
- Excludes Client Portal users and deactivated staff.
- Returns a preview count before send; admin confirms; Step-Up PIN is required only for Critical/org-wide announcements (Info bar announcement can be normal permission-gated).
- Persists one event + N notification rows in batches; pushes SSE to POS and Portal; delivery summary shows `sent/failed` per channel.
- Every bar user on every plan sees the bell/inbox item in EN or SW; plan entitlement resolver does not block in-app delivery.
- If a user has muted Announcements, the item still appears in the inbox but does not raise a toast (unless policy marks it mandatory).

### A.7 What changes in the bar code

| File | Change |
|---|---|
| `backend/src/Magique.Application/Features/Bar/BarOperations.cs` | Replace `NotifyRolesAsync` low-stock block with `BAR_LOW_STOCK` catalog event; add stock-replenished resolution. |
| `backend/src/Magique.Application/Features/Bar/BarGuestAndOffersOperations.cs` | After setting guest ping flags, publish `BAR_GUEST_CALL`/`BAR_BILL_REQUEST` in the same transaction. |
| `backend/src/Magique.Application/Features/Bar/Commands/BarSetupCommands.cs` | Same for staff-raised table pings; on clear/acknowledge, resolve related notifications. |
| `backend/src/Magique.Application/Features/Bar/BarCounterRules.cs` | Remove direct `db.Notifications.Add`; publish `BAR_CASH_DISCREPANCY` through the engine. |
| `backend/src/Magique.Application/Features/Bar/BarHospitalityOperations.cs` | Publish `BAR_SHIFT_VARIANCE` on out-of-tolerance blind handover/overnight variance; publish GRN approval events if configured. |
| `backend/src/Magique.Infrastructure/Notifications/NotificationSchedulerService.cs` | Add guest-call escalation sweep and stale bar-alert resolution; use leader lock. |
| `packages/magique_bar_ui/lib/tabs/pos_counters_tab.dart` | Replace snapshot-only live alert strip with `NotificationController` feed + table state; add bell/inbox. |
| `packages/magique_bar_ui/lib/widgets/pos_table_picker.dart` | Keep table call/bill chips as the operational surface; deep link from notification opens the same table. |
| `apps/magique_pos/lib/pos_shell.dart` | Add bell/unread badge + inbox sheet; route `BAR_*` notifications to floor/stock/cash screens. |
| `apps/magique_portal/lib/features/bar/*` | Add bell/inbox and bar-specific deep links for supervisors/managers/auditors. |

### A.8 Bar acceptance tests

- [ ] Guest taps Call Waiter → assigned waiter receives SSE + inbox + toast within target latency; supervisor receives fallback only if unassigned/escalated.
- [ ] Guest taps Request Bill → cashier/waiter routing matches the table/zone; clearing the bill archives the notification.
- [ ] Unacknowledged guest call escalates at 3/8 minutes with dedupe, and no duplicate escalation rows on repeated sweeps.
- [ ] Low stock dedupes per product/BU/day; secondary-role and additional-BU managers receive it; restock resolves/archives it.
- [ ] Cash discrepancy creates a mandatory critical notification via the engine (not direct DB insert), reaches SSE, and is audited.
- [ ] Shift variance above tolerance notifies manager/auditor/MD only; below tolerance creates no notification.
- [ ] All-bar-staff broadcast reaches active bar roles across all BUs and all plans, excludes client/deactivated users, and renders EN/SW correctly.
- [ ] No bar notification is visible to a user outside the BU/role/client scope; read/archive isolation holds.
- [ ] POS/Ops offline: in-app state remains usable; on reconnect the feed syncs without duplicates or lost unread counts.

---

## Appendix B — Productivity-first bar operations (action engine, not a message log)

Appendix A describes what the bar notification would contain. Appendix B defines how it **makes the shift faster**: every operational notification is a small work item with an owner, a deadline, a primary action, and a measurable outcome. If an event cannot drive an action or a decision, it is aggregated or kept as FYI instead of interrupting staff.

### B.1 Productivity principles

1. **Act, don't just inform.** Every operational bar notification has one primary action (`Acknowledge`, `Claim`, `Open table`, `Open bill`, `Create restock`, `Assign investigation`, `Review shift`).
2. **Route to the person who can act.** Assigned waiter first; supervisor only on fallback/escalation; manager only for exceptions; MD only for thresholds/digests.
3. **Respect the rush.** During peak service, suppress low-priority toasts, aggregate stock alerts, and keep only service/critical items in the interrupt path.
4. **One item, one owner, one SLA.** Prevent "everyone saw it, nobody did it" by assigning ownership and tracking acknowledgement/resolution time.
5. **Carry work across shifts.** Unresolved calls, bills, variances, and investigations move to the next shift with a handover summary.
6. **Measure what improved.** Track response times, escalation rate, stockout avoidance, and notification-to-action rate; tune routing from real data.

### B.2 Actionable notification lifecycle

```
Created -> Unread -> Read -> Acknowledged -> InProgress -> Resolved
   |          |          |            |
   |          |          +-> Snoozed (non-critical only)
   |          +-> Expired (stale, superseded, or event cleared)
   +-> Escalated (SLA breach; owner + supervisor/manager)
```

Rules:

- `Read` alone does not stop escalation; only `Acknowledged`/`Resolved` does for actionable items.
- `Resolved` requires a `resolutionCode` (e.g., `SERVED`, `BILL_SETTLED`, `RESTOCK_CREATED`, `FALSE_ALARM`, `INVESTIGATION_OPENED`).
- `Expired` when the underlying condition disappears (table cleared, stock replenished, shift closed) or the item is superseded.
- `Snooze` is allowed only for `Info`/non-mandatory items and never past the event expiry.
- Every transition writes actor/time and is visible in the bar audit trail.

### B.3 Bar action catalog

| Event | Primary action | Secondary actions | Who can act | Resolution codes |
|---|---|---|---|---|
| `BAR_GUEST_CALL` | `ACKNOWLEDGE` (claim call) | `OPEN_TABLE`, `ESCALATE`, `FALSE_ALARM` | Assigned waiter, on-shift supervisor | `SERVED`, `TABLE_CLOSED`, `FALSE_ALARM` |
| `BAR_BILL_REQUEST` | `OPEN_PAYMENT` | `ACKNOWLEDGE`, `ASSIGN_CASHIER`, `OPEN_TABLE` | Assigned waiter, cashier, supervisor | `BILL_SETTLED`, `SPLIT_ARRANGED`, `FALSE_ALARM` |
| `BAR_LOW_STOCK` | `CREATE_RESTOCK` | `OPEN_STOCK`, `SNOOZE` (non-critical), `ASSIGN` | Bar supervisor, Bar Ops Manager, Main Store Manager | `RESTOCK_CREATED`, `TRANSFER_CREATED`, `STOCK_COUNTED`, `FALSE_ALARM` |
| `BAR_CASH_DISCREPANCY` | `OPEN_INVESTIGATION` | `ASSIGN_INVESTIGATION`, `ACKNOWLEDGE` | Bar supervisor, Bar Ops Manager, Inventory Auditor, MD | `INVESTIGATION_OPENED`, `CASH_RECONCILED`, `ESCALATED` |
| `BAR_SHIFT_VARIANCE` | `REVIEW_SHIFT` | `ASSIGN`, `ACKNOWLEDGE` | Bar supervisor, Bar Ops Manager, Inventory Auditor, MD | `VARIANCE_ACCEPTED`, `INVESTIGATION_OPENED`, `CORRECTED` |
| `BAR_ANNOUNCEMENT` | `OPEN` (FYI) | `ACKNOWLEDGE` (optional read receipt) | Selected audience | `READ` |

Action handlers are server-side commands, not client-side navigation tricks. Example: `CREATE_RESTOCK` calls the existing restock command with prefilled product/BU/quantity; `OPEN_INVESTIGATION` creates/links the investigation case; `OPEN_PAYMENT` returns the table/order payment route. The client only renders the action and sends the action type; the server enforces permission and scope.

### B.4 Guest call: from ping to served in under 60 seconds

| Time | System behavior | Staff experience |
|---|---|---|
| 0s | Guest taps **Call Waiter**; `BAR_GUEST_CALL` created; assigned waiter resolved from open tab. | Waiter's POS: toast `T-12 is calling` + bell badge + `Acknowledge` button. Supervisor sees it in inbox but gets no toast yet. |
| 15s | No acknowledgement; item remains `Unread`; table chip flashes in POS live strip. | Waiter can tap `Acknowledge` or `Open table` directly from the toast/bell. |
| 45s | SLA warning (configurable) shown to waiter: `Call waiting 45s`. | One-tap `Acknowledge`; status becomes `InProgress`. |
| 60s | No acknowledgement -> `BAR_GUEST_CALL_ESCALATED` to on-shift supervisor with owner/time. | Supervisor sees `T-12: Amina has not acknowledged` + `Reassign` / `Open table`. |
| 3m | Still unresolved -> escalate to Bar Ops Manager as `Critical`. | Manager can reassign to another on-shift waiter or claim. |
| Resolve | Waiter serves guest and taps `Resolve` (`SERVED`) or clears table status. | Item closes; supervisor escalation auto-cancels; metrics record acknowledgement/service time. |
| Clear | Table paid/closed -> any remaining item becomes `Expired`. | No stale calls remain in the next shift queue. |

**Why this is more productive:** the notification is assigned, timed, reassignable, and closes automatically. It does not depend on the waiter staring at the floor map or the supervisor polling the POS snapshot.

### B.5 Low stock: alert to restock request in one tap

Instead of sending three separate "low stock" interruptions:

1. Engine aggregates low-stock products per BU into **one** `BAR_LOW_STOCK` work item (or a compact digest if more than N products).
2. Item shows the most urgent product first, with `2 left (reorder at 5)` and estimated covers remaining.
3. Primary action **`Create restock`** opens a prefilled restock request (product, current front-bar units, suggested quantity, source store).
4. On submit, the notification resolves as `RESTOCK_CREATED` and links to the restock/GRN workflow; the requester gets status updates when fulfilled/received.
5. If stock is replenished before action, the item auto-resolves as `STOCK_COUNTED`/`EXPIRED` instead of lingering.

**Noise control:** one aggregated stock item per BU per cycle; no toast for every dispense; `Snooze` allowed for non-critical items only until next stock cycle; critical stockout (zero units on an active product) escalates immediately.

### B.6 Shift handover: no lost work between shifts

At shift close/open, the engine builds a **handover work list** for the incoming supervisor:

- Open guest calls/bill requests by table and owner.
- Unacknowledged escalations and their age.
- Low-stock items with pending restock status.
- Cash discrepancies/variance investigations still open.
- Unread critical alerts from the closing shift.

The outgoing supervisor can add a note; the incoming supervisor gets one `BAR_SHIFT_HANDOVER` notification with counts and a `Review handover` action. Individual items are reassigned to the incoming shift’s on-duty staff; unresolved items keep their SLA age and escalate immediately if already overdue. This replaces the current "flags live only in the table snapshot" behavior, where a call can disappear from attention at shift change.

### B.7 Noise control that protects service speed

| Rule | Behavior |
|---|---|
| **Assignment-first routing** | Only assigned waiter gets the guest-call toast; supervisor gets fallback/escalation, not every call. |
| **Aggregation** | Low-stock alerts grouped per BU/cycle; announcements batched; FYI items never toast during peak. |
| **Dedupe + supersede** | Repeated guest taps on the same table/request update the existing item; a newer call supersedes the older one. |
| **Quiet hours / focus mode** | Non-critical toasts suppressed during configured peak windows; inbox still updates; critical/security bypass. |
| **Snooze with expiry** | Non-critical items can be snoozed until next cycle; snooze expires automatically, never hides critical items. |
| **Shift awareness** | Off-shift users do not receive live operational toasts; they see a handover summary when they return. |
| **Read receipts** | Supervisors see who acknowledged and when; no "did anyone see this?" calls. |
| **Action-rate guardrail** | If an event type is consistently ignored or actioned as `FALSE_ALARM`, the catalog review flags it for removal/retuning. |

### B.8 Bar productivity metrics (dashboard + weekly review)

| Metric | Definition | Initial target |
|---|---|---|
| Guest-call acknowledgement time (p50/p90) | Time from event to `Acknowledged` | p50 < 30s, p90 < 60s |
| Guest-call resolution time | Time from event to `SERVED`/`TABLE_CLOSED` | p90 < 5 min |
| Escalation rate | Calls escalated / total calls | < 10% |
| Bill-request settlement time | Request to `BILL_SETTLED` | p90 < 8 min |
| Low-stock action rate | Low-stock items with restock/transfer action / total | > 80% |
| Stockout incidents | Zero-stock events on active products per week | Downward trend |
| Cash discrepancy resolution time | Critical event to `CASH_RECONCILED`/`INVESTIGATION_OPENED` | p90 < 1 shift |
| Notification-to-action rate | Actionable items actioned / delivered | > 70% |
| Noise ratio | FYI/muted items vs actionable items per shift | Declining |
| Handover completeness | Open items carried with owner/note / total open at shift close | 100% |

These metrics are computed from `notification_actions`, status transitions, `DueAt`, and linked business entities (orders, restocks, investigations), not from read counts alone.

### B.9 Implementation delta for the productivity layer

| Area | Additional work beyond Appendix A |
|---|---|
| Domain/DB | Add `Status`, `AssignedToUserId`, `DueAt`, `SlaSeconds`, `ActionsJson`, `ResolutionCode`, `ResolvedAt`; add `notification_actions` table and indexes. |
| Application | Add action handlers (`Acknowledge`, `Claim`, `Assign`, `Resolve`, `Snooze`, `CreateRestock`, `OpenPayment`, `AssignInvestigation`), SLA/escalation evaluator, handover builder, aggregation policy. |
| Scheduler | Add SLA sweep (15–30s cadence for bar calls or event-driven timers), escalation dedupe, stale-item expiry, handover generation. |
| API | Add action endpoints, assignment/reassignment, resolution codes, `My Work` query (`status`, `assignedToMe`, `dueBefore`, `category`), handover endpoint. |
| Flutter core/UI | Add `MyWorkQueue`, action buttons with permission gating, SLA countdown, assignment/reassign, handover card, action result handling and optimistic state rollback. |
| POS/Portal | POS: action-first toast/chip, `Acknowledge`/`Open table`/`Open bill`, supervisor reassignment. Portal: supervisor/manager work queue, handover review, KPI panel. |
| Tests | SLA/escalation timing, assignment permissions, action idempotency, shift handover carry-over, aggregation/noise rules, offline action queue/replay, KPI calculations. |

### B.10 Productivity acceptance criteria

- [ ] A guest call is assigned to the correct on-shift waiter and can be acknowledged from the POS toast in one tap.
- [ ] Unacknowledged calls escalate at configured thresholds without duplicate notifications; reassignment updates the owner in real time.
- [ ] Low-stock items aggregate per BU/cycle and can create a prefilled restock/transfer in one action.
- [ ] Cash discrepancy and shift variance items open the linked investigation/review action and cannot be muted/snoozed.
- [ ] Shift handover lists every open actionable item with owner, age, and note; unresolved items carry over and escalate immediately if overdue.
- [ ] Peak/focus mode suppresses non-critical toasts while keeping the inbox and critical alerts intact.
- [ ] KPI dashboard reports acknowledgement/resolution times and action rates from real transitions, not read counts.
- [ ] Noisy/ignored event types are identifiable and tunable without a code deploy (catalog/policy config).
