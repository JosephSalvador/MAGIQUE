# Magique Group Kitchen Order & Printing Implementation Plan

| Field | Value |
|---|---|
| Document ID | `PLAN-MBOS-KITCHEN-001` |
| Status | Proposed implementation baseline |
| Scope | Kitchen menu setup, order routing, kitchen tickets, printing, order amendments and operational reliability |
| Applies to | Magique Group Hospitality & POS |

## 1. Executive summary

Improve the kitchen part of the existing Magique POS so waiters can submit food orders, kitchen items are routed to the right kitchen station and printed clearly, and food sales appear correctly on the order and cashier bill. **Kitchen food stock and ingredient stock are explicitly out of scope.** Food orders must not deduct stock or require stock quantities, recipes, portions, ingredients, opening counts, spoilage entries, or a kitchen stock screen.

The waiter workflow remains: create one customer order, submit it, kitchen and other stations receive their relevant tickets, the waiter serves the customer, and the cashier settles the bill. Existing bar beverage stock and shisha handling keep their own current behavior.

## 2. Confirmed operating decisions

1. Waiters submit a single order through the existing POS.
2. Food is prepared to order. There is no kitchen display screen; kitchen staff use the existing printed ticket.
3. Food menu items are not tracked as stock. The system does not infer a quantity of raw ingredients from an order.
4. Creating, printing, reprinting, amending, cancelling, or paying a food order does not create food stock movements.
5. Food remains a priced menu item and is included in order totals, receipts, sales reports, and cashier settlement.
6. Drinks continue to use the current beverage stock controls. Shisha follows its current product/station behavior; this kitchen plan does not change it.

## 3. Current project baseline

- `CreateBarOrderCommandHandler` creates order items and station tickets, routes products based on their configured station, and supports adding items to existing open orders.
- Kitchen tickets already use `BarStation` routing and the existing printer flow. No dedicated kitchen screen is required.
- `BarProduct` includes kitchen categories such as `Food` and `Chipsi`, plus `TrackingMode` and `UnitType` fields that were designed for product tracking. Those fields must not cause food orders to deduct bar stock.
- The kitchen item setup dialog currently explains that food is made to order and does not track Main Store stock. Keep that behavior and make the wording clear that food stock/ingredients are not tracked.
- The existing `$stocksheet.xlsx` is primarily a beverage stock sheet, so it is not used to configure or import kitchen food stock.

## 4. Goals

- Ensure every food item is routed to the correct kitchen station and printed once as part of the appropriate order round.
- Preserve the full customer order and correct bill totals across kitchen, bar, shisha, waiter, and cashier flows.
- Make kitchen tickets easy to read: item name, quantity, modifiers/notes, table or tab label, order/ticket number, and time.
- Support appending items to an open order as a new ticket round without duplicating old items.
- Keep retries and reprints from duplicating order lines, charges, or kitchen tickets.
- Make food stock behavior explicit: no food inventory deductions, checks, or stock warnings.

## 5. Exclusions

- Raw ingredient inventory (rice, oil, eggs, meat, spices, potatoes, or gas).
- Prepared food/batch inventory (plates, pots, pieces, skewers, or daily counts).
- Recipe, portion, yield, or automatic food-cost tracking.
- Food receiving, stock transfers, stock adjustments, spoilage, or food stocktaking.
- Dedicated kitchen tablet, display, or chef login screen as a prerequisite for order handling.
- Changes to current beverage stock or shisha inventory rules.

## 6. Target order workflow

1. Waiter selects products and quantities in the existing POS, with table/tab and notes as applicable.
2. POS submits one order request to the backend.
3. Backend validates active products, price, business unit, station assignment, and order/payment rules. Food stock is not queried.
4. Backend persists the order and splits the new order lines into station tickets (for example, kitchen food, drinks counter, and shisha station).
5. After the order/tickets are committed, the existing print dispatch prints each station ticket to its configured printer. Printer retry does not recreate tickets or order lines.
6. Kitchen staff prepare food from the printed kitchen ticket. If the printer is unavailable, the system exposes a clear print failure/retry path to authorized staff; it must not silently mark an unprinted ticket as successfully printed.
7. Waiter serves the customer. Cashier later settles the same order using the existing payment flow.
8. Payment changes payment/order state only; it does not create food inventory movements.
9. If more items are added to an open tab, only newly added lines form the new station tickets.
10. Reprint prints the existing ticket and clearly marks it as a copy/reprint where supported.

## 7. Product and station setup

- Food menu items remain normal sellable `BarProduct` records with name, category, price, active state, and default kitchen station.
- Require a valid active kitchen station for kitchen categories when station configuration exists. Show a setup error rather than silently routing a food item to the general drinks counter.
- Preserve practical menu wording and optional kitchen preparation notes/modifiers. These are ticket instructions only and do not represent ingredient quantities.
- Keep any legacy food `TrackingMode`/unit values for compatibility, but explicitly bypass beverage stock deduction logic for food categories/stations.
- Do not add kitchen stock fields, stock menus, stock APIs, or kitchen stock permissions in this scope.

## 8. Backend and API behavior

- Keep current order create/amend APIs and station ticket data model unless inspection finds a concrete defect.
- Ensure food `BarOrderItem` records are still created with name, quantity, price, station, ticket association, and order reference.
- Ensure any beverage dispensing/depletion branch is selected only for applicable beverage products/recipes; kitchen food must never reach it.
- Preserve existing business-unit and user authorization checks.
- Use existing idempotency behavior (`ClientRequestId` or equivalent) so retrying a waiter submission does not create duplicate order lines/tickets.
- Keep printer dispatch after durable order/ticket persistence, preferably through the existing retry/outbox path if already available.
- Reprint endpoint/action must reference persisted ticket ID and must not create a second order or ticket.
- No food stock endpoints or stock ledger rows are created.

## 9. POS and kitchen ticket UX

### Waiter POS

- Keep food items available for ordering regardless of beverage stock balances.
- Do not show food stock counts, low-stock badges, or unavailable status derived from stock.
- Retain item quantity, table/tab, and kitchen notes/modifiers in the submitted ticket.
- If ticket creation or printing fails, preserve the order and show a clear status and retry action according to existing payment/order rules.

### Kitchen print ticket

Ticket should include, where supported:

- Prominent `JIKONI / KITCHEN` station label.
- Order/ticket number, table/tab/customer label, and order time.
- Each food item name and quantity with readable line spacing.
- Preparation notes/modifiers attached to the correct item.
- Clear new-order vs appended-round indication.
- Copy/reprint marker on reprints.

### Manager setup

- Product dialog identifies food as `Made to order` and states that kitchen food/ingredient stock is not tracked.
- Station setup makes the kitchen destination explicit and validates printer/station configuration.
- No stock setup step is shown for food products.

## 10. Roles and audit

- Waiter permissions remain those used to create orders.
- Kitchen/bar roles keep existing queue, ticket, and fulfillment capabilities.
- Cashier keeps existing payment permissions.
- Manager retains station/printer configuration and order correction permissions.
- Audit existing order changes, ticket issue/reprint, voids, and payments as currently supported. No food-stock audit events are needed.

## 11. Offline and printer reliability

- Preserve current offline till and synchronization behavior for orders.
- Ensure an offline order replay cannot duplicate food order lines, charges, or tickets.
- Display whether the kitchen ticket is queued, printed, or failed when the client supports print status.
- Retrying a failed print must reuse the same persisted ticket and must not duplicate order or payment records.
- If a station has no configured printer, give manager/setup staff an actionable station configuration warning; do not silently route kitchen tickets to an unrelated printer.

## 12. Delivery phases

### Phase 0 — Verify current production path

- Trace waiter submission through order persistence, station splitting, print dispatch, reprint, amendments, offline replay, and cashier settlement.
- Confirm configured kitchen station names and printer routing for each Magique business unit.
- Confirm food categories (`Food`, `Chipsi`, and any other kitchen category) and ensure they are excluded from beverage depletion.

### Phase 1 — Close functional gaps

- Fix any incorrect kitchen station routing or missing station validation.
- Ensure order/ticket persistence is durable before print dispatch and print retries reuse existing ticket IDs.
- Ensure append-to-open-order creates tickets only for newly added lines.
- Ensure food items never invoke beverage stock depletion or stock validation.

### Phase 2 — Ticket and setup clarity

- Improve kitchen ticket layout and include quantities, table/tab, time, and notes.
- Add clear kitchen/made-to-order/no-stock wording in English and Kiswahili.
- Add visible print status and retry/reprint affordances where missing.

### Phase 3 — Production rollout

- Deploy application changes without a food stock migration.
- Verify each kitchen station and printer with a controlled internal order.
- Pilot waiter order, kitchen print, appended items, reprint, cancellation/amendment, and cashier payment.
- Roll out to active hospitality business units after operational sign-off.

## 13. Verification and acceptance criteria

1. A mixed order (e.g. six Serengeti beers, two chipsi yai, twenty mishkaki, and shisha) is accepted as one customer order.
2. Backend creates the correct station ticket(s); kitchen food is sent to the kitchen printer and drinks/shisha to their configured station(s).
3. Ticket lines show the right quantity, item, table/tab, and preparation notes.
4. Food is orderable without a food stock balance and never produces a food stock deduction or stock warning.
5. Beverage stock behavior remains unchanged and applies only to the appropriate beverage items.
6. Cashier payment records the order payment once and does not change food stock.
7. Reprinting a kitchen ticket does not create another order, ticket, charge, or stock movement.
8. Retrying a submitted request or syncing an offline order does not duplicate order lines or station tickets.
9. Adding items to an open tab sends only new lines to new station tickets.
10. Kitchen products with missing/invalid station configuration produce a clear setup error rather than being sent to an unrelated station.
11. Printer failure is visible and retryable using the original persisted ticket.
12. English and Kiswahili labels communicate the made-to-order and no-food-stock behavior.

## 14. Production checklist

- [ ] Confirm all kitchen products are assigned to the correct active kitchen station.
- [ ] Confirm each station printer and paper width/template settings.
- [ ] Confirm food products are not included in beverage stock depletion code paths.
- [ ] Confirm ticket includes table/tab, order number, quantities, and notes.
- [ ] Confirm print retry/reprint is idempotent.
- [ ] Confirm cashier can find and settle the order after kitchen printing.
- [ ] Run one mixed internal order through all stations and payment.
- [ ] Train waiters and kitchen staff on ticket routing and printer-failure escalation.
