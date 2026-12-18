# Bar offline till

The offline till is available in the native POS app. Web clients use online operations.
Each counter needs one registered device and each participating employee needs an
active, accepted duty at that counter.

## Setup

1. Open **Offline till** on the designated device and copy its device ID.
2. Configure the API setting `BarOffline:Devices:<station-guid>` to that ID.
   In environment variables use `BarOffline__Devices__<station-guid>`.
   Keep the existing JWT signing secret consistent across API replicas.
3. While connected, each employee signs in, opens **Shift**, and selects
   **Enroll offline till** on their accepted assignment. Enter their own PIN.
4. Repeat for the collector, cashier and bartender on the same device.
   Enrollment downloads the counter catalog and a signed grant, expiring at
   the end of the duty or after eight hours, whichever comes first.
5. Open **Offline till** from the POS home or sign-in screen. Select the
   employee and enter their PIN for each action. Create an order, collect
   cash, submit the handover, have the cashier count and confirm, then
   issue the drinks.

## Recovery

The till stores its journal using platform secure storage. It retains
acknowledged entries. Open the till after reconnecting and sign into an
authorized venue account. It retries pending entries while open, or use
the sync button. Entries are replayed in order. The server checks the signed
grant, duty, role and counter, and commits each operation with its unique
receipt record.

Sync must occur within 24 hours after the grant expires. A rejected entry
remains in the journal and stops later entries from syncing. A manager
must reconcile the physical cash and stock against the server before
resolving a conflict. Keep the device and its secure storage intact.
Device loss, keychain reset, expired grants and clock changes require
manual reconciliation. Keep numbered paper receipts available for outages
that exceed the authorized window.

Offline authorization assumes a trusted, managed device. A compromised
device or deliberately altered local clock can undermine local PIN and
timestamp checks. Use device encryption, screen locks and restricted
physical access. Revoke the configured device ID if it is lost.
