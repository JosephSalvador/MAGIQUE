import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'hardware_scanner_service.dart';
import 'package:magique_core/core/services/workstation_storage_native.dart'
    if (dart.library.html) 'package:magique_core/core/services/workstation_storage_stub.dart';

/// Persisted per-workstation hardware binding (receipt printer, label printer, cash drawer, barcode scanner).
/// Only binds to real devices detected on this machine (empty string = not assigned).
class WorkstationHardwareConfig {
  final String stationName;
  final String? boundBusinessUnitId;
  final String? boundLocationId;
  final String? receiptDeviceId;
  final String? labelDeviceId;
  final Map<String, String> printRoutes;

  // Receipt Printer (ESC/POS)
  final String receiptPrinterName;
  final String receiptConnectionType; // WindowsSpooler | SerialCom
  final String receiptTarget;
  final int receiptPort;
  final int receiptPaperWidthMm; // 80 or 58
  final bool receiptAutoCut;
  final bool receiptOpenCashDrawer;

  // Asset Label Printer (TSPL / ZPL / PDF)
  final String labelPrinterName;
  final String labelConnectionType;
  final String labelTarget;
  final int labelPort;
  final int labelWidthMm;
  final int labelHeightMm;
  final String labelProtocol; // Tspl | Zpl | Pdf

  // Laser / 2D Barcode Gun (USB HID / Bluetooth Wedge)
  final String scannerName;
  final String scannerTarget;
  final bool scannerEnabled;
  final int scannerBurstMs;

  const WorkstationHardwareConfig({
    this.stationName = 'Primary Workstation',
    this.boundBusinessUnitId,
    this.boundLocationId,
    this.receiptDeviceId,
    this.labelDeviceId,
    this.printRoutes = const {},
    this.receiptPrinterName = '',
    this.receiptConnectionType = 'WindowsSpooler',
    this.receiptTarget = '',
    this.receiptPort = 9100,
    this.receiptPaperWidthMm = 80,
    this.receiptAutoCut = true,
    this.receiptOpenCashDrawer = false,
    this.labelPrinterName = '',
    this.labelConnectionType = 'WindowsSpooler',
    this.labelTarget = '',
    this.labelPort = 9100,
    this.labelWidthMm = 50,
    this.labelHeightMm = 50,
    this.labelProtocol = 'Tspl',
    this.scannerName = '',
    this.scannerTarget = '',
    this.scannerEnabled = true,
    this.scannerBurstMs = 85,
  });

  WorkstationHardwareConfig copyWith({
    String? stationName,
    String? boundBusinessUnitId,
    String? boundLocationId,
    String? receiptDeviceId,
    String? labelDeviceId,
    Map<String, String>? printRoutes,
    String? receiptPrinterName,
    String? receiptConnectionType,
    String? receiptTarget,
    int? receiptPort,
    int? receiptPaperWidthMm,
    bool? receiptAutoCut,
    bool? receiptOpenCashDrawer,
    String? labelPrinterName,
    String? labelConnectionType,
    String? labelTarget,
    int? labelPort,
    int? labelWidthMm,
    int? labelHeightMm,
    String? labelProtocol,
    String? scannerName,
    String? scannerTarget,
    bool? scannerEnabled,
    int? scannerBurstMs,
  }) {
    return WorkstationHardwareConfig(
      stationName: stationName ?? this.stationName,
      boundBusinessUnitId: boundBusinessUnitId ?? this.boundBusinessUnitId,
      boundLocationId: boundLocationId ?? this.boundLocationId,
      receiptDeviceId: receiptDeviceId ?? this.receiptDeviceId,
      labelDeviceId: labelDeviceId ?? this.labelDeviceId,
      printRoutes: printRoutes ?? this.printRoutes,
      receiptPrinterName: receiptPrinterName ?? this.receiptPrinterName,
      receiptConnectionType: receiptConnectionType ?? this.receiptConnectionType,
      receiptTarget: receiptTarget ?? this.receiptTarget,
      receiptPort: receiptPort ?? this.receiptPort,
      receiptPaperWidthMm: receiptPaperWidthMm ?? this.receiptPaperWidthMm,
      receiptAutoCut: receiptAutoCut ?? this.receiptAutoCut,
      receiptOpenCashDrawer: receiptOpenCashDrawer ?? this.receiptOpenCashDrawer,
      labelPrinterName: labelPrinterName ?? this.labelPrinterName,
      labelConnectionType: labelConnectionType ?? this.labelConnectionType,
      labelTarget: labelTarget ?? this.labelTarget,
      labelPort: labelPort ?? this.labelPort,
      labelWidthMm: labelWidthMm ?? this.labelWidthMm,
      labelHeightMm: labelHeightMm ?? this.labelHeightMm,
      labelProtocol: labelProtocol ?? this.labelProtocol,
      scannerName: scannerName ?? this.scannerName,
      scannerTarget: scannerTarget ?? this.scannerTarget,
      scannerEnabled: scannerEnabled ?? this.scannerEnabled,
      scannerBurstMs: scannerBurstMs ?? this.scannerBurstMs,
    );
  }

  Map<String, dynamic> toJson() => {
        'stationName': stationName,
        'boundBusinessUnitId': boundBusinessUnitId,
        'boundLocationId': boundLocationId,
        'receiptDeviceId': receiptDeviceId,
        'labelDeviceId': labelDeviceId,
        'printRoutes': printRoutes,
        'receiptPrinterName': receiptPrinterName,
        'receiptConnectionType': receiptConnectionType,
        'receiptTarget': receiptTarget,
        'receiptPort': receiptPort,
        'receiptPaperWidthMm': receiptPaperWidthMm,
        'receiptAutoCut': receiptAutoCut,
        'receiptOpenCashDrawer': receiptOpenCashDrawer,
        'labelPrinterName': labelPrinterName,
        'labelConnectionType': labelConnectionType,
        'labelTarget': labelTarget,
        'labelPort': labelPort,
        'labelWidthMm': labelWidthMm,
        'labelHeightMm': labelHeightMm,
        'labelProtocol': labelProtocol,
        'scannerName': scannerName,
        'scannerTarget': scannerTarget,
        'scannerEnabled': scannerEnabled,
        'scannerBurstMs': scannerBurstMs,
      };

  factory WorkstationHardwareConfig.fromJson(Map<String, dynamic> json) {
    return WorkstationHardwareConfig(
      stationName: (json['stationName'] ?? 'Primary Workstation').toString(),
      boundBusinessUnitId: json['boundBusinessUnitId']?.toString(),
      boundLocationId: json['boundLocationId']?.toString(),
      receiptDeviceId: json['receiptDeviceId']?.toString(),
      labelDeviceId: json['labelDeviceId']?.toString(),
      printRoutes: (json['printRoutes'] as Map?)?.map((k, v) => MapEntry(k.toString(), v.toString())) ?? const {},
      receiptPrinterName: (json['receiptPrinterName'] ?? '').toString(),
      receiptConnectionType: (json['receiptConnectionType'] ?? 'WindowsSpooler').toString(),
      receiptTarget: (json['receiptTarget'] ?? '').toString(),
      receiptPort: (json['receiptPort'] as num?)?.toInt() ?? 9100,
      receiptPaperWidthMm: (json['receiptPaperWidthMm'] as num?)?.toInt() ?? 80,
      receiptAutoCut: json['receiptAutoCut'] != false,
      receiptOpenCashDrawer: json['receiptOpenCashDrawer'] == true,
      labelPrinterName: (json['labelPrinterName'] ?? '').toString(),
      labelConnectionType: (json['labelConnectionType'] ?? 'WindowsSpooler').toString(),
      labelTarget: (json['labelTarget'] ?? '').toString(),
      labelPort: (json['labelPort'] as num?)?.toInt() ?? 9100,
      labelWidthMm: (json['labelWidthMm'] as num?)?.toInt() ?? 50,
      labelHeightMm: (json['labelHeightMm'] as num?)?.toInt() ?? 50,
      labelProtocol: (json['labelProtocol'] ?? 'Tspl').toString(),
      scannerName: (json['scannerName'] ?? '').toString(),
      scannerTarget: (json['scannerTarget'] ?? '').toString(),
      scannerEnabled: json['scannerEnabled'] != false,
      scannerBurstMs: (json['scannerBurstMs'] as num?)?.toInt() ?? 85,
    );
  }
}

class WorkstationHardwareStore {
  WorkstationHardwareStore._();
  static final WorkstationHardwareStore instance = WorkstationHardwareStore._();

  final ValueNotifier<WorkstationHardwareConfig> config = ValueNotifier(const WorkstationHardwareConfig());
  bool _loaded = false;
  Future<WorkstationHardwareConfig>? _loading;

  Future<WorkstationHardwareConfig> load() async {
    if (_loaded) return config.value;
    return _loading ??= _load();
  }

  Future<WorkstationHardwareConfig> _load() async {
    try {
      final raw = await platformReadWorkstationJson();
      if (raw != null && raw.trim().isNotEmpty) {
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        config.value = WorkstationHardwareConfig.fromJson(decoded);
      }
    } catch (_) {
      // Keep default config
    }
    _applyRuntimeSideEffects(config.value);
    _loaded = true;
    return config.value;
  }

  Future<void> save(WorkstationHardwareConfig next) async {
    config.value = next;
    _applyRuntimeSideEffects(next);
    await platformWriteWorkstationJson(const JsonEncoder.withIndent('  ').convert(next.toJson()));
  }

  void _applyRuntimeSideEffects(WorkstationHardwareConfig c) {
    HardwareScannerService.instance.configure(
      enabled: c.scannerEnabled,
      burstIntervalMs: c.scannerBurstMs,
    );
  }
}
