# Magique Group Business OS: Enterprise Universal Workspace Plan

This roadmap defines the architectural standardization of all modules in the Magique Group Business OS. It completely eliminates all in-page screen tabs and deploys the **Interactive Metric Cards + Single Master Workspace + Slide-Over Action Drawer** pattern across every business unit and workflow.

---

## Architectural Standard: The 4-Layer Module Anatomy

Every module in the system will strictly follow this standardized 4-layer layout:

```
┌────────────────────────────────────────────────────────────────────────────────────────┐
│ LAYER 1: MODULE HEADER & PRIMARY ACTION TOOLBAR                                        │
│ • Module title, subtitle, and dynamic contextual action buttons (New, Transfer, Export)│
├────────────────────────────────────────────────────────────────────────────────────────┤
│ LAYER 2: INTERACTIVE KPI METRIC STRIP (Click to Filter)                                │
│ • 4 summary tiles with real-time counters and currency balances                       │
│ • Clicking any card automatically applies a filter to Layer 3 with zero page reloads   │
├────────────────────────────────────────────────────────────────────────────────────────┤
│ LAYER 3: MASTER SEARCH & FILTERABLE DATA WORKSPACE                                     │
│ • Full-text query bar, branch selector dropdown, and live responsive data table / cards│
├────────────────────────────────────────────────────────────────────────────────────────┤
│ LAYER 4: SLIDE-OVER ACTION DRAWER (Web/Desktop) / DRAGGABLE BOTTOM SHEET (Mobile)      │
│ • Forms, transfers, payments, and inspections open in an overlay drawer without         │
│   navigating away from the master table                                                │
└────────────────────────────────────────────────────────────────────────────────────────┘
```

---

## Phased Execution Roadmap

### Phase 1: Shared Core Components (`lib/shared/design_system/`)
1. **`MagiqueInteractiveKpiCard`**:
   - Reusable, touch-friendly metric card supporting:
     - Title label and primary value (e.g. `184.2M TZS`, `109 Items`).
     - Subtitle context (e.g. `Current book worth`, `Ready for deployment`).
     - Leading icon with tinted container.
     - **Active Selection State**: Highlighted border, subtle elevation, and an `[ ACTIVE ✓ ]` indicator when selected.
     - Alert badges (e.g., Red badge for `OVERDUE` or `IN REPAIR`).
     - `onTap` callback that triggers the table filter.
2. **`MagiqueInteractiveKpiStrip`**:
   - Responsive container that renders a 4-column grid on desktop/web ($\ge 1024$px), a 2x2 grid on tablet, and a horizontal smooth-scrolling carousel on mobile ($< 768$px).

### Phase 2: Asset Management Module Transformation
1. **Interactive KPI Strip**:
   - Card 1: `TOTAL WORTH` $\rightarrow$ Shows total current book value across companies; clicking resets filter to show all assets.
   - Card 2: `READY IN STORE` $\rightarrow$ Filters table to `status == 'Available'`.
   - Card 3: `IN CUSTODY` $\rightarrow$ Filters table to items currently deployed on projects or staff custody.
   - Card 4: `IN REPAIR` $\rightarrow$ Filters table to items flagged for workshop repair or preventive maintenance.
2. **Master Directory Table Integration**:
   - Single unified table: searching by tag, serial number, or equipment name updates in real time.
   - Branch filter dropdown: `All Companies`, `Magique Studios`, `Magique Lounge`, `Magique Events`.
3. **Action Drawers**:
   - `[ + New Item ]` $\rightarrow$ Opens `QuickRegisterTab` in a 480px slide-over drawer.
   - `[ Transfer Items ]` $\rightarrow$ Opens `ConcertDispatchTab` manifest builder in a slide-over drawer.
   - `[ Receive Items ]` $\rightarrow$ Opens `ReturnCheckinTab` rapid ingest in a slide-over drawer.
   - `[ Stickers ]` $\rightarrow$ Opens `IndustrialLabelTab` in a slide-over drawer.

### Phase 3: Commercial Invoicing Module Transformation
1. **Interactive KPI Strip**:
   - Card 1: `TOTAL VOLUME` $\rightarrow$ Resets filter to show all historical invoices.
   - Card 2: `OUTSTANDING` $\rightarrow$ Filters table to `status == InvoiceStatus.sent`.
   - Card 3: `OVERDUE (ALERT)` $\rightarrow$ Filters table to invoices past due date with remaining balance.
   - Card 4: `COLLECTED REVENUE` $\rightarrow$ Filters table to `status == InvoiceStatus.paid`.
2. **Action Drawers**:
   - Clicking an invoice row opens the `InvoiceDetailDrawer` on the right.
   - Clicking `[ + Create Invoice ]` opens the invoice builder drawer.
   - Clicking `[ Record Payment ]` opens the payment recording sheet with bank/M-Pesa reference inputs.

### Phase 4: Bar & Lounge Stock Transformation
1. **Interactive KPI Strip**:
   - Card 1: `TOTAL BOTTLES` $\rightarrow$ All tracked inventory.
   - Card 2: `LOW STOCK ALERTS` $\rightarrow$ Filters to items at or below reorder threshold.
   - Card 3: `STOCK VALUATION` $\rightarrow$ Wholesale capital investment.
   - Card 4: `RECENT CONSUMPTION` $\rightarrow$ Last shift usage.
2. **Action Drawers**:
   - `[ + Log Stock Delivery ]` $\rightarrow$ Slide-over bottle intake form.
   - `[ Closing Shift Audit ]` $\rightarrow$ Rapid stepper count sheet.

### Phase 5: Users & Access Security Transformation
1. **Interactive KPI Strip**:
   - Card 1: `ACTIVE STAFF` $\rightarrow$ Filters to active accounts.
   - Card 2: `HOLDING QUEUE` $\rightarrow$ Filters to accounts awaiting Managing Director sign-off.
   - Card 3: `SECURITY PIN COMPLIANCE` $\rightarrow$ Accounts with verified step-up PINs.
   - Card 4: `SUSPENDED / LOCKED` $\rightarrow$ Inactive accounts.
2. **Action Drawers**:
   - `[ + Add Staff ]` $\rightarrow$ User invite and role permission assignment drawer.
   - `[ Audit Security ]` $\rightarrow$ Export access and permission logs.

### Phase 6: Automated Testing, QA & Final Verification
1. **Widget & Unit Tests**:
   - Test KPI card tap interactions and verify that table filters respond instantly.
   - Test drawer opening and closing transitions.
   - Test mobile phone screen responsiveness (375px width safety).
2. **Static Code Health**:
   - Run `flutter analyze` $\rightarrow$ 0 errors, 0 warnings across the entire repository.
   - Run `flutter test` $\rightarrow$ 100% test pass rate across all suites.
