# Hardware Peripherals, Printing & Offline Sync Specification
## Magique Business Operating System (MBOS)

| Document Control Field | Value |
| :--- | :--- |
| **Document ID** | `DOC-MBOS-007` |
| **Document Title** | Hardware Peripherals, Printing & Offline Sync Specification |
| **Version** | `2.0.0` |
| **Status** | `Approved — Official Baseline` |
| **Classification** | `Confidential / Internal Engineering & IT Operations` |
| **SDLC Phase** | `Phase 2: Peripheral Interface & Field Resilience Design` |
| **Effective Date** | `2026-11-24` |
| **Prepared By** | `Client Platform & Hardware Integration Team` |
| **Parent Document** | [`DOC-MBOS-000` — Master System Documentation](../PROJECT_DOCUMENTATION.md) |

---

## 1. Overview

MBOS operates in physically demanding enterprise environments — equipment warehouses, live concert loading docks, hospitality bars, and front-desk billing stations. This specification documents the architecture and protocols governing:
1. **Workstation & Centralized Hardware Registry**
2. **Zero-Click USB/Bluetooth HID Barcode & 2D QR Scanner Interception**
3. **Industrial Asset Label & Sticker Generation Engine (TSPL / ZPL / PDF / HTML)**
4. **ESC/POS Thermal Receipt & Cash Drawer Control Engine**
5. **CSV Data Export & Offline-First Field Sync Queue**

---

## 2. Workstation Hardware Binding Architecture

Hardware management spans two coordinated layers:

1. **Centralized Server Registry (`HardwareDevice` entity & `/api/v1/settings/hardware`):**
   - Managed by authorized roles (`hardware:registry-manage`), associating physical printers and scanners with a `BusinessUnitId` and `LocationId`, including device type, connection type, target address/name, port, paper/label dimensions, protocol, auto-cut, cash drawer kick flags, and test print telemetry (`POST /api/v1/settings/hardware/{id}/test-result`).
2. **Local Workstation Binding (`WorkstationHardwareConfig` in `lib/core/services/workstation_hardware_store.dart`):**
   - Persisted locally on each workstation (native storage on Windows/Mobile; stubbed safely on Web) so each desk/terminal explicitly binds only to real locally detected or networked devices:
     - **Receipt Printer:** `WindowsSpooler` or `SerialCom` / TCP `9100`, 58mm or 80mm paper width, auto-cut, cash drawer pulse on cash payment.
     - **Asset Label Printer:** `Tspl`, `Zpl`, or `Pdf` protocol with configurable width/height mm (default `50mm × 50mm`).
     - **Laser / 2D Barcode Gun:** USB HID / Bluetooth keyboard wedge toggle and burst interval calibration (`25ms–250ms`, default `85ms`).

---

## 3. Zero-Click Hardware Barcode Scanner Engine

*Implementation:* `HardwareScannerService` (`lib/core/services/hardware_scanner_service.dart`)

### 3.1 Operational Principle
Industrial USB HID and Bluetooth laser/2D scanners (Honeywell, Zebra, Netum, Eyoyo, Datalogic) emulate keyboards and transmit barcode payloads in rapid machine bursts followed by `Enter`/`Return`. `HardwareScannerService` registers a global `HardwareKeyboard` handler so storekeepers can scan gear **anywhere in the app without clicking into a text field**.

### 3.2 Burst Detection Algorithm
| Parameter | Value / Rule |
| :--- | :--- |
| **Default Burst Threshold** | `defaultMaxBurstIntervalMs = 85ms` (runtime configurable `25ms–250ms`) |
| **Minimum Barcode Length** | `minBarcodeLength = 3` characters |
| **Recognized Magique Prefixes** | `MQ-`, `AST-`, `DEV-` (bypass strict inter-key count if length $\ge 3$) |
| **End-of-Transmission (EOT)** | `LogicalKeyboardKey.enter` or `numpadEnter` — consumed (`return true`) so focused UI buttons are never accidentally clicked |
| **Telemetry Notifiers** | `lastScannedBarcode` and `lastScanLatencyMs` (`ValueNotifier`) for live diagnostics in Settings |
| **Testability** | `simulateScan(barcode, latencyMs)` enables automated integration tests and camera modal bridging |

---

## 4. Industrial Asset Label & Sticker Engine

*Implementation:* `IndustrialLabelService` (`lib/core/services/industrial_label_service.dart`)

### 4.1 Supported Industrial Label Formats
| Enum Key | Label Name | Dimensions | Primary Use Case |
| :--- | :--- | :--- | :--- |
| `square50` | Square 50mm × 50mm | `50mm × 50mm` | Primary square thermal roll asset sticker (Hybrid QR+1D or QR Hero mode) |
| `kd582Mini` | KD582 Mini Sticker | `48mm × 25mm` | Compact 58mm thermal roll equipment stickers |
| `compactHardware` | Compact Hardware Tag | `50mm × 25mm` (2" × 1") | Laptops, microphones, small adapters |
| `standardEquipment` | Standard Equipment Tag | `58mm × 40mm` (2.25" × 1.5") | Cameras, lenses, audio consoles |
| `flightCaseMaster` | Flight Case Road Master | `100mm × 150mm` (4" × 6") | Road trunks, speaker cabinets, flight cases |
| `cableWrap` | Cable Wrap Tag | `38mm × 15mm` (1.5" × 0.6") | Bulk cables, looms, connectors |
| `gatePassReceipt` | Concert Gate Pass Slip | `80mm × 120mm` | Continuous 80mm roll equipment dispatch gate pass |

### 4.2 Layout Modes & Output Protocols
- **Square 50mm Modes (`Square50LayoutMode`):**
  - `hybrid`: Combines 2D QR (smartphone camera) + 1D Barcode (handheld laser gun).
  - `qrHero`: Large scannable QR hero layout (Rentman / Cheqroom style).
- **Customization (`AssetStickerOptions`):** Toggleable item name, serial number, category, short-tag vs. full-code payload, custom property footer (default `PROPERTY OF MAGIQUE GROUP`), and ASCII-safe thermal footer sanitization.
- **Multi-Protocol Rendering:** Generates native **TSPL** (TSC/Xprinter/Rongta), **ZPL** (Zebra), vector **PDF** (`pdf` / `printing` packages), and browser **HTML** print output (`web_print_web.dart`).

---

## 5. ESC/POS Thermal Receipt & Cash Drawer Engine

*Implementation:* `EscPosReceiptService` (`lib/core/services/esc_pos_receipt_service.dart`) & `NetworkPrinterService` (`network_printer_native.dart` / `network_printer_service.dart`)

- **Compatible Hardware:** Standard ESC/POS thermal printers (Epson, Rongta, Xprinter, Citizen, Star, Bixolon).
- **Paper Width Profiles:** `width80mm` (48 columns) and `width58mm` (32 columns).
- **Command Capabilities:**
  - Printer initialization (`0x1B 0x40`), alignment, bold, double height/width text sizing.
  - Bilingual English & Kiswahili invoice/receipt rendering (`AppLanguage`).
  - Automatic paper feed and full/partial cut (`0x1D 0x56 0x42 0x00`).
  - **RJ11/RJ12 Cash Drawer Kick Pulse:** Supports both Pin 2 (`0x1B 0x70 0x00 0x19 0xFA`) and Pin 5 (`0x1B 0x70 0x01 0x19 0xFA`) triggers.
- **Transport Channels (Windows/Native):** Direct Windows Print Spooler raw byte injection (`test_spooler.ps1` / native Win32 spooler) and raw TCP port `9100` socket transmission.

---

## 6. Offline-First Field Sync Queue & CSV Export

### 6.1 Offline Sync Queue (`OfflineSyncQueue`)
*Implementation:* `lib/core/services/offline_sync_queue.dart`

Designed for live concert truck loading and basement storage zones with intermittent network coverage:
- **Supported Queued Operations (`OfflineActionType`):** `dispatch`, `checkin`, `quickRegister`.
- **Auto-Sync Loop:** Background `Timer.periodic` attempts queue flush every **45 seconds** whenever `pendingCount > 0` and no sync is currently running.
- **Fault Isolation:** Failed items increment `retryAttempts`, capture `lastError`, and remain queued without blocking subsequent successful operations.

### 6.2 CSV Data Export (`CsvExportService`)
*Implementation:* `lib/core/services/csv_export_service.dart` — Provides structured RFC-4180 CSV export of operational tables (assets, invoices, audit records) for external accounting and management reporting.

---

## 7. Related Official Documents

- [`DOC-MBOS-002` — System Architecture Design](./02_SYSTEM_ARCHITECTURE_DESIGN.md)
- [`DOC-MBOS-004` — API Interface Specification](./04_API_INTERFACE_SPECIFICATION.md)
- [`DOC-MBOS-006` — Operational Modules & SOPs](./06_OPERATIONAL_MODULES_AND_SOPS.md)
- [`DOC-MBOS-009` — QA & Testing Strategy](./09_QUALITY_ASSURANCE_AND_TESTING_STRATEGY.md)

---

## 8. Revision History

| Version | Date | Author | Summary of Changes |
| :--- | :--- | :--- | :--- |
| `1.0.0` | `2026-11-24` | Client Platform Team | Initial official hardware peripherals, thermal/label printing, barcode scanner, and offline sync specification. |
