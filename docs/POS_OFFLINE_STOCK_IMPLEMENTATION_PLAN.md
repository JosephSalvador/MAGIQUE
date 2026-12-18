# POS Offline, Stock and Staff Screens Implementation Plan

## Goal

Keep selling and routing orders safely during internet outages across multiple POS terminals, support more than 100 staff, provide role-focused screens, and import the supplied selling catalog with zero opening stock. A product with no sellable counter stock must not appear in the POS punch catalog and must be rejected by the sale command as well.

## Current project baseline

- POS has an offline till journal, secure platform storage, signed offline grants, and server replay with duplicate transaction detection.
- Offline grants currently bind to a designated device, station, assigned active duty, staff role, and expiry. Offline journal replay validates the grant and routes tickets by station.
- Offline grant enrollment requires an online authenticated session and a PIN. This means a terminal cannot cold-start offline without a previously provisioned cache and valid grant.
- The POS shell currently applies an idle lock based on locally configured terminal settings. The default and allowed timeout are now set to **5 seconds** in this working copy.
- Sales terminals keep the 5-second lock. Bartender and kitchen ticket workspaces stay awake while they are on their station queue; bartenders no longer get the seller punch tab, and the stock manager lands on the stock workspace.
- Bar catalog UI already has a stock guard. The POS punch catalog was updated to hide out-of-stock items; server-side stock enforcement must remain authoritative.
- Counter stock and stock restock views already exist. The new work should give stock managers a focused role workspace and ensure write actions are protected by server permissions.
- The product workbook contains 338 catalog rows, 23 categories, names, units and prices. Its source opening counts include nonzero inventory, which must be ignored under the zero-opening-stock requirement. It does not define a venue station for each product, so station mapping remains a required review step.

## Target architecture

### 1. Venue Local Hub

Deploy one managed local server per venue, connected to POS terminals and bar/kitchen displays through a private LAN. The hub owns the venue's live local order stream, station routing, and stock reservations while internet is unavailable. Cloud remains the system of record for group-wide reporting and replication when connectivity returns.

Each terminal has a stable provisioned ID, venue ID, station assignment (where applicable), secure device key, and per-device journal. Do not use Bluetooth as the order bus. If LAN/hub is unavailable too, each terminal falls back to its own journal and clearly indicates that its orders are not visible to other terminals until reconnection.

### 2. Order flow and counter routing

1. POS reads the cached catalog, prices, recipes and product-to-station mappings.
2. When a sale is punched, validate available counter stock and create a transaction with a cryptographically random idempotency ID.
3. Split order lines into station tickets using each product's configured station. One customer order may create multiple tickets, for example bar and kitchen.
4. Write the order and all tickets atomically to the local hub. The hub publishes each ticket to its counter display and other authorized POS clients.
5. Counter staff acknowledge and complete only tickets for their station. Persist actor, device, timestamps and status transitions.
6. Replicate the same event IDs from hub to cloud. Cloud deduplicates by venue + transaction ID and returns an acknowledgement. Never delete local journal entries before durable acknowledgement.
7. If two offline terminals both sell the final units, mark the conflict for manager reconciliation; do not silently merge stock into a negative balance.

### 3. Offline identity and session policy

- While online, download a venue-scoped, permission-minimized staff roster to managed terminals. Do not copy PINs in plaintext or distribute global staff records to every POS.
- Offline login uses a device-protected verifier and a signed, expiring authorization cache. Enforce failed-attempt throttling locally and on the server after sync. Keep audit records for each successful and failed offline login.
- Keep the current 5-second lock for sales terminals as requested. Provide a separate, read-only counter display mode for bartender/kitchen ticket screens; it may stay visible without signing a person into a privileged account. Ticket acknowledgement, cancellation, stock changes and cash actions always require an authenticated staff action.
- A short timeout must not discard a draft order. Persist drafts and restore them after re-authentication; require the staff member to verify the cart before submitting.

### 4. Role workspaces

Build role-specific home screens using the existing role and station assignments:

| Role | Main screen | Protected actions |
|---|---|---|
| Waiter / seller | Product punch, cart, table / walk-in orders, own open orders | Submit order, collect or hand over cash |
| Bartender | Bar station queue, ticket detail, preparation/completion status | Accept / complete ticket, report unavailable item |
| Kitchen staff | Kitchen station queue, ticket detail, preparation/completion status | Accept / complete kitchen ticket |
| Cashier | Cashier queue, balances, cash custody and reconciliation | Confirm cash, settle according to permission |
| Stock manager | Receive stock, transfer to counter, stock count, low/out-of-stock list, adjustments and audit history | Receive, dispatch, count or adjust with reason and manager authorization where required |
| Manager | Venue overview, terminal status, offline sync health, unresolved conflicts and approvals | Manage staff, shifts, stock and reconciliation according to RBAC |

All queue and stock screens work against the local hub during internet loss, and display the age of the last cloud sync. Staff see only their venue/station data as authorized by the server.

### 5. Product catalog import and zero-stock rule

- Preserve the workbook as the source of product identity and labels. Map columns for product name, category, selling price, unit/size, sale modes, tax if present, and counter/station if present.
- Import products with opening stock set to zero; importing a catalog must never create stock movements or imply goods were received.
- Require review of duplicate names/codes, missing prices, unknown units, sale mode, and station mappings before applying the catalog.
- A product is sellable only when counter-available stock is positive (including eligible open fractions) or it is explicitly a made-to-order portion/service product.
- Hide out-of-stock products from all punch surfaces and quick picks. Enforce the same rule in order creation and local-hub reservation to close stale-cache and multi-terminal races.
- When restocked, refresh the catalog/stock snapshot and allow the product to appear again.

Current code also rejects a zero/insufficient stock product when creating an order, before it creates station tickets. The check uses the current station balance and blocks stale clients/API callers. It is not yet a multi-terminal reservation: two requests can still observe the same last units before a ticket is issued. The hub/reservation phase must make the availability check and reservation atomic.

## Delivery phases and acceptance gates

### Phase 0 — Workbook and venue configuration

Review `assets/magique_pos_catalog_import_preview.csv`. Confirm venue, currency, price interpretation, unit definitions, and product-to-counter mapping. The preview assigns generated codes `MAG-001` through `MAG-338` and zero opening quantities, and deliberately does not map counters. Produce an import preview and require approval before writing catalog rows.

**Gate:** every workbook row is mapped or explicitly listed as needing correction; stock quantities remain zero.

### Phase 1 — Immediate POS hardening

Keep the 5-second timeout configurable only through centrally approved policy if that control is later required; ensure it locks the session without deleting a draft. Hide zero-stock items from every punch list and add authoritative backend checks at order creation. Add clear Offline / Sync Pending / Conflict indicators.

**Gate:** cannot punch a zero-stock item through any UI or API path; timeout preserves drafts; staff can see connection and pending-sync state.

### Phase 2 — Role screens and permissions

Create focused seller, bartender, kitchen, cashier, stock manager and manager workspaces. Reuse the existing station ticket and stock-transfer domain where possible; close any gaps in API permission checks before exposing controls.

**Gate:** each role can complete its permitted workflow and is denied unrelated venue/station actions.

### Phase 3 — Multi-terminal venue hub

Implement local-hub deployment, terminal registration, LAN discovery/configuration, local authenticated API, ticket event stream, stock reservation, durable journal replication, idempotency and recovery tools. Cloud outage must not stop LAN-connected operations.

**Gate:** two or more terminals can sell concurrently, tickets reach the correct counter, duplicate replay creates no duplicate orders, and restart/power loss preserves acknowledged and pending transactions.

### Phase 4 — Offline login and recovery

Add pre-provisioned offline roster and short-lived signed staff authorization, managed-device safeguards, audit and lockout behavior. Add manager reconciliation for expired grants, clock drift, device loss, stale stock and duplicate/conflicting offline sales.

**Gate:** cold-start login succeeds only for pre-authorized venue staff on an enrolled device; revoked/expired grants fail closed; all accepted sales reconcile exactly once.

### Phase 5 — Pilot and rollout

Pilot one venue with two POS terminals plus bar/kitchen displays, then exercise internet-only outage, LAN/hub outage, server restart, stock contention, staff handover, 100+ roster entries and sync replay. Train managers on recovery and paper fallback before rolling out to additional venues.

**Gate:** operational sign-off, documented recovery drill, verified backups, monitoring for hub health and pending journal age.

## Decisions needed before the full offline hub build

- Confirm whether each venue can host an always-on local hub (mini-PC/server) and dedicated LAN/Wi-Fi.
- Confirm which POS devices are managed and whether Android/Windows kiosks can use device encryption and restricted OS accounts.
- Confirm whether 5-second timeout applies to every role screen. This plan applies it to sales terminals and keeps a separate counter display read-only; changing timeout to 5 seconds alone does not safely solve POS availability or shared-session attribution.
- Re-upload the product workbook where the project can read it so the actual catalog and import preview can be prepared.

## Out of scope for this plan

No production deployment, purchase of hardware, or live catalog import is performed by this document. Production rollout follows pilot acceptance and explicit operational sign-off.
