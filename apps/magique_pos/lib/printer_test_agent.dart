import 'dart:async';
import 'package:magique_core/magique_core.dart';
import 'package:magique_hardware/magique_hardware.dart';

/// Runs only on the POS bound to the registered printer.
class PrinterTestAgent {
  bool _busy = false;

  Future<void> _syncConfiguration(String id) async {
    final data = await ApiService.printerTestRequest('devices/$id/configuration', get: true);
    if (data['error'] != null || data['connectionTarget'] == null) return;
    final store = WorkstationHardwareStore.instance;
    final current = store.config.value;
    final target = data['connectionTarget'].toString();
    final type = data['connectionType'].toString();
    final port = (data['port'] as num?)?.toInt() ?? 9100;
    final width = (data['paperWidthMm'] as num?)?.toInt() ?? 58;
    if (data['deviceType'] == 'ReceiptPrinter') {
      final name = target.toLowerCase().startsWith('printer:') ? target.substring(8) : target;
      if (current.receiptTarget == target && current.receiptConnectionType == type &&
          current.receiptPort == port && current.receiptPaperWidthMm == width &&
          current.receiptAutoCut == (data['autoCut'] != false) &&
          current.receiptOpenCashDrawer == (data['openCashDrawerOnCash'] == true)) return;
      await store.save(current.copyWith(receiptTarget: target, receiptPrinterName: name,
        receiptConnectionType: type, receiptPort: port, receiptPaperWidthMm: width,
        receiptAutoCut: data['autoCut'] != false,
        receiptOpenCashDrawer: data['openCashDrawerOnCash'] == true));
    } else if (data['deviceType'] == 'LabelPrinter') {
      if (current.labelTarget == target && current.labelConnectionType == type &&
          current.labelPort == port && current.labelWidthMm == width &&
          current.labelProtocol == data['protocol']) return;
      await store.save(current.copyWith(labelTarget: target, labelPrinterName: target,
        labelConnectionType: type, labelPort: port, labelWidthMm: width,
        labelHeightMm: (data['labelHeightMm'] as num?)?.toInt() ?? 50,
        labelProtocol: data['protocol'].toString()));
    }
  }

  Future<void> poll() async {
    if (_busy) return;
    _busy = true;
    try {
      final config = WorkstationHardwareStore.instance.config.value;
      final ids = {config.receiptDeviceId, config.labelDeviceId}
          .whereType<String>().where((id) => id.isNotEmpty);
      for (final id in ids) {
        await _syncConfiguration(id);
        final job = await ApiService.printerTestRequest('devices/$id/claim');
        final jobId = job['id']?.toString();
        if (jobId == null) continue;
        bool success = false;
        String message = 'Printer test failed';
        try {
          var target = job['connectionTarget'].toString();
          if (job['connectionType'] == 'WindowsSpooler' && !target.toLowerCase().startsWith('printer:')) {
            target = 'printer:$target';
          }
          final port = (job['port'] as num?)?.toInt() ?? 9100;
          final width = (job['paperWidthMm'] as num?)?.toInt() ?? 58;
          NetworkPrintResult result;
          if (job['deviceType'] == 'ReceiptPrinter') {
            final bytes = EscPosReceiptService.buildTestReceiptBytes(
              companyName: 'MAGIQUE GROUP',
              stationName: config.stationName,
              printerName: job['name'].toString(),
              width: width == 80 ? ReceiptPaperWidth.width80mm : ReceiptPaperWidth.width58mm,
              kickDrawer: false,
              autoCut: job['autoCut'] != false,
            );
            result = await NetworkPrinterService.printDirectToNetwork(
                ipAddress: target, port: port, rawBytes: bytes);
          } else if (job['deviceType'] == 'LabelPrinter' && job['protocol'] != 'Pdf') {
            final sample = AssetItem(id: 'printer-test', businessUnitName: 'Magique Group',
              code: 'TEST-001', shortTag: 'TEST-001', name: 'Printer test',
              serialNumber: 'TEST', category: 'Hardware Test', status: 'Available', valueTzs: 0);
            final format = width == 48 ? IndustrialLabelFormat.kd582Mini
                : width == 58 ? IndustrialLabelFormat.standardEquipment
                : width == 100 ? IndustrialLabelFormat.flightCaseMaster : IndustrialLabelFormat.square50;
            final raw = job['protocol'] == 'Zpl'
                ? IndustrialLabelService.generateZpl(sample, format)
                : IndustrialLabelService.generateTspl(sample, format);
            result = await NetworkPrinterService.printDirectToNetwork(ipAddress: target, port: port, rawData: raw);
          } else {
            await ApiService.printerTestRequest('$jobId/result',
                body: {'success': false, 'message': 'Unsupported printer protocol'});
            continue;
          }
          success = result.isSuccess;
          message = result.message;
        } catch (_) {
          message = 'Printer communication failed';
        }
        await ApiService.printerTestRequest('$jobId/result', body: {'success': success, 'message': message});
      }
    } finally {
      _busy = false;
    }
  }
}
