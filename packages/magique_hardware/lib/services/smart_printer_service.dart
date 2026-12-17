// Smart Cross-Platform Thermal Printer & Auto-Failover Engine
// Supports Desktop (Windows, macOS, Linux), Mobile (Android, iOS), and Web.
// Automatically discovers local hardware, checks connection health, and fails over
// to paired idle printers with live step-by-step progress feedback.

import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:magique_core/core/models/app_models.dart';
import 'industrial_label_service.dart';
import 'network_printer_service.dart';

enum SmartPrintStage {
  detecting,
  probingPrimary,
  failover,
  printing,
  success,
  fallbackPdf,
  failed,
}

class SmartPrintResult {
  final bool isSuccess;
  final String message;
  final String printerName;
  final bool wasFailover;
  final SmartPrintStage stage;

  const SmartPrintResult({
    required this.isSuccess,
    required this.message,
    required this.printerName,
    this.wasFailover = false,
    required this.stage,
  });
}

class SmartPrinterService {
  static const String _prefKeyLastPrinter = 'magique_last_printer_target';
  static const String _prefKeyLastPrinterName = 'magique_last_printer_name';

  static String? _cachedLastTarget;
  static String? _cachedLastName;

  /// Loads the previously successful printer from persistent storage
  static Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _cachedLastTarget = prefs.getString(_prefKeyLastPrinter);
      _cachedLastName = prefs.getString(_prefKeyLastPrinterName);
    } catch (_) {}
  }

  /// Remembers the successful printer
  static Future<void> _saveSuccessfulPrinter(String target, String name) async {
    _cachedLastTarget = target;
    _cachedLastName = name;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefKeyLastPrinter, target);
      await prefs.setString(_prefKeyLastPrinterName, name);
    } catch (_) {}
  }

  /// Intelligently prints a 50mm × 50mm sticker with live status callbacks and auto-failover
  static Future<SmartPrintResult> printSticker({
    required BuildContext context,
    required AssetItem asset,
    AssetStickerOptions options = const AssetStickerOptions(),
    int copies = 1,
    void Function(String message, SmartPrintStage stage)? onProgress,
  }) async {
    final sw = Localizations.localeOf(context).languageCode == 'sw';

    // ── STAGE 1: HARDWARE DETECTION ──
    onProgress?.call(
      sw ? 'Inatambua printa zilizounganishwa...' : 'Detecting connected printers...',
      SmartPrintStage.detecting,
    );
    await Future.delayed(const Duration(milliseconds: 200));

    if (_cachedLastTarget == null) {
      await init();
    }

    List<LocalPrinterInfo> discovered = [];
    try {
      discovered = await NetworkPrinterService.discoverLocalPrinters();
    } catch (_) {}

    // Web Platform or Empty Local Discovery: Route to Universal Vector Print
    if (kIsWeb) {
      onProgress?.call(
        sw ? 'Inafungua dirisha la kuchapa la kivinjari...' : 'Opening system print spooler...',
        SmartPrintStage.fallbackPdf,
      );
      try {
        final pdfBytes = await IndustrialLabelService.generateStickerPdfBytes(
          [asset],
          IndustrialLabelFormat.square50,
          options: options,
        );
        await Printing.layoutPdf(
          name: '${asset.displayTag}_50x50.pdf',
          onLayout: (_) async => pdfBytes,
        );
        return SmartPrintResult(
          isSuccess: true,
          message: sw ? 'Stika imetumwa kwenye printa ya mtandao/kivinjari' : 'Sticker sent to web print spooler',
          printerName: 'Web Spooler',
          stage: SmartPrintStage.success,
        );
      } catch (e) {
        return SmartPrintResult(
          isSuccess: false,
          message: e.toString(),
          printerName: 'Web Spooler',
          stage: SmartPrintStage.failed,
        );
      }
    }

    // ── STAGE 2: CHECK PRIMARY / LAST-USED PRINTER ──
    String? selectedTarget = _cachedLastTarget;
    String selectedName = _cachedLastName ?? (sw ? 'Printa Kuu' : 'Primary Printer');
    bool wasFailover = false;

    bool primaryIsHealthy = false;
    if (selectedTarget != null && selectedTarget.isNotEmpty) {
      onProgress?.call(
        sw ? 'Inakagua hali ya $selectedName...' : 'Testing status of $selectedName...',
        SmartPrintStage.probingPrimary,
      );
      primaryIsHealthy = await NetworkPrinterService.testConnection(
        ipAddress: selectedTarget,
        timeout: const Duration(milliseconds: 1400),
      );
    }

    // ── STAGE 3: AUTO-FAILOVER TO PAIRED IDLE PRINTER IF PRIMARY IS OFFLINE ──
    if (!primaryIsHealthy) {
      onProgress?.call(
        sw
            ? 'Printa kuu haipatikani. Inatafuta printa ya akiba iliyo wazi...'
            : 'Primary printer offline. Searching idle backup printer...',
        SmartPrintStage.failover,
      );
      await Future.delayed(const Duration(milliseconds: 250));

      // Filter candidate label & receipt printers
      final candidatePrinters = NetworkPrinterService.filterForDeviceType(discovered, 'LabelPrinter');
      final fallbackReceipt = NetworkPrinterService.filterForDeviceType(discovered, 'ReceiptPrinter');
      final allCandidates = [...candidatePrinters, ...fallbackReceipt];

      LocalPrinterInfo? activeBackup;
      for (final candidate in allCandidates) {
        if (candidate.connectionTarget == selectedTarget) continue;
        final isAlive = await NetworkPrinterService.testConnection(
          ipAddress: candidate.connectionTarget,
          timeout: const Duration(milliseconds: 1200),
        );
        if (isAlive) {
          activeBackup = candidate;
          break;
        }
      }

      if (activeBackup != null) {
        wasFailover = true;
        selectedTarget = activeBackup.connectionTarget;
        selectedName = activeBackup.name;
        onProgress?.call(
          sw
              ? 'Imehamishiwa kwenye printa ya akiba: $selectedName'
              : 'Switched to idle backup: $selectedName',
          SmartPrintStage.failover,
        );
        await Future.delayed(const Duration(milliseconds: 300));
      }
    }

    // ── STAGE 4: TRANSMIT PAYLOAD OR GRACEFUL PDF FALLBACK ──
    if (selectedTarget != null && selectedTarget.isNotEmpty) {
      onProgress?.call(
        sw
            ? 'Inatuma amri za 50mm TSPL kwenye $selectedName...'
            : 'Transmitting 50mm TSPL payload to $selectedName...',
        SmartPrintStage.printing,
      );

      final tsplPayload = IndustrialLabelService.generateTspl(
        asset,
        IndustrialLabelFormat.square50,
        options: options,
      );

      // Repeat print command for copies
      final fullPayload = copies > 1 ? '$tsplPayload\nPRINT $copies\n' : '$tsplPayload\nPRINT 1\n';

      final printResult = await NetworkPrinterService.printDirectToNetwork(
        ipAddress: selectedTarget,
        rawData: fullPayload,
        timeout: const Duration(seconds: 4),
      );

      if (printResult.isSuccess) {
        await _saveSuccessfulPrinter(selectedTarget, selectedName);
        onProgress?.call(
          sw ? 'Stika imechapwa kikamilifu!' : 'Sticker printed successfully!',
          SmartPrintStage.success,
        );
        return SmartPrintResult(
          isSuccess: true,
          message: wasFailover
              ? (sw
                  ? 'Printa kuu haikuwa hewani. Imechapwa kupitia $selectedName!'
                  : 'Primary offline. Auto-routed & printed on $selectedName!')
              : (sw ? 'Imechapwa kwenye $selectedName' : 'Printed on $selectedName'),
          printerName: selectedName,
          wasFailover: wasFailover,
          stage: SmartPrintStage.success,
        );
      }
    }

    // ── STAGE 5: RESILIENT OS SYSTEM SPOOLER FALLBACK ──
    // If no direct hardware printer responded, NEVER fail the user: open OS print dialog (Android/iOS/Desktop)
    onProgress?.call(
      sw ? 'Inafungua huduma ya kuchapa ya simu/kompyuta...' : 'Routing to OS print spooler...',
      SmartPrintStage.fallbackPdf,
    );

    try {
      final pdfBytes = await IndustrialLabelService.generateStickerPdfBytes(
        [asset],
        IndustrialLabelFormat.square50,
        options: options,
      );
      await Printing.layoutPdf(
        name: '${asset.displayTag}_50x50.pdf',
        onLayout: (_) async => pdfBytes,
      );
      return SmartPrintResult(
        isSuccess: true,
        message: sw ? 'Stika imetumwa kwenye mfumo wa kuchapa' : 'Sticker sent to system print service',
        printerName: 'OS Spooler',
        wasFailover: true,
        stage: SmartPrintStage.success,
      );
    } catch (e) {
      return SmartPrintResult(
        isSuccess: false,
        message: e.toString(),
        printerName: 'None',
        stage: SmartPrintStage.failed,
      );
    }
  }
}
