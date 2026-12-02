import 'package:flutter/material.dart';
import 'package:magique_core/core/models/app_models.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_hardware/services/esc_pos_receipt_service.dart';
import 'package:magique_hardware/services/hardware_scanner_service.dart';
import 'package:magique_hardware/services/industrial_label_service.dart';
import 'package:magique_hardware/services/network_printer_service.dart';
import 'package:magique_hardware/services/workstation_hardware_store.dart';
import 'package:magique_core/core/state/app_state.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ui/core/utils/responsive.dart';
import 'package:magique_ui/shared/widgets/common_widgets.dart';
import 'package:magique_core/core/models/settings_models.dart';

class SettingsHardwareTab extends StatefulWidget {
  final AppState state;
  final SettingsCapabilities capabilities;
  final List<HardwareDeviceRecord> devices;
  final VoidCallback onDevicesChanged;

  const SettingsHardwareTab({
    super.key,
    required this.state,
    required this.capabilities,
    required this.devices,
    required this.onDevicesChanged,
  });

  @override
  State<SettingsHardwareTab> createState() => _SettingsHardwareTabState();
}

class _SettingsHardwareTabState extends State<SettingsHardwareTab> {
  static const _scannerListenerId = 'settings_hardware_live_test_pad';

  WorkstationHardwareConfig _config = WorkstationHardwareStore.instance.config.value;
  late final TextEditingController _stationCtrl;

  List<LocalPrinterInfo> _discoveredDevices = const [];
  bool _isDiscovering = true;
  bool _isSavingLocal = false;
  bool _isTestingReceipt = false;
  bool _isTestingLabel = false;
  String? _receiptFeedback;
  bool _receiptFeedbackOk = true;
  String? _labelFeedback;
  bool _labelFeedbackOk = true;

  String? _lastLiveScan;
  int? _lastLiveScanLatencyMs;
  DateTime? _lastLiveScanTime;

  @override
  void initState() {
    super.initState();
    _stationCtrl = TextEditingController(text: _config.stationName);

    WorkstationHardwareStore.instance.load().then((loaded) {
      if (!mounted) return;
      setState(() {
        _config = loaded;
        _stationCtrl.text = loaded.stationName;
      });
    });

    HardwareScannerService.instance.registerListener(_scannerListenerId, _onBarcodeScanned);
    _discoverMachineHardware(silent: true);
  }

  @override
  void dispose() {
    HardwareScannerService.instance.unregisterListener(_scannerListenerId);
    _stationCtrl.dispose();
    super.dispose();
  }

  void _onBarcodeScanned(String barcode) {
    if (!mounted) return;
    setState(() {
      _lastLiveScan = barcode;
      _lastLiveScanLatencyMs = HardwareScannerService.instance.lastScanLatencyMs.value;
      _lastLiveScanTime = DateTime.now();
    });
  }

  Future<void> _discoverMachineHardware({bool silent = false}) async {
    if (mounted) setState(() => _isDiscovering = true);
    final found = await NetworkPrinterService.discoverLocalPrinters();
    if (!mounted) return;

    // Keep only selections that actually exist on this computer
    final receiptCandidates = NetworkPrinterService.filterForDeviceType(found, 'ReceiptPrinter');
    final labelCandidates = NetworkPrinterService.filterForDeviceType(found, 'LabelPrinter');
    final scannerCandidates = NetworkPrinterService.filterForDeviceType(found, 'BarcodeScanner');

    final validReceipt = receiptCandidates.any((d) => d.connectionTarget == _config.receiptTarget);
    final validLabel = labelCandidates.any((d) => d.connectionTarget == _config.labelTarget);
    final validScanner = scannerCandidates.any((d) => d.connectionTarget == _config.scannerTarget);

    setState(() {
      _discoveredDevices = found;
      _isDiscovering = false;
      _config = _config.copyWith(
        receiptTarget: validReceipt ? _config.receiptTarget : '',
        receiptPrinterName: validReceipt ? _config.receiptPrinterName : '',
        labelTarget: validLabel ? _config.labelTarget : '',
        labelPrinterName: validLabel ? _config.labelPrinterName : '',
        scannerTarget: validScanner ? _config.scannerTarget : '',
        scannerName: validScanner ? _config.scannerName : '',
      );
    });

    if (!silent) {
      _showSnack(
        found.isEmpty
            ? 'No printers, COM ports, or scanners detected on this computer.'
            : 'Detected ${found.length} device(s) on this computer.',
        isError: found.isEmpty,
      );
    }
  }

  LocalPrinterInfo? _findByTarget(List<LocalPrinterInfo> list, String target) {
    for (final d in list) {
      if (d.connectionTarget == target) return d;
    }
    return null;
  }

  String _formatDeviceLabel(LocalPrinterInfo d) {
    final suffix = d.portName.isNotEmpty ? ' · ${d.portName}' : '';
    final tag = d.deviceKind == 'LabelPrinter'
        ? ' [Label]'
        : (d.deviceKind == 'ReceiptPrinter'
            ? ' [Receipt]'
            : (d.deviceKind == 'SerialPort' ? ' [COM]' : ''));
    return '${d.name}$tag$suffix';
  }

  Future<void> _saveWorkstation() async {
    setState(() => _isSavingLocal = true);
    final updated = _config.copyWith(
      stationName: _stationCtrl.text.trim().isEmpty ? 'Primary Workstation' : _stationCtrl.text.trim(),
    );
    await WorkstationHardwareStore.instance.save(updated);
    if (!mounted) return;
    setState(() {
      _config = updated;
      _isSavingLocal = false;
    });
    _showSnack('Workstation hardware selection saved.');
  }

  Future<void> _testReceiptPrinter({bool pingOnly = false, bool drawerOnly = false}) async {
    final target = _config.receiptTarget.trim();
    if (target.isEmpty) return;

    setState(() {
      _isTestingReceipt = true;
      _receiptFeedback = null;
    });

    if (pingOnly) {
      final ok = await NetworkPrinterService.testConnection(ipAddress: target);
      if (!mounted) return;
      setState(() {
        _isTestingReceipt = false;
        _receiptFeedbackOk = ok;
        _receiptFeedback = ok ? 'Connected: ${_config.receiptPrinterName}' : 'Printer not responding.';
      });
      return;
    }

    if (drawerOnly) {
      final res = await NetworkPrinterService.kickCashDrawer(target: target);
      if (!mounted) return;
      setState(() {
        _isTestingReceipt = false;
        _receiptFeedbackOk = res.isSuccess;
        _receiptFeedback = res.isSuccess ? 'Cash drawer pulse sent.' : res.message;
      });
      return;
    }

    final bytes = EscPosReceiptService.buildTestReceiptBytes(
      companyName: widget.state.currentPersona.businessUnitName ?? 'MAGIQUE GROUP',
      stationName: _stationCtrl.text.trim().isEmpty ? 'Workstation' : _stationCtrl.text.trim(),
      printerName: _config.receiptPrinterName.isNotEmpty ? _config.receiptPrinterName : target,
      width: _config.receiptPaperWidthMm == 80 ? ReceiptPaperWidth.width80mm : ReceiptPaperWidth.width58mm,
      kickDrawer: _config.receiptOpenCashDrawer,
      autoCut: _config.receiptAutoCut,
    );

    final res = await NetworkPrinterService.printDirectToNetwork(
      ipAddress: target,
      rawBytes: bytes,
    );
    if (!mounted) return;
    setState(() {
      _isTestingReceipt = false;
      _receiptFeedbackOk = res.isSuccess;
      _receiptFeedback = res.isSuccess ? 'Test receipt printed (${res.bytesSent} bytes).' : res.message;
    });
  }

  Future<void> _testLabelPrinter() async {
    final target = _config.labelTarget.trim();
    if (target.isEmpty) return;

    setState(() {
      _isTestingLabel = true;
      _labelFeedback = null;
    });

    final sampleAsset = AssetItem(
      id: 'test-sticker',
      businessUnitName: widget.state.currentPersona.businessUnitName ?? 'Magique Group',
      code: 'MQ-TEST-001',
      shortTag: 'MQ-0001',
      name: 'Printer Calibration Tag',
      serialNumber: 'SN-TEST-50X50',
      category: 'Hardware Test',
      status: 'Available',
      valueTzs: 0,
    );

    final format = _config.labelWidthMm == 48
        ? IndustrialLabelFormat.kd582Mini
        : (_config.labelWidthMm == 58
            ? IndustrialLabelFormat.standardEquipment
            : (_config.labelWidthMm == 100
                ? IndustrialLabelFormat.flightCaseMaster
                : IndustrialLabelFormat.square50));

    final raw = _config.labelProtocol == 'Zpl'
        ? IndustrialLabelService.generateZpl(sampleAsset, format)
        : IndustrialLabelService.generateTspl(sampleAsset, format);

    final res = await NetworkPrinterService.printDirectToNetwork(
      ipAddress: target,
      rawData: raw,
    );

    if (!mounted) return;
    setState(() {
      _isTestingLabel = false;
      _labelFeedbackOk = res.isSuccess;
      _labelFeedback = res.isSuccess
          ? 'Test ${format.widthMm.toInt()}×${format.heightMm.toInt()}mm label sent (${res.bytesSent} bytes).'
          : res.message;
    });
  }

  Future<void> _testRegisteredDevice(HardwareDeviceRecord device) async {
    final ok = await NetworkPrinterService.testConnection(
      ipAddress: device.connectionTarget,
      port: device.port ?? 9100,
    );
    await ApiService.recordHardwareTestResult(
      deviceId: device.id,
      isSuccess: ok,
      statusMessage: ok ? 'Connection verified' : 'Device unreachable',
    );
    widget.onDevicesChanged();
    _showSnack(
      ok ? '${device.name} is online.' : '${device.name} did not respond.',
      isError: !ok,
    );
  }

  void _showDeviceModal({HardwareDeviceRecord? existing}) {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final notesCtrl = TextEditingController(text: existing?.notes ?? '');

    String selectedBuId = existing?.businessUnitId ??
        widget.state.currentPersona.businessUnitId ??
        (widget.state.businessUnits.isNotEmpty ? widget.state.businessUnits.first.id : '');
    String deviceType = existing?.deviceType ?? 'ReceiptPrinter';
    String protocol = existing?.protocol ?? 'EscPos';
    int paperWidthMm = existing?.paperWidthMm ?? 58;
    bool autoCut = existing?.autoCut ?? true;
    bool openDrawer = existing?.openCashDrawerOnCash ?? false;
    bool saving = false;
    bool refreshing = false;
    String? err;

    List<LocalPrinterInfo> modalDevices = List<LocalPrinterInfo>.from(_discoveredDevices);
    List<LocalPrinterInfo> matchingFor(String kind) =>
        NetworkPrinterService.filterForDeviceType(modalDevices, kind);

    String? selectedTarget = existing?.connectionTarget;
    final initialMatches = matchingFor(deviceType);
    if (selectedTarget == null || !initialMatches.any((d) => d.connectionTarget == selectedTarget)) {
      selectedTarget = initialMatches.isNotEmpty ? initialMatches.first.connectionTarget : null;
      if (existing == null && initialMatches.isNotEmpty) {
        nameCtrl.text = initialMatches.first.name;
        protocol = initialMatches.first.suggestedProtocol;
      }
    }

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) {
          final candidates = matchingFor(deviceType);
          final selectedMachineDevice =
              selectedTarget != null ? _findByTarget(candidates, selectedTarget!) : null;
          final effectiveTarget = selectedMachineDevice?.connectionTarget;

          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            title: Row(
              children: [
                Expanded(
                  child: Text(
                    existing == null ? 'Register Computer Device' : 'Edit ${existing.deviceCode}',
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                  ),
                ),
                IconButton(
                  tooltip: 'Refresh devices from this computer',
                  onPressed: refreshing
                      ? null
                      : () async {
                          setDlg(() => refreshing = true);
                          final fresh = await NetworkPrinterService.discoverLocalPrinters();
                          if (!ctx.mounted) return;
                          setState(() => _discoveredDevices = fresh);
                          setDlg(() {
                            modalDevices = fresh;
                            refreshing = false;
                            final nextMatches = matchingFor(deviceType);
                            if (selectedTarget == null ||
                                !nextMatches.any((d) => d.connectionTarget == selectedTarget)) {
                              selectedTarget = nextMatches.isNotEmpty ? nextMatches.first.connectionTarget : null;
                              if (nextMatches.isNotEmpty && nameCtrl.text.trim().isEmpty) {
                                nameCtrl.text = nextMatches.first.name;
                              }
                            }
                          });
                        },
                  icon: refreshing
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.refresh_rounded, size: 19),
                ),
              ],
            ),
            content: SizedBox(
              width: Responsive.dialogWidth(ctx, maxWidth: 450),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (widget.capabilities.isGlobalScope && widget.state.businessUnits.isNotEmpty) ...[
                      DropdownButtonFormField<String>(
                        isExpanded: true,
                        initialValue: widget.state.businessUnits.any((b) => b.id == selectedBuId)
                            ? selectedBuId
                            : widget.state.businessUnits.first.id,
                        decoration: const InputDecoration(labelText: 'Company'),
                        items: widget.state.businessUnits
                            .map((b) => DropdownMenuItem(
                                  value: b.id,
                                  child: Text('${b.code} — ${b.name}', overflow: TextOverflow.ellipsis),
                                ))
                            .toList(),
                        onChanged: (v) => setDlg(() => selectedBuId = v ?? selectedBuId),
                      ),
                      const SizedBox(height: 12),
                    ],
                    DropdownButtonFormField<String>(
                      isExpanded: true,
                      initialValue: deviceType,
                      decoration: const InputDecoration(labelText: 'Device Type'),
                      items: const [
                        DropdownMenuItem(value: 'ReceiptPrinter', child: Text('Receipt Printer')),
                        DropdownMenuItem(value: 'LabelPrinter', child: Text('Label Printer')),
                        DropdownMenuItem(value: 'BarcodeScanner', child: Text('Barcode Scanner')),
                        DropdownMenuItem(value: 'CashDrawer', child: Text('Cash Drawer')),
                      ],
                      onChanged: (v) => setDlg(() {
                        deviceType = v ?? deviceType;
                        final nextMatches = matchingFor(deviceType);
                        selectedTarget = nextMatches.isNotEmpty ? nextMatches.first.connectionTarget : null;
                        if (nextMatches.isNotEmpty) {
                          if (existing == null) nameCtrl.text = nextMatches.first.name;
                          protocol = nextMatches.first.suggestedProtocol;
                        } else {
                          protocol = deviceType == 'LabelPrinter'
                              ? 'Tspl'
                              : (deviceType == 'BarcodeScanner' ? 'HidKeyboard' : 'EscPos');
                        }
                        if (deviceType == 'LabelPrinter') paperWidthMm = 50;
                        if (deviceType == 'ReceiptPrinter') paperWidthMm = 58;
                        err = null;
                      }),
                    ),
                    const SizedBox(height: 12),

                    // STRICT DROPDOWN ONLY — populated strictly from real hardware detected on this computer
                    if (candidates.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.warningBg,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.warningAmber.withValues(alpha: 0.35)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.usb_off_rounded, size: 18, color: AppColors.warningAmber),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'No ${_friendlyKindName(deviceType)} detected on this computer. Connect the device and click Refresh.',
                                style: const TextStyle(fontSize: 12.5, color: AppColors.textPrimary),
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      DropdownButtonFormField<String>(
                        key: ValueKey('modal_device_${deviceType}_${candidates.length}'),
                        isExpanded: true,
                        initialValue: effectiveTarget,
                        decoration: const InputDecoration(labelText: 'Device Available on This Computer'),
                        items: candidates
                            .map((d) => DropdownMenuItem(
                                  value: d.connectionTarget,
                                  child: Text(_formatDeviceLabel(d), overflow: TextOverflow.ellipsis),
                                ))
                            .toList(),
                        onChanged: (v) => setDlg(() {
                          selectedTarget = v;
                          final chosen = v != null ? _findByTarget(candidates, v) : null;
                          if (chosen != null) {
                            if (existing == null) nameCtrl.text = chosen.name;
                            protocol = chosen.suggestedProtocol;
                          }
                        }),
                      ),

                    const SizedBox(height: 12),
                    TextField(
                      controller: nameCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Display Label',
                        hintText: 'e.g. Bar Counter Receipt Printer',
                      ),
                    ),
                    if (deviceType == 'ReceiptPrinter' || deviceType == 'LabelPrinter') ...[
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              isExpanded: true,
                              initialValue: protocol,
                              decoration: const InputDecoration(labelText: 'Protocol'),
                              items: const [
                                DropdownMenuItem(value: 'EscPos', child: Text('ESC/POS')),
                                DropdownMenuItem(value: 'Tspl', child: Text('TSPL')),
                                DropdownMenuItem(value: 'Zpl', child: Text('ZPL')),
                                DropdownMenuItem(value: 'Pdf', child: Text('PDF')),
                              ],
                              onChanged: (v) => setDlg(() => protocol = v ?? protocol),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: DropdownButtonFormField<int>(
                              isExpanded: true,
                              initialValue: [48, 50, 58, 80, 100].contains(paperWidthMm) ? paperWidthMm : 58,
                              decoration: const InputDecoration(labelText: 'Width (mm)'),
                              items: const [
                                DropdownMenuItem(value: 48, child: Text('48 mm')),
                                DropdownMenuItem(value: 50, child: Text('50 mm')),
                                DropdownMenuItem(value: 58, child: Text('58 mm')),
                                DropdownMenuItem(value: 80, child: Text('80 mm')),
                                DropdownMenuItem(value: 100, child: Text('100 mm')),
                              ],
                              onChanged: (v) => setDlg(() => paperWidthMm = v ?? 58),
                            ),
                          ),
                        ],
                      ),
                    ],
                    if (deviceType == 'ReceiptPrinter') ...[
                      const SizedBox(height: 8),
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        title: const Text('Auto-cut paper', style: TextStyle(fontSize: 13)),
                        value: autoCut,
                        onChanged: (v) => setDlg(() => autoCut = v),
                      ),
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        title: const Text('Open cash drawer on cash receipt', style: TextStyle(fontSize: 13)),
                        value: openDrawer,
                        onChanged: (v) => setDlg(() => openDrawer = v),
                      ),
                    ],
                    const SizedBox(height: 8),
                    TextField(
                      controller: notesCtrl,
                      decoration: const InputDecoration(labelText: 'Notes (optional)'),
                    ),
                    if (err != null) ...[
                      const SizedBox(height: 10),
                      Text(err!, style: const TextStyle(color: AppColors.dangerRed, fontSize: 12.5)),
                    ],
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: saving ? null : () => Navigator.of(ctx).pop(),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: (saving || selectedMachineDevice == null)
                    ? null
                    : () async {
                        final label = nameCtrl.text.trim().isEmpty
                            ? selectedMachineDevice.name
                            : nameCtrl.text.trim();
                        setDlg(() {
                          saving = true;
                          err = null;
                        });
                        final res = await ApiService.upsertHardwareDevice(
                          id: existing?.id,
                          businessUnitId: selectedBuId,
                          name: label,
                          deviceType: deviceType,
                          connectionType: selectedMachineDevice.connectionType,
                          connectionTarget: selectedMachineDevice.connectionTarget,
                          paperWidthMm:
                              (deviceType == 'ReceiptPrinter' || deviceType == 'LabelPrinter') ? paperWidthMm : null,
                          labelHeightMm: deviceType == 'LabelPrinter' ? 50 : null,
                          protocol: deviceType == 'BarcodeScanner' ? 'HidKeyboard' : protocol,
                          autoCut: autoCut,
                          openCashDrawerOnCash: openDrawer,
                          notes: notesCtrl.text.trim().isEmpty ? null : notesCtrl.text.trim(),
                        );
                        if (!ctx.mounted) return;
                        if (res['success'] == true) {
                          Navigator.of(ctx).pop();
                          widget.onDevicesChanged();
                          _showSnack(existing == null ? 'Hardware device registered.' : 'Hardware device updated.');
                        } else {
                          setDlg(() {
                            saving = false;
                            err = res['error']?.toString() ?? 'Unable to save device.';
                          });
                        }
                      },
                child: Text(saving ? 'Saving...' : 'Save Device'),
              ),
            ],
          );
        },
      ),
    );
  }

  String _friendlyKindName(String deviceType) {
    switch (deviceType) {
      case 'ReceiptPrinter':
        return 'receipt printer';
      case 'LabelPrinter':
        return 'label printer';
      case 'BarcodeScanner':
        return 'barcode scanner';
      case 'CashDrawer':
        return 'receipt printer or serial port for a cash drawer';
      default:
        return 'device';
    }
  }

  Future<void> _deleteDevice(HardwareDeviceRecord device) async {
    final deleted = await MagiqueStepUpPinDialog.show<bool>(
      context: context,
      title: 'Authorize Device Removal',
      subtitle: 'Enter your 4-digit PIN to unpair and remove ${device.name}',
      authorizerLabel: widget.state.currentPersona.name,
      accentColor: AppColors.dangerRed,
      icon: Icons.delete_outline_rounded,
      summaryReceipt: {
        'Device': device.name,
        'Code': device.deviceCode,
        'Type': device.deviceType,
        'Target': device.connectionTarget,
      },
      onAuthorize: (pin) async {
        final res = await ApiService.deleteHardwareDevice(device.id, pin: pin);
        if (res['success'] == true) {
          return const StepUpAuthOutcome<bool>(success: true, data: true);
        }
        return StepUpAuthOutcome<bool>(
          success: false,
          error: res['error']?.toString() ?? 'Invalid Security PIN or insufficient permissions.',
        );
      },
    );

    if (deleted == true && mounted) {
      widget.onDevicesChanged();
      _showSnack('Device removed.');
    }
  }

  void _showSnack(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError ? AppColors.dangerRed : AppColors.successGreen,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final receiptPrinters = NetworkPrinterService.filterForDeviceType(_discoveredDevices, 'ReceiptPrinter');
    final labelPrinters = NetworkPrinterService.filterForDeviceType(_discoveredDevices, 'LabelPrinter');
    final scanners = NetworkPrinterService.filterForDeviceType(_discoveredDevices, 'BarcodeScanner');

    final selectedReceiptTarget = receiptPrinters.any((d) => d.connectionTarget == _config.receiptTarget)
        ? _config.receiptTarget
        : null;
    final selectedLabelTarget = labelPrinters.any((d) => d.connectionTarget == _config.labelTarget)
        ? _config.labelTarget
        : null;
    final selectedScannerTarget = scanners.any((d) => d.connectionTarget == _config.scannerTarget)
        ? _config.scannerTarget
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ── SECTION 1: THIS WORKSTATION (STRICT DROPDOWN SELECTION FROM COMPUTER) ──
        _SectionCard(
          title: 'This Workstation',
          subtitle: 'Select hardware currently connected or installed on this computer.',
          trailing: OutlinedButton.icon(
            onPressed: _isDiscovering ? null : () => _discoverMachineHardware(),
            icon: _isDiscovering
                ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.refresh_rounded, size: 16),
            label: Text(_isDiscovering ? 'Scanning...' : 'Refresh Devices'),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _stationCtrl,
                decoration: const InputDecoration(
                  labelText: 'Workstation Name',
                  hintText: 'e.g. Main Bar POS, Warehouse Dispatch Desk',
                ),
              ),

              const SizedBox(height: 20),
              const Divider(height: 1, color: AppColors.borderLight),
              const SizedBox(height: 18),

              // ── RECEIPT PRINTER (DROPDOWN ONLY) ─────────────────────────────
              const Text('Receipt Printer (POS & Billing)', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
              const SizedBox(height: 10),
              DropdownButtonFormField<String?>(
                key: ValueKey('receipt_dd_${receiptPrinters.length}_$selectedReceiptTarget'),
                isExpanded: true,
                initialValue: selectedReceiptTarget,
                decoration: InputDecoration(
                  labelText: 'Detected Receipt Printer',
                  hintText: receiptPrinters.isEmpty
                      ? 'No printers detected on this computer'
                      : 'Select a printer from this computer',
                ),
                items: receiptPrinters.isEmpty
                    ? const []
                    : [
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text('Not assigned', style: TextStyle(color: AppColors.textMuted)),
                        ),
                        ...receiptPrinters.map(
                          (d) => DropdownMenuItem<String?>(
                            value: d.connectionTarget,
                            child: Text(_formatDeviceLabel(d), overflow: TextOverflow.ellipsis),
                          ),
                        ),
                      ],
                onChanged: receiptPrinters.isEmpty
                    ? null
                    : (v) {
                        final chosen = v != null ? _findByTarget(receiptPrinters, v) : null;
                        setState(() {
                          _receiptFeedback = null;
                          _config = _config.copyWith(
                            receiptTarget: chosen?.connectionTarget ?? '',
                            receiptPrinterName: chosen?.name ?? '',
                            receiptConnectionType: chosen?.connectionType ?? 'WindowsSpooler',
                          );
                        });
                      },
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 18,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SegmentedButton<int>(
                    segments: const [
                      ButtonSegment(value: 58, label: Text('58 mm')),
                      ButtonSegment(value: 80, label: Text('80 mm')),
                    ],
                    selected: {_config.receiptPaperWidthMm == 80 ? 80 : 58},
                    onSelectionChanged: (s) => setState(() => _config = _config.copyWith(receiptPaperWidthMm: s.first)),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Switch.adaptive(
                        value: _config.receiptAutoCut,
                        onChanged: (v) => setState(() => _config = _config.copyWith(receiptAutoCut: v)),
                      ),
                      const Text('Auto-cut', style: TextStyle(fontSize: 13)),
                    ],
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Switch.adaptive(
                        value: _config.receiptOpenCashDrawer,
                        onChanged: (v) => setState(() => _config = _config.copyWith(receiptOpenCashDrawer: v)),
                      ),
                      const Text('Kick cash drawer', style: TextStyle(fontSize: 13)),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: (_isTestingReceipt || selectedReceiptTarget == null)
                        ? null
                        : () => _testReceiptPrinter(pingOnly: true),
                    icon: const Icon(Icons.wifi_tethering_rounded, size: 16),
                    label: const Text('Test Link'),
                  ),
                  OutlinedButton.icon(
                    onPressed: (_isTestingReceipt || selectedReceiptTarget == null)
                        ? null
                        : () => _testReceiptPrinter(),
                    icon: const Icon(Icons.receipt_long_rounded, size: 16),
                    label: Text(_isTestingReceipt ? 'Printing...' : 'Test Receipt'),
                  ),
                  OutlinedButton.icon(
                    onPressed: (_isTestingReceipt || selectedReceiptTarget == null)
                        ? null
                        : () => _testReceiptPrinter(drawerOnly: true),
                    icon: const Icon(Icons.point_of_sale_rounded, size: 16),
                    label: const Text('Open Cash Drawer'),
                  ),
                ],
              ),
              if (_receiptFeedback != null) ...[
                const SizedBox(height: 8),
                Text(
                  _receiptFeedback!,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    color: _receiptFeedbackOk ? AppColors.successGreen : AppColors.dangerRed,
                  ),
                ),
              ],

              const SizedBox(height: 22),
              const Divider(height: 1, color: AppColors.borderLight),
              const SizedBox(height: 18),

              // ── LABEL PRINTER (DROPDOWN ONLY) ───────────────────────────────
              const Text('Asset Sticker & Label Printer', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
              const SizedBox(height: 10),
              DropdownButtonFormField<String?>(
                key: ValueKey('label_dd_${labelPrinters.length}_$selectedLabelTarget'),
                isExpanded: true,
                initialValue: selectedLabelTarget,
                decoration: InputDecoration(
                  labelText: 'Detected Label Printer',
                  hintText: labelPrinters.isEmpty
                      ? 'No label printers detected on this computer'
                      : 'Select a label printer from this computer',
                ),
                items: labelPrinters.isEmpty
                    ? const []
                    : [
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text('Not assigned', style: TextStyle(color: AppColors.textMuted)),
                        ),
                        ...labelPrinters.map(
                          (d) => DropdownMenuItem<String?>(
                            value: d.connectionTarget,
                            child: Text(_formatDeviceLabel(d), overflow: TextOverflow.ellipsis),
                          ),
                        ),
                      ],
                onChanged: labelPrinters.isEmpty
                    ? null
                    : (v) {
                        final chosen = v != null ? _findByTarget(labelPrinters, v) : null;
                        setState(() {
                          _labelFeedback = null;
                          _config = _config.copyWith(
                            labelTarget: chosen?.connectionTarget ?? '',
                            labelPrinterName: chosen?.name ?? '',
                            labelConnectionType: chosen?.connectionType ?? 'WindowsSpooler',
                            labelProtocol: chosen?.suggestedProtocol == 'Zpl' ? 'Zpl' : _config.labelProtocol,
                          );
                        });
                      },
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      isExpanded: true,
                      initialValue: _config.labelProtocol,
                      decoration: const InputDecoration(labelText: 'Protocol'),
                      items: const [
                        DropdownMenuItem(value: 'Tspl', child: Text('TSPL (MHT / TSC)', overflow: TextOverflow.ellipsis)),
                        DropdownMenuItem(value: 'Zpl', child: Text('ZPL (Zebra)', overflow: TextOverflow.ellipsis)),
                        DropdownMenuItem(value: 'Pdf', child: Text('PDF Spooler', overflow: TextOverflow.ellipsis)),
                      ],
                      onChanged: (v) => setState(() => _config = _config.copyWith(labelProtocol: v)),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      isExpanded: true,
                      initialValue: [48, 50, 58, 100].contains(_config.labelWidthMm) ? _config.labelWidthMm : 50,
                      decoration: const InputDecoration(labelText: 'Sticker Size'),
                      items: const [
                        DropdownMenuItem(value: 50, child: Text('50×50 mm', overflow: TextOverflow.ellipsis)),
                        DropdownMenuItem(value: 48, child: Text('48×25 mm', overflow: TextOverflow.ellipsis)),
                        DropdownMenuItem(value: 58, child: Text('58×40 mm', overflow: TextOverflow.ellipsis)),
                        DropdownMenuItem(value: 100, child: Text('100×150 mm', overflow: TextOverflow.ellipsis)),
                      ],
                      onChanged: (v) => setState(() => _config = _config.copyWith(labelWidthMm: v)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  onPressed: (_isTestingLabel || selectedLabelTarget == null) ? null : _testLabelPrinter,
                  icon: const Icon(Icons.qr_code_2_rounded, size: 16),
                  label: Text(_isTestingLabel ? 'Sending...' : 'Test Sticker'),
                ),
              ),
              if (_labelFeedback != null) ...[
                const SizedBox(height: 8),
                Text(
                  _labelFeedback!,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    color: _labelFeedbackOk ? AppColors.successGreen : AppColors.dangerRed,
                  ),
                ),
              ],

              const SizedBox(height: 22),
              const Divider(height: 1, color: AppColors.borderLight),
              const SizedBox(height: 18),

              // ── BARCODE SCANNER (DROPDOWN ONLY + LIVE TEST PAD) ─────────────
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Barcode & QR Scanner', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                      SizedBox(height: 2),
                      Text(
                        'Pick a connected USB / Bluetooth scanner and test scanning live.',
                        style: TextStyle(fontSize: 12.5, color: AppColors.textMuted),
                      ),
                    ],
                  ),
                  Switch.adaptive(
                    value: _config.scannerEnabled,
                    onChanged: (v) {
                      setState(() => _config = _config.copyWith(scannerEnabled: v));
                      HardwareScannerService.instance.configure(enabled: v);
                    },
                  ),
                ],
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String?>(
                key: ValueKey('scanner_dd_${scanners.length}_$selectedScannerTarget'),
                isExpanded: true,
                initialValue: selectedScannerTarget,
                decoration: InputDecoration(
                  labelText: 'Detected Scanner on This Computer',
                  hintText: scanners.isEmpty
                      ? 'No barcode scanner detected on this computer'
                      : 'Select a connected scanner',
                ),
                items: scanners.isEmpty
                    ? const []
                    : [
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text('Not assigned', style: TextStyle(color: AppColors.textMuted)),
                        ),
                        ...scanners.map(
                          (d) => DropdownMenuItem<String?>(
                            value: d.connectionTarget,
                            child: Text(_formatDeviceLabel(d), overflow: TextOverflow.ellipsis),
                          ),
                        ),
                      ],
                onChanged: scanners.isEmpty
                    ? null
                    : (v) {
                        final chosen = v != null ? _findByTarget(scanners, v) : null;
                        setState(() {
                          _config = _config.copyWith(
                            scannerTarget: chosen?.connectionTarget ?? '',
                            scannerName: chosen?.name ?? '',
                          );
                        });
                      },
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Text(
                    'Burst window: ${_config.scannerBurstMs} ms',
                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: AppColors.textSecondary),
                  ),
                  Expanded(
                    child: Slider(
                      min: 35,
                      max: 150,
                      divisions: 23,
                      value: _config.scannerBurstMs.clamp(35, 150).toDouble(),
                      onChanged: _config.scannerEnabled
                          ? (v) {
                              final ms = v.round();
                              setState(() => _config = _config.copyWith(scannerBurstMs: ms));
                              HardwareScannerService.instance.configure(burstIntervalMs: ms);
                            }
                          : null,
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.subtleSurface,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: _lastLiveScan != null ? AppColors.successGreen.withValues(alpha: 0.4) : AppColors.borderLight,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      _lastLiveScan != null ? Icons.check_circle_rounded : Icons.qr_code_scanner_rounded,
                      color: _lastLiveScan != null ? AppColors.successGreen : AppColors.textMuted,
                      size: 20,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _lastLiveScan != null ? 'Captured: $_lastLiveScan' : 'Live Scan Test Pad — Pull trigger on any barcode',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: _lastLiveScan != null ? AppColors.textPrimary : AppColors.textSecondary,
                            ),
                          ),
                          if (_lastLiveScanTime != null)
                            Text(
                              'Latency: ${_lastLiveScanLatencyMs ?? 0} ms · ${_lastLiveScanTime!.toString().split(".").first}',
                              style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted),
                            ),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: () => HardwareScannerService.instance.simulateScan('MQ-TEST-0042'),
                      child: const Text('Simulate Scan'),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 18),
              Align(
                alignment: Alignment.centerRight,
                child: ElevatedButton.icon(
                  onPressed: _isSavingLocal ? null : _saveWorkstation,
                  icon: const Icon(Icons.save_rounded, size: 16),
                  label: Text(_isSavingLocal ? 'Saving...' : 'Save Workstation Settings'),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 20),

        // ── SECTION 2: COMPANY HARDWARE REGISTRY (POSTGRESQL) ─────────────────
        _SectionCard(
          title: 'Company Hardware Registry',
          subtitle: 'Devices registered from workstations across your company.',
          trailing: widget.capabilities.canManageHardwareRegistry
              ? ElevatedButton.icon(
                  onPressed: () => _showDeviceModal(),
                  icon: const Icon(Icons.add_rounded, size: 16),
                  label: const Text('Add Device'),
                )
              : null,
          child: widget.devices.isEmpty
              ? const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Text(
                    'No hardware devices registered yet.',
                    style: TextStyle(color: AppColors.textMuted, fontSize: 13),
                  ),
                )
              : Column(
                  children: [
                    for (int i = 0; i < widget.devices.length; i++) ...[
                      _HardwareDeviceRow(
                        device: widget.devices[i],
                        canManage: widget.capabilities.canManageHardwareRegistry,
                        onTest: () => _testRegisteredDevice(widget.devices[i]),
                        onEdit: () => _showDeviceModal(existing: widget.devices[i]),
                        onDelete: () => _deleteDevice(widget.devices[i]),
                      ),
                      if (i < widget.devices.length - 1) const Divider(height: 1, color: AppColors.borderLight),
                    ],
                  ],
                ),
        ),
      ],
    );
  }
}

class _HardwareDeviceRow extends StatelessWidget {
  final HardwareDeviceRecord device;
  final bool canManage;
  final VoidCallback onTest;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _HardwareDeviceRow({
    required this.device,
    required this.canManage,
    required this.onTest,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final statusOk = device.lastTestStatus?.startsWith('OK') == true;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: AppColors.primaryBlueTint,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              device.deviceType == 'BarcodeScanner'
                  ? Icons.qr_code_scanner_rounded
                  : (device.deviceType == 'LabelPrinter' ? Icons.label_outline_rounded : Icons.print_outlined),
              size: 18,
              color: AppColors.primaryBlue,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(device.name, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
                    const SizedBox(width: 8),
                    Text(
                      device.deviceCode,
                      style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  '${device.businessUnitName} · ${device.connectionType} (${device.connectionTarget}) · ${device.protocol}',
                  style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
                if (device.lastTestStatus != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    device.lastTestStatus!,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: statusOk ? AppColors.successGreen : AppColors.dangerRed,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ],
            ),
          ),
          TextButton(onPressed: onTest, child: const Text('Test')),
          if (canManage) ...[
            IconButton(
              tooltip: 'Edit',
              icon: const Icon(Icons.edit_outlined, size: 18, color: AppColors.textSecondary),
              onPressed: onEdit,
            ),
            IconButton(
              tooltip: 'Remove',
              icon: const Icon(Icons.delete_outline_rounded, size: 18, color: AppColors.dangerRed),
              onPressed: onDelete,
            ),
          ],
        ],
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final Widget child;

  const _SectionCard({
    required this.title,
    this.subtitle,
    this.trailing,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                    letterSpacing: -0.1,
                  ),
                ),
              ),
              if (trailing != null) trailing!,
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}
