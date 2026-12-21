# DOC-MBOS-010 — Local-First Office Server & Two-Way HTTPS Synchronization

> **Status:** Design & Implementation Specification (v2.1.0)
> **Scope:** Magique Group Office Server (`DESKTOP-F0O5JS3` / `192.168.1.2:5443`) ↔ Online Hub (`https://api.magiquegroup.com`)

---

## 1. Production Discovery & Verified Inventory (Read-Only)

Verified on **2026-12-21** via existing SSH deployment configuration (no production data or services mutated):

| Item | Verified Value |
| :--- | :--- |
| **Production API URL** | `https://api.magiquegroup.com` |
| **Hosting Stack** | Linux VPS (`5.222.89.41`, `/opt/magique`), Docker Compose |
| **Containers** | `mbos-api` (.NET 10, Kestrel `:8080`), `mbos-caddy` (`caddy:2-alpine`, `:80/:443`), `mbos-postgres` (`postgres:16-alpine`) |
| **PostgreSQL Version** | Production: **PostgreSQL 16.16** → Office Server bundle: **PostgreSQL 18.7** |
| **Database Name & Size** | `magique_business_os`, **43 MB**, **88 tables** across `org`, `iam`, `assets`, `finance`, `hospitality`, `audit`, `public` |
| **Latest Migration on Prod** | `20261221130000_AllowDefaultNegativeSales` |
| **File Storage Config** | `STORAGE_PROVIDER=Local`, `Storage__DisableUploads=true` |
| **Uploads Inventory** | `/app/wwwroot/uploads` contains **7.5 GB** in `android-pos/` & `desktop-pos/` release installers only (**0 business uploads**). `/app/private-files` is empty. |
| **Inline DB Attachments** | `hospitality.bar_grn_receipts."InvoiceAttachmentDataUrl"`: **1 row** (migrated automatically inside PostgreSQL dump). Product/breakage/asset/finance file columns: **0 rows**. |
| **Database Triggers** | `hospitality.bar_orders`: `assign_order_number` (BEFORE INSERT); `hospitality.bar_daily_report_signoffs`: `close_numbering_day` (AFTER INSERT) |
| **Database Sequences** | None (all primary keys are UUIDs; numbering uses row-locked counter tables) |
| **Office Server Host** | `DESKTOP-F0O5JS3` (`192.168.1.2`), API `https://DESKTOP-F0O5JS3:5443`, PG `127.0.0.1:55432` |
| **Existing Office Network** | MyPOS v5.8 operates on the same LAN — **untouched** (no IP, port, DB, or service changes). |

### Business Unit Coverage (No PII)

| Code | Type | Active | Products | Orders | Stations | Terminals | Users |
| :--- | :--- | :---: | ---: | ---: | ---: | ---: | ---: |
| `MN-HQ` | Holding | Yes | 1 | 0 | 0 | 0 | 0 |
| `MQ-MAGICA` | Hospitality & Beverage | Yes | 496 | 45 | 4 | 5 | 23 |
| `QA-HANDOVER` | HospitalityBar | Yes | 5 | 8 | 2 | 4 | 16 |

Total rows in key tables: `iam.users=41`, `hospitality.bar_products=502`, `hospitality.bar_orders=53`, `hospitality.bar_order_items=87`, `hospitality.bar_order_payments=32`, `hospitality.bar_station_tickets=86`, `hospitality.station_stock_balances=296`, `hospitality.bar_stock_movements=33`, `hospitality.bar_grn_receipts=7`, `hospitality.bar_restock_transfers=10`, `hospitality.bar_shifts=2`, `hospitality.bar_shift_count_lines=4`, `hospitality.pos_terminals=9`, `hospitality.venue_tables=10062`, `org.system_settings=660`, `audit.entity_change_audit_logs=14421`.

> **Compatibility Note (PG 16.16 → PG 18.7):** Restore uses `pg_dump -Fc` from PG 16.16 restored via bundled PG 18.7 `pg_restore.exe`. Major-version upward restore (`16 → 18`) is supported by PostgreSQL and must be verified on an isolated database before cutover.

---

## 2. Synchronization Architecture

**Pattern:** Transactional Outbox / Inbox over outbound HTTPS with HMAC-SHA256 Node Authentication.

```
[POS Terminals (LAN)] ──HTTPS:5443 + SSE──▶ [Office Server API (.NET 10 Windows Service)]
                                                  │  ▲  (PostgreSQL 18.7 + sync.* outbox/inbox)
                                                  │  │
                                 Outbound HTTPS   │  │  Pull / Push / Chunked Attachments
                                 (No port fwd!)   ▼  │  (HMAC-SHA256 + BU Scoping)
                                            [Online Hub API (api.magiquegroup.com)]
                                                  │     (PostgreSQL 16.16 + sync.* outbox/inbox)
                                                  ▼
                                            [Web Portal (Reports & Admin Changes)]
```

### Core Guarantees
1. **Atomic Transactional Outbox:** Business mutations and their `sync.sync_outbox_events` row commit in the **same PostgreSQL transaction** via `SyncOutboxSaveChangesInterceptor`. Rolled-back mutations leave zero outbox rows.
2. **Outbound-Only from Office:** Office server initiates all connections (`POST /api/v1/sync/push`, `GET /api/v1/sync/pull`, `POST /api/v1/sync/pull-ack`, and chunked attachment endpoints). Zero inbound internet port forwarding or router changes required at the office.
3. **Unique Event IDs & Idempotent Inbox:** Every event carries a globally unique `EventId` (`UUID`). `sync.sync_inbox_events` enforces a `UNIQUE` index on `EventId`. Duplicate deliveries return `DuplicateIgnored` and **never** double-apply transactions or double-deduct stock.
4. **Durable ACK Only After Commit:** Sender marks outbox rows `Delivered`/`Applied` only after receiver commits the DB transaction and returns the ACK.
5. **Loop Prevention:** Applying incoming events enters `SyncSuppressionContext` (`AsyncLocal`), guaranteeing `SyncOutboxSaveChangesInterceptor` never re-emits received events.
6. **Ordering & Resumable Checkpoints:** Pull cursor (`afterSeq`) advances strictly by monotonic `SequenceNumber ASC` so no event can ever be skipped. Priority tiers (`1=IAM/Security`, `2=Catalog/Master`, `3=Ledger/Sales`, `4=Audit/Notifications`) order push/diagnostic views.
7. **Server-to-Server Authentication:** Each office server is registered as a `sync.sync_nodes` row with a per-node secret and explicit `AllowedBusinessUnitIdsCsv`. Requests are authenticated with `X-Magique-Node-Id`, `X-Magique-Timestamp` (±5 min skew window), and `X-Magique-Signature` (`HMAC-SHA256(secret, timestamp + "\n" + method + "\n" + pathAndQuery + "\n" + sha256(body))`). Admin tokens are **never** embedded in POS binaries.
8. **Receipt Number Preservation:** `SyncOutboxSaveChangesInterceptor` pre-allocates `BarOrder.ReceiptNumber` via `hospitality.allocate_order_number(venue)` in PostgreSQL inside the same transaction before insert, and the updated `hospitality.assign_order_number()` trigger preserves any non-null `ReceiptNumber` arriving via sync.
9. **Resumable Attachments:** Large files (`private-files` and `uploads`) transfer in durable 256 KB chunks with offset validation, SHA-256 verification, and atomic rename upon completion.
10. **POS Real-Time Refresh & Reconnect:** Office API pushes `SYNC_DATA_UPDATED` and `SYNC_USER_REVOKED` events via SSE to connected POS terminals. Upon SSE reconnect, POS immediately re-fetches workspace, catalog, and prepared staff rosters.

---

## 3. Entity Ownership & Conflict Resolution Matrix

| Policy | Entities | Rule & Conflict Handling |
| :--- | :--- | :--- |
| **OfficeLedger** (Immutable IDs, monotonic status) | `BarOrder`, `BarOrderItem`, `BarOrderPayment`, `BarStationTicket`, `BarSplitBill`, `BarCashCustody`, `BarShift`, `BarShiftCountLine`, `BarGrnReceipt`, `BarRestockTransfer`, `BarBreakageRecord`, `BarDailyReportSignOff`, `BarInterVenueTransfer`, `KitchenBatch`, `BarDuty`, `BarRevenueInvestigation`, `BarGuestProfile`, `BarGuestFeedback`, `BarOfferVoucher` | Office server creates sales/payments/shifts with immutable UUIDs. Corrections occur via reversal/refund/void/adjustment with audit trail. Terminal states (`Paid`, `Closed`, `Completed`, `Approved`, `IsVoided`, `IsReversed`) never regress. **Existing `BarOrderItem.UnitPriceTzs` is never overwritten by catalog price updates.** |
| **StockDeltaReconciled** (Commutative deltas — NEVER last-write-wins!) | `StationStockBalance`, `BarProduct` (stock fields: `MainStoreUnits`, `FrontBarUnits`, `FrontBarOpenMl`) | Every mutation emits exact numeric deltas (`DeltaSealedUnits`, `DeltaOpenFraction`, `DeltaEmptyBottlesOnHand`, `DeltaMainStoreUnits`, `DeltaFrontBarUnits`, `DeltaOpenMl`) in `DeltaJson`. Remote applies add deltas commutatively so concurrent Portal GRN (`+10`) and Office sale (`-2`) converge accurately (`initial + 8`). For `BarProduct`, catalog/price fields follow `PortalAuthoritative` rules. |
| **PortalAuthoritative** (Versioned, Portal wins) | `EmployeeUser`, `EmployeeProfile`, `RoleDefinition`, `PermissionDefinition`, `RolePermissionGrant`, `UserBusinessUnitRole`, `BusinessUnit`, `Location`, `Department`, `SystemSetting`, `HardwareDevice`, `BarStation`, `VenueZone`, `VenueTable` (structural fields), `PosTerminal`, `DrinkRecipe`, `DrinkRecipeIngredient`, `BarCounterPolicy`, `BarVenueGuestConfig`, `BarRevenueProtectionConfig`, `BarProduct` (catalog & pricing fields), `AssetCategory`, `AssetItem`, `AssetRequest`, `AssetCheckoutLog`, `AssetMaintenanceIncident`, `AssetDepreciationLedger`, `PreventiveMaintenanceSchedule`, `ClientProfile`, `Vendor`, `Invoice`, `InvoiceLineItem`, `PaymentRecord`, `InvoiceSequence`, `ChartOfAccount`, `FiscalPeriod`, `TaxCode`, `FinancialAccount`, `JournalEntry`, `JournalLine`, `FinanceRequest`, `ImprestRetirementLine`, `CashTransfer`, `BankReconciliation`, `BankReconciliationLine`, `PurchaseOrder`, `PurchaseOrderLine`, `VendorBill`, `VendorBillLine`, `VendorPayment`, `EmployeeCompensationProfile`, `PayrollRun`, `PayrollPayslip`, `Budget`, `BudgetLine` | Portal changes win on OfficeNode. If OfficeNode attempts to alter a `PortalAuthoritative` row that was edited more recently on `OnlineHub`, `OnlineHub` preserves its version and writes a `sync.sync_conflicts` record (`WinningSide = OnlineHub`). On `VenueTable`, transient lock leases (`LockedByUserId`, `LockedByName`, `LockedUntilUtc`) remain local to the office LAN. |
| **AppendOnly** | `BarStockMovement`, `BarOfflineSyncRecord`, `KitchenPortionAllocation`, `BarStockAdjustment`, `EntityChangeAuditLog`, `Notification` | Insert once by primary key. Duplicate PKs are ignored safely. |
| **Tombstone (Deletions)** | Any syncable entity deleted via EF Core | Soft-delete (`IsDeleted = true`, `DeletedAt = utcNow`) if the entity supports soft-delete; otherwise physical delete. |
| **Excluded (Node-Local)** | `iam.refresh_tokens`, `audit.security_audit_logs`, `audit.user_device_tokens`, `hospitality.order_counters`, `sync.*`, `public.__EFMigrationsHistory` | Sessions, hardware push tokens, local receipt-number sequences, and sync engine state stay strictly node-local. |

### Price Change Rule
- Portal price updates sync `BarProduct.PriceTzs` / `TotSellingPriceTzs` to OfficeNode with Priority 2.
- OfficeNode broadcasts `SYNC_DATA_UPDATED` over SSE so POS terminals refresh catalog prices immediately.
- Orders already created keep their historical `BarOrderItem.UnitPriceTzs` untouched. New orders created after sync apply the new price.

### Security & Offline Revocation Behavior
- User deactivation, lock, role change, PIN reset, or terminal deactivation on Portal emits Priority 1 sync events.
- Upon applying an `EmployeeUser` update where `IsLocked = true`, `AccountStatus != Active`, or `SecurityStamp` changed, OfficeNode **immediately deletes/revokes all local `iam.refresh_tokens`** for that user and broadcasts `SYNC_USER_REVOKED` over SSE so active POS screens lock immediately.
- **While internet is down:** Existing local JWT/PIN grants continue working on the LAN up to their local expiry (max 7 days for offline grants). Revocations made on the Portal take effect on the office LAN immediately upon reconnection (first pull cycle).

---

## 4. Cutover Runbook (Production → Office Server)

> **Critical Rule:** Do NOT allow independent sales on both the Online DB and the Office DB before initial backup/restore and sync node activation are verified.

### Phase A — Pre-Cutover Preparation (Zero Downtime)
1. Deploy updated backend API (containing `20261221150000_AddTwoWaySyncInfrastructure` with `Sync:Enabled=false` initially) to Online Hub (`api.magiquegroup.com`).
2. Verify `/health` returns `healthy` and migration `20261221150000_AddTwoWaySyncInfrastructure` is applied.
3. On Online Hub, enable `Sync:Enabled=true`, `Sync:NodeRole=OnlineHub`, `Sync:NodeId=online-hub`.
4. Register Office Node (`desktop-f0o5js3`) via Portal Settings → Sync (or `POST /api/v1/sync/nodes`) scoped to active Business Units (`MN-HQ`, `MQ-MAGICA`, `QA-HANDOVER`). Store the one-time generated `NodeSecret` securely (never commit or share in chat).
5. Install/upgrade Office Server `2.1.0` on `DESKTOP-F0O5JS3` (PostgreSQL 18.7 + `MagiqueOfficePostgres` & `MagiqueOfficeApi` Windows Services) and keep sync disabled until final restore completes.

### Phase B — Cutover Window (Short Write Freeze, ~10–15 min)
1. **Freeze POS sales** on old online-pointed terminals and close/note any open tabs.
2. Take **final read-only PostgreSQL backup** from production:
   ```bash
   docker exec mbos-postgres pg_dump -U postgres -Fc magique_business_os > prod-final.dump
   ```
3. Verify checksum (`sha256sum prod-final.dump`) and confirm zero new business files in `/app/private-files` or `/app/wwwroot/uploads` (excluding `android-pos/` & `desktop-pos/`).
4. Stop `MagiqueOfficeApi` service on `DESKTOP-F0O5JS3`, back up the empty/existing local DB first, and restore `prod-final.dump` into local PostgreSQL 18.7 (`127.0.0.1:55432`) using `pg_restore.exe --clean --if-exists --no-owner`.
5. Run row-count verification comparing Production vs Office Server (`business_units`, `users`, `bar_products`, `bar_orders`, `bar_order_items`, `bar_order_payments`, `station_stock_balances`, `bar_grn_receipts`, `pos_terminals`).
6. Run `Configure-Sync.ps1` on `DESKTOP-F0O5JS3` with `RemoteBaseUrl=https://api.magiquegroup.com`, `NodeId=desktop-f0o5js3`, and the registered `NodeSecret`.
7. Start `MagiqueOfficeApi` service. Confirm `/health` is `healthy` and `/api/v1/sync/status` shows `status=Healthy`, `failedCount=0`, `pendingOutboxCount=0`.
8. Run **smoke test**:
   - Create one test action / verify live catalog price change from Portal arrives on Office Server and POS.
   - Verify POS login with existing real staff account/PIN.
   - Verify receipt printing and LAN connectivity on all POS terminals.
9. Install `Magique-POS-Office-Setup-2.1.0.exe` on all office POS terminals (confirming old 2.0.x shortcuts are replaced and `shared_preferences.json` backups remain untouched).

### Phase C — Rollback Plan
1. If verification fails before opening sales on the office server:
   - Keep `MagiqueOfficeApi` stopped on `DESKTOP-F0O5JS3`.
   - Online Hub remains untouched and healthy with 100% of production data intact.
   - Re-enable online POS URL only if emergency rollback is required, and resolve root cause before re-attempting cutover.
2. Daily automated backups run at **04:00** on `DESKTOP-F0O5JS3` (`MagiqueOfficeServerBackup` task) retaining 14 days of `pg_dump -Fc` + `private-files` + `uploads`. Copy backups periodically to an external drive.
