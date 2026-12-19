import 'dart:async';
import 'package:magique_core/magique_core.dart';
import 'package:magique_hardware/magique_hardware.dart';

/// Runs only on the POS bound to the registered printer.
class PrinterTestAgent {
  bool _busy = false;

  Future<void> poll() async {
    if (_busy) return;
    _busy = true;
    try {
      final config = WorkstationHardwareStore.instance.config.value;
      final ids = {config.receiptDeviceId, config.labelDeviceId}
          .whereType<String>().where((id) => id.isNotEmpty);
      for (final id in ids) {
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
