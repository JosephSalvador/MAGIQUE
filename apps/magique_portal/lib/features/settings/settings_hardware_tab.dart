import 'package:flutter/material.dart';
import 'package:magique_core/core/localization/app_strings.dart';
import 'package:magique_core/core/models/app_models.dart';
import 'package:magique_core/core/models/settings_models.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_core/core/state/app_state.dart';
import 'package:magique_hardware/services/esc_pos_receipt_service.dart';
import 'package:magique_hardware/services/hardware_scanner_service.dart';
import 'package:magique_hardware/services/industrial_label_service.dart';
import 'package:magique_hardware/services/network_printer_service.dart';
import 'package:magique_hardware/services/workstation_hardware_store.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ui/core/utils/responsive.dart';
import 'package:magique_ui/shared/design_system/magique_ui_components.dart';
import 'package:magique_ui/shared/widgets/common_widgets.dart';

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
  final Set<String> _testingDevices = {};
  bool _showTechnicalSetup = false;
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
    final sw = widget.state.isSwahili;
    if (mounted) setState(() => _isDiscovering = true);
    final found = await NetworkPrinterService.discoverLocalPrinters();
    if (!mounted) return;

    setState(() {
      _discoveredDevices = found;
      _isDiscovering = false;
    });

    if (!silent) {
      _showSnack(
        found.isEmpty
            ? (sw ? 'Hakuna vifaa vilivyopatikana' : 'No devices found')
            : (sw ? 'Vifaa ${found.length} vimepatikana' : '${found.length} devices found'),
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
    return '${d.name}$suffix';
  }

  Future<void> _saveWorkstation() async {
    final sw = widget.state.isSwahili;
    setState(() => _isSavingLocal = true);
    final updated = _config.copyWith(
      stationName: _stationCtrl.text.trim().isEmpty ? 'Workstation' : _stationCtrl.text.trim(),
    );
    await WorkstationHardwareStore.instance.save(updated);
    if (!mounted) return;
    setState(() {
      _config = updated;
      _isSavingLocal = false;
    });
    _showSnack(sw ? 'Vifaa vimehifadhiwa' : 'Hardware saved');
  }

  Future<void> _testReceiptPrinter({bool pingOnly = false, bool drawerOnly = false}) async {
    final sw = widget.state.isSwahili;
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
        _receiptFeedback = ok
            ? (sw ? 'Imeunganishwa' : 'Connected')
            : (sw ? 'Haikujibu' : 'Not responding');
      });
      return;
    }

    if (drawerOnly) {
      final res = await NetworkPrinterService.kickCashDrawer(target: target);
      if (!mounted) return;
      setState(() {
        _isTestingReceipt = false;
        _receiptFeedbackOk = res.isSuccess;
        _receiptFeedback = res.isSuccess ? (sw ? 'Droo imefunguka' : 'Drawer opened') : res.message;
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
      _receiptFeedback = res.isSuccess ? (sw ? 'Risiti imechapishwa' : 'Test printed') : res.message;
    });
  }

  Future<void> _testLabelPrinter() async {
    final sw = widget.state.isSwahili;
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
      name: 'Test Tag',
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
      _labelFeedback = res.isSuccess ? (sw ? 'Stika imechapishwa' : 'Label printed') : res.message;
    });
  }

  Future<void> _testRegisteredDevice(HardwareDeviceRecord device) async {
    final sw = widget.state.isSwahili;
    if (_testingDevices.contains(device.id)) return;
    setState(() => _testingDevices.add(device.id));
    try {
      final request = await ApiService.printerTestRequest('devices/${device.id}');
      final id = request['id']?.toString();
      if (id == null) throw Exception(request['error'] ?? 'Request failed');
      String status = 'Pending';
      for (int i = 0; i < 15 && mounted; i++) {
        await Future<void>.delayed(const Duration(seconds: 4));
        if (!mounted) return;
        final result = await ApiService.printerTestRequest(id, get: true);
        status = result['status']?.toString() ?? 'Failed';
        if (status != 'Pending' && status != 'Printing') break;
      }
      if (!mounted) return;
      widget.onDevicesChanged();
      _showSnack(status == 'Succeeded'
          ? (sw ? 'Test imetumwa kwa printer ya ${device.name}. Hakiki karatasi.' : 'Test sent to ${device.name}. Check the paper.')
          : status == 'TimedOut' || status == 'Pending' || status == 'Printing'
              ? (sw ? 'POS haikujibu. Hakiki terminal na network.' : 'POS did not respond. Check terminal and network.')
              : (sw ? 'Test imeshindwa. Hakiki printer na POS.' : 'Test failed. Check printer and POS.'),
          isError: status != 'Succeeded');
    } catch (_) {
      if (mounted) _showSnack(sw ? 'Imeshindwa kuanzisha test.' : 'Could not start test.', isError: true);
    } finally {
      if (mounted) setState(() => _testingDevices.remove(device.id));
    }
  }

  void _showDeviceModal({HardwareDeviceRecord? existing}) {
    final sw = widget.state.isSwahili;
    final s = AppStrings.of(widget.state.currentLanguage);
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final notesCtrl = TextEditingController(text: existing?.notes ?? '');

    String selectedBuId = existing?.businessUnitId ??
        widget.state.currentPersona.businessUnitId ??
        (widget.state.businessUnits.isNotEmpty ? widget.state.businessUnits.first.id : '');
    String deviceType = existing?.deviceType ?? 'ReceiptPrinter';
    String protocol = existing?.protocol ?? 'EscPos';
    String connectionType = existing?.connectionType ?? 'NetworkTcp';
    int port = existing?.port ?? 9100;
    int paperWidthMm = existing?.paperWidthMm ?? 58;
    bool autoCut = existing?.autoCut ?? true;
    bool openDrawer = existing?.openCashDrawerOnCash ?? false;
    bool showTechnicalInModal = false;
    bool saving = false;
    bool refreshing = false;
    String? err;

    List<LocalPrinterInfo> modalDevices = List<LocalPrinterInfo>.from(_discoveredDevices);
    List<LocalPrinterInfo> matchingFor(String kind) =>
        NetworkPrinterService.filterForDeviceType(modalDevices, kind);

    String? selectedTarget = existing?.connectionTarget;
    final initialMatches = matchingFor(deviceType);
    if (existing == null && (selectedTarget == null || !initialMatches.any((d) => d.connectionTarget == selectedTarget))) {
      selectedTarget = initialMatches.isNotEmpty ? initialMatches.first.connectionTarget : null;
      if (existing == null && initialMatches.isNotEmpty) {
        nameCtrl.text = initialMatches.first.name;
        protocol = initialMatches.first.suggestedProtocol;
        connectionType = initialMatches.first.connectionType;
      }
    }
    final targetCtrl = TextEditingController(text: selectedTarget ?? '');

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) {
          final candidates = matchingFor(deviceType);
          final selectedMachineDevice =
              selectedTarget != null ? _findByTarget(candidates, selectedTarget!) : null;
          final effectiveTarget = selectedMachineDevice?.connectionTarget;
              final isPrinter = deviceType == 'ReceiptPrinter' || deviceType == 'LabelPrinter';

          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            title: Row(
              children: [
                Expanded(
                  child: Text(
                    existing == null
                        ? (sw ? 'Ongeza Kifaa' : 'Add Device')
                        : (sw ? 'Hariri ${existing.deviceCode}' : 'Edit ${existing.deviceCode}'),
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                  ),
                ),
                IconButton(
                  tooltip: s.refreshLabel,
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
              width: Responsive.dialogWidth(ctx, maxWidth: 440),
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
                        decoration: InputDecoration(labelText: sw ? 'Kampuni' : 'Company'),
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
                      decoration: InputDecoration(labelText: sw ? 'Aina ya Kifaa' : 'Device Type'),
                      items: [
                        DropdownMenuItem(value: 'ReceiptPrinter', child: Text(sw ? 'Printa ya Risiti' : 'Receipt Printer')),
                        DropdownMenuItem(value: 'LabelPrinter', child: Text(sw ? 'Printa ya Stika' : 'Label Printer')),
                        DropdownMenuItem(value: 'BarcodeScanner', child: Text(sw ? 'Skani ya Stika' : 'Barcode Scanner')),
                        DropdownMenuItem(value: 'CashDrawer', child: Text(sw ? 'Droo ya Pesa' : 'Cash Drawer')),
                      ],
                      onChanged: (v) => setDlg(() {
                        deviceType = v ?? deviceType;
                        final nextMatches = matchingFor(deviceType);
                        selectedTarget = nextMatches.isNotEmpty ? nextMatches.first.connectionTarget : null;
                        targetCtrl.text = selectedTarget ?? '';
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

                    if (candidates.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.dangerRedBg,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.dangerRed.withValues(alpha: 0.35)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.usb_off_rounded, size: 18, color: AppColors.dangerRed),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                sw ? 'Hakuna kifaa kilichounganishwa' : 'No matching device found',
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
                        decoration: InputDecoration(labelText: sw ? 'Kifaa Kilichopo' : 'Detected Device'),
                        items: candidates
                            .map((d) => DropdownMenuItem(
                                  value: d.connectionTarget,
                                  child: Text(_formatDeviceLabel(d), overflow: TextOverflow.ellipsis),
                                ))
                            .toList(),
                        onChanged: (v) => setDlg(() {
                          selectedTarget = v;
                          targetCtrl.text = v ?? '';
                          final chosen = v != null ? _findByTarget(candidates, v) : null;
                          if (chosen != null) {
                            connectionType = chosen.connectionType;
                            if (existing == null) nameCtrl.text = chosen.name;
                            protocol = chosen.suggestedProtocol;
                          }
                        }),
                      ),

                    if (isPrinter) ...[
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        key: ValueKey('connection_$connectionType'),
                        initialValue: ['NetworkTcp', 'WindowsSpooler', 'SerialCom'].contains(connectionType)
                            ? connectionType : 'NetworkTcp',
                        decoration: InputDecoration(labelText: sw ? 'Muunganisho' : 'Connection'),
                        items: const [
                          DropdownMenuItem(value: 'NetworkTcp', child: Text('Network TCP')),
                          DropdownMenuItem(value: 'WindowsSpooler', child: Text('Windows printer')),
                          DropdownMenuItem(value: 'SerialCom', child: Text('Serial COM')),
                        ],
                        onChanged: (v) => setDlg(() => connectionType = v ?? connectionType),
                      ),
                      TextFormField(
                        controller: targetCtrl,
                        decoration: InputDecoration(labelText: sw ? 'IP / jina la printer / COM' : 'IP / printer name / COM'),
                        onChanged: (v) => setDlg(() => selectedTarget = v.trim()),
                      ),
                      if (connectionType == 'NetworkTcp')
                        TextFormField(
                          initialValue: '$port',
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: 'TCP port'),
                          onChanged: (v) => port = int.tryParse(v) ?? 0,
                        ),
                    ],
                    const SizedBox(height: 12),
                    TextField(
                      controller: nameCtrl,
                      decoration: InputDecoration(
                        labelText: sw ? 'Jina la Kifaa' : 'Device Name',
                        hintText: sw ? 'mf. Printa ya Kaunta' : 'e.g. Counter Printer',
                      ),
                    ),
                    const SizedBox(height: 8),

                    // Collapsed Technical Setup
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      title: Text(
                        s.technicalSetup,
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.primaryBlue),
                      ),
                      value: showTechnicalInModal,
                      onChanged: (v) => setDlg(() => showTechnicalInModal = v),
                    ),
                    if (showTechnicalInModal) ...[
                      if (deviceType == 'ReceiptPrinter' || deviceType == 'LabelPrinter') ...[
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: DropdownButtonFormField<String>(
                                isExpanded: true,
                                initialValue: protocol,
                                decoration: InputDecoration(labelText: sw ? 'Itifaki' : 'Protocol'),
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
                                decoration: InputDecoration(labelText: sw ? 'Upana (mm)' : 'Width (mm)'),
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
                          title: Text(sw ? 'Kata karatasi' : 'Auto-cut', style: const TextStyle(fontSize: 13)),
                          value: autoCut,
                          onChanged: (v) => setDlg(() => autoCut = v),
                        ),
                        SwitchListTile.adaptive(
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          title: Text(sw ? 'Fungua droo' : 'Open cash drawer', style: const TextStyle(fontSize: 13)),
                          value: openDrawer,
                          onChanged: (v) => setDlg(() => openDrawer = v),
                        ),
                      ],
                      const SizedBox(height: 8),
                      TextField(
                        controller: notesCtrl,
                        decoration: InputDecoration(labelText: sw ? 'Maelezo' : 'Notes'),
                      ),
                    ],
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
                child: Text(s.cancelLabel),
              ),
              ElevatedButton(
                onPressed: (saving || (isPrinter
                    ? selectedTarget == null || selectedTarget!.isEmpty ||
                        (connectionType == 'NetworkTcp' && (port < 1 || port > 65535))
                    : selectedMachineDevice == null))
                    ? null
                    : () async {
                        final label = nameCtrl.text.trim().isEmpty
                            ? (selectedMachineDevice?.name ?? selectedTarget!)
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
                          connectionType: isPrinter ? connectionType : selectedMachineDevice!.connectionType,
                          connectionTarget: isPrinter ? selectedTarget! : selectedMachineDevice!.connectionTarget,
                          port: isPrinter && connectionType == 'NetworkTcp' ? port : null,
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
                          _showSnack(sw ? 'Kifaa kimehifadhiwa' : 'Device saved');
                        } else {
                          setDlg(() {
                            saving = false;
                            err = res['error']?.toString() ?? (sw ? 'Imeshindikana' : 'Save failed');
                          });
                        }
                      },
                child: Text(saving ? '...' : s.saveLabel),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _deleteDevice(HardwareDeviceRecord device) async {
    final sw = widget.state.isSwahili;
    final s = AppStrings.of(widget.state.currentLanguage);
    final deleted = await MagiqueStepUpPinDialog.show<bool>(
      context: context,
      title: sw ? 'Ondoa Kifaa' : 'Remove Device',
      isSwahili: sw,
      authorizerLabel: widget.state.currentPersona.name,
      accentColor: AppColors.dangerRed,
      icon: Icons.delete_outline_rounded,
      summaryReceipt: {
        sw ? 'Kifaa' : 'Device': device.name,
        sw ? 'Namba' : 'Code': device.deviceCode,
      },
      onAuthorize: (pin) async {
        final res = await ApiService.deleteHardwareDevice(device.id, pin: pin);
        if (res['success'] == true) {
          return const StepUpAuthOutcome<bool>(success: true, data: true);
        }
        return StepUpAuthOutcome<bool>(
          success: false,
          error: res['error']?.toString() ?? s.pinInvalidMsg,
        );
      },
    );

    if (deleted == true && mounted) {
      widget.onDevicesChanged();
      _showSnack(sw ? 'Kifaa kimeondolewa' : 'Device removed');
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

  (String, TrafficLightTone) _receiptStatus(bool sw, String? selectedTarget, List<LocalPrinterInfo> candidates) {
    if (_isDiscovering || _isTestingReceipt) {
      return (sw ? 'Inakagua' : 'Checking', TrafficLightTone.amber);
    }
    if (_receiptFeedback != null && !_receiptFeedbackOk) {
      return (sw ? 'Tatizo' : 'Error', TrafficLightTone.red);
    }
    if (_receiptFeedback != null && _receiptFeedbackOk) {
      return (sw ? 'Imeunganishwa' : 'Connected', TrafficLightTone.green);
    }
    if (selectedTarget != null) {
      return (sw ? 'Tayari' : 'Ready', TrafficLightTone.green);
    }
    if (candidates.isNotEmpty) {
      return (sw ? 'Inasubiri' : 'Standby', TrafficLightTone.amber);
    }
    return (sw ? 'Haiko Hewani' : 'Offline', TrafficLightTone.red);
  }

  (String, TrafficLightTone) _labelStatus(bool sw, String? selectedTarget, List<LocalPrinterInfo> candidates) {
    if (_isDiscovering || _isTestingLabel) {
      return (sw ? 'Inakagua' : 'Checking', TrafficLightTone.amber);
    }
    if (_labelFeedback != null && !_labelFeedbackOk) {
      return (sw ? 'Tatizo' : 'Error', TrafficLightTone.red);
    }
    if (selectedTarget != null) {
      return (sw ? 'Tayari' : 'Ready', TrafficLightTone.green);
    }
    if (candidates.isNotEmpty) {
      return (sw ? 'Inasubiri' : 'Standby', TrafficLightTone.amber);
    }
    return (sw ? 'Haiko Hewani' : 'Offline', TrafficLightTone.red);
  }

  (String, TrafficLightTone) _scannerStatus(bool sw, String? selectedTarget) {
    if (_isDiscovering) {
      return (sw ? 'Inakagua' : 'Checking', TrafficLightTone.amber);
    }
    if (!_config.scannerEnabled) {
      return (sw ? 'Haiko Hewani' : 'Offline', TrafficLightTone.red);
    }
    if (_lastLiveScan != null || selectedTarget != null) {
      return (sw ? 'Tayari' : 'Ready', TrafficLightTone.green);
    }
    return (sw ? 'Inasubiri' : 'Standby', TrafficLightTone.amber);
  }

  @override
  Widget build(BuildContext context) {
    final sw = widget.state.isSwahili;
    final s = AppStrings.of(widget.state.currentLanguage);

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

    final receiptStatus = _receiptStatus(sw, selectedReceiptTarget, receiptPrinters);
    final labelStatus = _labelStatus(sw, selectedLabelTarget, labelPrinters);
    final scannerStatus = _scannerStatus(sw, selectedScannerTarget);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ── SECTION 1: THIS WORKSTATION ──
        _SectionCard(
          title: sw ? 'Kituo Hiki' : 'This Workstation',
          trailing: OutlinedButton.icon(
            onPressed: _isDiscovering ? null : () => _discoverMachineHardware(),
            icon: _isDiscovering
                ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.refresh_rounded, size: 16),
            label: Text(_isDiscovering ? (sw ? 'Inatafuta...' : 'Scanning...') : s.refreshLabel),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _stationCtrl,
                decoration: InputDecoration(
                  labelText: sw ? 'Jina la Kituo' : 'Station Name',
                  hintText: sw ? 'mf. Kaunta Kuu' : 'e.g. Main Counter',
                ),
              ),

              const SizedBox(height: 18),
              const Divider(height: 1, color: AppColors.borderLight),
              const SizedBox(height: 16),

              // ── RECEIPT PRINTER ─────────────────────────────
              Row(
                children: [
                  const Icon(Icons.receipt_long_rounded, size: 18, color: AppColors.primaryBlue),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      sw ? 'Printa ya Risiti' : 'Receipt Printer',
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                    ),
                  ),
                  MagiqueStatusBadge.trafficLight(status: receiptStatus.$1, tone: receiptStatus.$2),
                ],
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String?>(
                key: ValueKey('receipt_dd_${receiptPrinters.length}_$selectedReceiptTarget'),
                isExpanded: true,
                initialValue: selectedReceiptTarget,
                decoration: InputDecoration(
                  labelText: sw ? 'Chagua Printa' : 'Select Printer',
                  hintText: receiptPrinters.isEmpty
                      ? (sw ? 'Hakuna printa' : 'No printer found')
                      : (sw ? 'Chagua printa' : 'Choose printer'),
                ),
                items: receiptPrinters.isEmpty
                    ? const []
                    : [
                        DropdownMenuItem<String?>(
                          value: null,
                          child: Text(sw ? 'Haijachaguliwa' : 'Not set', style: const TextStyle(color: AppColors.textMuted)),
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
              const SizedBox(height: 10),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SegmentedButton<int>(
                    segments: const [
                      ButtonSegment(value: 58, label: Text('58 mm')),
                      ButtonSegment(value: 80, label: Text('80 mm')),
                    ],
                    selected: {_config.receiptPaperWidthMm == 80 ? 80 : 58},
                    onSelectionChanged: (sel) => setState(() => _config = _config.copyWith(receiptPaperWidthMm: sel.first)),
                  ),
                  OutlinedButton.icon(
                    onPressed: (_isTestingReceipt || selectedReceiptTarget == null)
                        ? null
                        : () => _testReceiptPrinter(pingOnly: true),
                    icon: const Icon(Icons.wifi_tethering_rounded, size: 16),
                    label: Text(sw ? 'Unganisha' : 'Connect'),
                  ),
                  OutlinedButton.icon(
                    onPressed: (_isTestingReceipt || selectedReceiptTarget == null)
                        ? null
                        : () => _testReceiptPrinter(),
                    icon: const Icon(Icons.print_rounded, size: 16),
                    label: Text(_isTestingReceipt ? '...' : (sw ? 'Chapa' : 'Print')),
                  ),
                ],
              ),
              if (_receiptFeedback != null) ...[
                const SizedBox(height: 6),
                Text(
                  _receiptFeedback!,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: _receiptFeedbackOk ? AppColors.successGreen : AppColors.dangerRed,
                  ),
                ),
              ],

              const SizedBox(height: 18),
              const Divider(height: 1, color: AppColors.borderLight),
              const SizedBox(height: 16),

              // ── LABEL PRINTER ───────────────────────────────
              Row(
                children: [
                  const Icon(Icons.label_outline_rounded, size: 18, color: AppColors.primaryBlue),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      sw ? 'Printa ya Stika' : 'Label Printer',
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                    ),
                  ),
                  MagiqueStatusBadge.trafficLight(status: labelStatus.$1, tone: labelStatus.$2),
                ],
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String?>(
                key: ValueKey('label_dd_${labelPrinters.length}_$selectedLabelTarget'),
                isExpanded: true,
                initialValue: selectedLabelTarget,
                decoration: InputDecoration(
                  labelText: sw ? 'Chagua Printa' : 'Select Printer',
                  hintText: labelPrinters.isEmpty
                      ? (sw ? 'Hakuna printa' : 'No printer found')
                      : (sw ? 'Chagua printa' : 'Choose printer'),
                ),
                items: labelPrinters.isEmpty
                    ? const []
                    : [
                        DropdownMenuItem<String?>(
                          value: null,
                          child: Text(sw ? 'Haijachaguliwa' : 'Not set', style: const TextStyle(color: AppColors.textMuted)),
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
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      isExpanded: true,
                      initialValue: [48, 50, 58, 100].contains(_config.labelWidthMm) ? _config.labelWidthMm : 50,
                      decoration: InputDecoration(labelText: sw ? 'Ukubwa' : 'Tag Size'),
                      items: const [
                        DropdownMenuItem(value: 50, child: Text('50×50 mm', overflow: TextOverflow.ellipsis)),
                        DropdownMenuItem(value: 48, child: Text('48×25 mm', overflow: TextOverflow.ellipsis)),
                        DropdownMenuItem(value: 58, child: Text('58×40 mm', overflow: TextOverflow.ellipsis)),
                        DropdownMenuItem(value: 100, child: Text('100×150 mm', overflow: TextOverflow.ellipsis)),
                      ],
                      onChanged: (v) => setState(() => _config = _config.copyWith(labelWidthMm: v)),
                    ),
                  ),
                  const SizedBox(width: 12),
                  SizedBox(
                    height: 48,
                    child: OutlinedButton.icon(
                      onPressed: (_isTestingLabel || selectedLabelTarget == null) ? null : _testLabelPrinter,
                      icon: const Icon(Icons.qr_code_2_rounded, size: 16),
                      label: Text(_isTestingLabel ? '...' : (sw ? 'Chapa' : 'Print')),
                    ),
                  ),
                ],
              ),
              if (_labelFeedback != null) ...[
                const SizedBox(height: 6),
                Text(
                  _labelFeedback!,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: _labelFeedbackOk ? AppColors.successGreen : AppColors.dangerRed,
                  ),
                ),
              ],

              const SizedBox(height: 18),
              const Divider(height: 1, color: AppColors.borderLight),
              const SizedBox(height: 16),

              // ── BARCODE SCANNER ─────────────────────────────
              Row(
                children: [
                  const Icon(Icons.qr_code_scanner_rounded, size: 18, color: AppColors.primaryBlue),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      sw ? 'Skani ya Stika' : 'Barcode Scanner',
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                    ),
                  ),
                  MagiqueStatusBadge.trafficLight(status: scannerStatus.$1, tone: scannerStatus.$2),
                  const SizedBox(width: 8),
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
                  labelText: sw ? 'Chagua Skani' : 'Select Scanner',
                  hintText: scanners.isEmpty
                      ? (sw ? 'Hakuna skani' : 'No scanner found')
                      : (sw ? 'Chagua skani' : 'Choose scanner'),
                ),
                items: scanners.isEmpty
                    ? const []
                    : [
                        DropdownMenuItem<String?>(
                          value: null,
                          child: Text(sw ? 'Haijachaguliwa' : 'Not set', style: const TextStyle(color: AppColors.textMuted)),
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
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _lastLiveScan != null ? AppColors.successGreenBg : AppColors.subtleSurface,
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
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _lastLiveScan != null
                                ? (sw ? 'Imeskaniwa: $_lastLiveScan' : 'Captured: $_lastLiveScan')
                                : (sw ? 'Tayari kuskani' : 'Ready to scan'),
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: _lastLiveScan != null ? AppColors.textPrimary : AppColors.textSecondary,
                            ),
                          ),
                          if (_lastLiveScanTime != null && _lastLiveScanLatencyMs != null)
                            Text(
                              '$_lastLiveScanLatencyMs ms',
                              style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                            ),
                        ],
                      ),
                    ),
                    OutlinedButton(
                      onPressed: () => HardwareScannerService.instance.simulateScan('MQ-TEST-0042'),
                      child: Text(sw ? 'Jaribu' : 'Test'),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),
              const Divider(height: 1, color: AppColors.borderLight),

              // ── TECHNICAL SETUP (COLLAPSED BY DEFAULT) ───────
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: Text(
                  s.technicalSetup,
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.primaryBlue),
                ),
                value: _showTechnicalSetup,
                onChanged: (v) => setState(() => _showTechnicalSetup = v),
              ),
              if (_showTechnicalSetup) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 16,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Switch.adaptive(
                          value: _config.receiptAutoCut,
                          onChanged: (v) => setState(() => _config = _config.copyWith(receiptAutoCut: v)),
                        ),
                        Text(sw ? 'Kata karatasi' : 'Auto-cut', style: const TextStyle(fontSize: 13)),
                      ],
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Switch.adaptive(
                          value: _config.receiptOpenCashDrawer,
                          onChanged: (v) => setState(() => _config = _config.copyWith(receiptOpenCashDrawer: v)),
                        ),
                        Text(sw ? 'Fungua droo' : 'Open drawer', style: const TextStyle(fontSize: 13)),
                      ],
                    ),
                    OutlinedButton.icon(
                      onPressed: (_isTestingReceipt || selectedReceiptTarget == null)
                          ? null
                          : () => _testReceiptPrinter(drawerOnly: true),
                      icon: const Icon(Icons.point_of_sale_rounded, size: 16),
                      label: Text(sw ? 'Jaribu Droo' : 'Test Drawer'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: _config.labelProtocol,
                  decoration: InputDecoration(labelText: sw ? 'Itifaki ya Stika' : 'Label Protocol'),
                  items: const [
                    DropdownMenuItem(value: 'Tspl', child: Text('TSPL', overflow: TextOverflow.ellipsis)),
                    DropdownMenuItem(value: 'Zpl', child: Text('ZPL', overflow: TextOverflow.ellipsis)),
                    DropdownMenuItem(value: 'Pdf', child: Text('PDF', overflow: TextOverflow.ellipsis)),
                  ],
                  onChanged: (v) => setState(() => _config = _config.copyWith(labelProtocol: v)),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Text(
                      '${sw ? "Kasi" : "Burst"}: ${_config.scannerBurstMs} ms',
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
              ],

              const SizedBox(height: 14),
              Align(
                alignment: Alignment.centerRight,
                child: ElevatedButton.icon(
                  onPressed: _isSavingLocal ? null : _saveWorkstation,
                  icon: const Icon(Icons.save_rounded, size: 16),
                  label: Text(_isSavingLocal ? '...' : s.saveLabel),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),

        // ── SECTION 2: COMPANY HARDWARE REGISTRY ─────────────────
        _SectionCard(
          title: sw ? 'Vifaa vya Kampuni' : 'Company Devices',
          trailing: widget.capabilities.canManageHardwareRegistry
              ? ElevatedButton.icon(
                  onPressed: () => _showDeviceModal(),
                  icon: const Icon(Icons.add_rounded, size: 16),
                  label: Text(sw ? 'Ongeza Kifaa' : 'Add Device'),
                )
              : null,
          child: widget.devices.isEmpty
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: Text(
                    sw ? 'Hakuna vifaa vilivyosajiliwa' : 'No devices added',
                    style: const TextStyle(color: AppColors.textMuted, fontSize: 13),
                  ),
                )
              : Column(
                  children: [
                    for (int i = 0; i < widget.devices.length; i++) ...[
                      _HardwareDeviceRow(
                        device: widget.devices[i],
                        sw: sw,
                        canManage: widget.capabilities.canManageHardwareRegistry,
                        onTest: widget.capabilities.canManageHardwareRegistry &&
                            !_testingDevices.contains(widget.devices[i].id) &&
                            (widget.devices[i].deviceType == 'ReceiptPrinter' ||
                             widget.devices[i].deviceType == 'LabelPrinter')
                            ? () => _testRegisteredDevice(widget.devices[i]) : null,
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
  final bool sw;
  final bool canManage;
  final VoidCallback? onTest;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _HardwareDeviceRow({
    required this.device,
    required this.sw,
    required this.canManage,
    required this.onTest,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final hasTested = device.lastTestStatus != null && device.lastTestStatus!.isNotEmpty;
    final statusOk = device.lastTestStatus?.startsWith('OK') == true;
    final tone = !hasTested
        ? TrafficLightTone.amber
        : (statusOk ? TrafficLightTone.green : TrafficLightTone.red);
    final statusText = !hasTested
        ? (sw ? 'Inasubiri' : 'Standby')
        : (statusOk ? (sw ? 'Tayari' : 'Ready') : (sw ? 'Haiko Hewani' : 'Offline'));

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: tone.background,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              device.deviceType == 'BarcodeScanner'
                  ? Icons.qr_code_scanner_rounded
                  : (device.deviceType == 'LabelPrinter' ? Icons.label_outline_rounded : Icons.print_outlined),
              size: 18,
              color: tone.foreground,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        device.name,
                        style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    MagiqueStatusBadge.trafficLight(status: statusText, tone: tone),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  '${device.deviceCode} · ${device.businessUnitName}',
                  style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
          OutlinedButton(
            onPressed: onTest,
            child: Text(sw ? 'Test Print' : 'Test Print'),
          ),
          if (canManage) ...[
            IconButton(
              tooltip: sw ? 'Hariri' : 'Edit',
              icon: const Icon(Icons.edit_outlined, size: 18, color: AppColors.textSecondary),
              onPressed: onEdit,
            ),
            IconButton(
              tooltip: sw ? 'Ondoa' : 'Remove',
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
  final Widget? trailing;
  final Widget child;

  const _SectionCard({
    required this.title,
    this.trailing,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: const BorderSide(color: AppColors.borderLight),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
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
    ),
    );
  }
}
