import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_core/core/models/bar_models.dart';
import 'workstation_hardware_store.dart';

class BarBill {
  static bool _isMagicalLounge(Object? venue) =>
      venue.toString().trim().toLowerCase() == 'magical lounge';

  static Future<pw.MemoryImage> _loungeLogo() async {
    final asset = await rootBundle.load('packages/magique_hardware/assets/lounge.png');
    return pw.MemoryImage(asset.buffer.asUint8List());
  }
  static Future<void> testPrinter(Printer printer) async {
    final doc = pw.Document();
    final format = PdfPageFormat(80 * PdfPageFormat.mm, 70 * PdfPageFormat.mm);
    doc.addPage(pw.Page(pageFormat: format, build: (_) => pw.Center(
      child: pw.Text('MAGIQUE · PRINTER TEST', style: pw.TextStyle(fontWeight: pw.FontWeight.bold)))));
    final bytes = await doc.save();
    if (!await Printing.directPrintPdf(printer: printer, name: 'Magique printer test',
        format: format, dynamicLayout: false, onLayout: (_) => bytes)) {
      throw StateError('Printer rejected test');
    }
  }
  static Future<Printer?> stationPrinter(String stationId) async {
    if (!windows) return null;
    final route = (await WorkstationHardwareStore.instance.load()).printRoutes['station:$stationId'];
    if (route == null) return null;
    return (await printers()).where((p) => p.url == route && p.isAvailable).firstOrNull;
  }

  static Future<void> printStationTicket(BarStationTicketModel ticket, Printer printer,
      {String? venueName}) async {
    final doc = pw.Document();
    final logo = _isMagicalLounge(venueName) ? await _loungeLogo() : null;
    final width = (await WorkstationHardwareStore.instance.load()).receiptPaperWidthMm;
    final format = PdfPageFormat(width * PdfPageFormat.mm,
        (65 + ticket.items.length * 12) * PdfPageFormat.mm, marginAll: 4 * PdfPageFormat.mm);
    doc.addPage(pw.Page(pageFormat: format, build: (_) => pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        if (logo != null) pw.Center(child: pw.Image(logo, width: 46, height: 46)),
        pw.Text('ORDER / ODA', style: pw.TextStyle(fontSize: 15, fontWeight: pw.FontWeight.bold)),
        pw.Text(ticket.stationName, style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
        pw.Text('${ticket.orderNumber} · ${ticket.tableOrTabLabel}'),
        pw.Text(ticket.waiterName),
        pw.Divider(),
        for (final item in ticket.items.where((i) => !i.isVoided))
          pw.Padding(padding: const pw.EdgeInsets.only(bottom: 5),
            child: pw.Text('${item.quantity} x ${item.itemName}', style: const pw.TextStyle(fontSize: 12))),
      ])));
    final bytes = await doc.save();
    final sent = await Printing.directPrintPdf(printer: printer, name: ticket.ticketNumber,
      format: format, dynamicLayout: false, onLayout: (_) => bytes);
    if (!sent) throw StateError('Printer rejected order ticket');
  }
  static Future<void> printCustomerBill(Map<String, dynamic> snapshot) async {
    final config = await WorkstationHardwareStore.instance.load();
    late PdfPageFormat paper;
    final bytes = await pdf(snapshot, 0, paperWidth: config.receiptPaperWidthMm, measured: (format) => paper = format);
    final route = config.printRoutes['customerBill'];
    if (windows && (route != null || config.receiptPrinterName.isNotEmpty)) {
      final devices = await printers();
      final printer = route != null
          ? devices.where((p) => p.url == route).firstOrNull
          : devices.where((p) => p.name == config.receiptPrinterName || p.url == config.receiptTarget).firstOrNull;
      if (printer == null || !printer.isAvailable) throw StateError('Configured receipt printer is unavailable.');
      final sent = await Printing.directPrintPdf(printer: printer, name: 'Bill ${snapshot['number']}',
        format: paper, dynamicLayout: false, onLayout: (_) => bytes);
      if (!sent) throw StateError('Printer rejected the bill.');
    } else {
      await Printing.layoutPdf(name: 'Bill ${snapshot['number']}', format: paper, onLayout: (_) => bytes);
    }
  }
  static bool get windows =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.windows;
  static Future<List<Printer>> printers() => Printing.listPrinters();
  static Future<Map<String, dynamic>> settings(String venue) async {
    final prefs = await SharedPreferences.getInstance();
    return jsonDecode(prefs.getString('barPrinter.$venue') ?? '{}');
  }

  static Future<void> configure(
      String venue, String station, Printer? printer) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        'barPrinter.$venue',
        jsonEncode({
          'station': station,
          'printer': printer?.url,
          'name': printer?.name
        }));
  }

  static String money(num n) => n
      .toStringAsFixed(n % 1 == 0 ? 0 : 2)
      .replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+(?!\d))'), (m) => '${m[1]},');

  static Future<Uint8List> pdf(Map<String, dynamic> b, int copy,
      {int paperWidth = 80,
      void Function(PdfPageFormat)? measured}) async {
    final doc = pw.Document();
    final items = b['items'] as List;
    final magical = b['magical'] == true || _isMagicalLounge(b['venue']);
    final logo = magical
        ? pw.MemoryImage((await rootBundle
                .load('packages/magique_hardware/assets/lounge.png'))
            .buffer
            .asUint8List())
        : null;
    final when = DateTime.parse(b['time'])
        .toUtc()
        .add(const Duration(hours: 3))
        .toIso8601String()
        .substring(0, 16)
        .replaceFirst('T', ' ');
    pw.Widget label(Object? text, {bool bold = false, double size = 9}) =>
        pw.Text(
            (text ?? '').toString().replaceAll(RegExp(r'[^\x20-\x7e]'), '?'),
            style: pw.TextStyle(
                fontSize: size,
                fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal));
    pw.Widget row(String left, String right, {bool bold = false}) =>
        pw.Row(children: [
          pw.Expanded(child: label(left, bold: bold)),
          label(right, bold: bold)
        ]);
    pw.Widget line() => pw.Divider(height: 7, thickness: 0.6);
    final page = PdfPageFormat(paperWidth * PdfPageFormat.mm, double.infinity,
        marginAll: 4 * PdfPageFormat.mm);
    doc.addPage(pw.Page(
        pageFormat: page,
        build: (_) => pw.Column(mainAxisSize: pw.MainAxisSize.min, children: [
              if (logo != null)
                pw.Image(logo, width: 45, height: 45)
              else
                label(b['venue'], bold: true, size: 12),
              if (copy > 0) label('COPY #$copy', bold: true, size: 12),
              label(b['receipt'] == true ? 'PAYMENT RECEIPT / RISITI YA MALIPO' : "CUSTOMER'S BILL / BILI YA MTEJA",
                  bold: true, size: 11),
              if (b['amended'] == true)
                label('ADJUSTED ORDER / ODA IMEREKEBISHWA', bold: true, size: 9),
              if (b['sequence'] > 1)
                label('NYONGEZA / ADDITION #${b['sequence']}', bold: true),
              row(b['number'], b['table'] ?? '', bold: true),
              row(b['waiter'] ?? '', when),
              line(),
              row('QTY   ITEM', 'TZS', bold: true),
              line(),
              for (final i in items)
                row("${i['qty']}    ${i['name']}", money(i['amount'])),
              if (b['amended'] == true) ...[
                line(),
                for (final a in (b['amendments'] as List? ?? const []))
                  label('${a['from']} -> ${a['to'] ?? 'Removed'}: ${a['reason'] ?? ''}', size: 8),
              ],
              line(),
              row('SUBTOTAL', money(b['total'])),
              if (b['receipt'] == true) ...[
                row('PAYMENT / MALIPO', '${money(b['paidAmount'] ?? 0)}', bold: true),
                row('BALANCE', '${money(b['balance'])}/=', bold: true),
                for (final p in (b['payments'] as List? ?? const []))
                  row(p['paymentMethod'].toString(), money(p['amountTzs']),
                      bold: true),
              ] else if (b['paid'] != true)
                row('TOTAL DUE', '${money(b['balance'])}/=', bold: true),
              line(),
              row('Customer', '__________________________'),
              pw.SizedBox(height: 6),
              row('Note', '__________________________'),
              line(),
              if (magical) ...[
                if (b['paid'] != true)
                  label('M-PESA   LIPA NAMBA 36201460', bold: true),
                label('THE LOUNGE EXPERIENCE', bold: true, size: 8),
              ],
            ])));
    final result = await doc.save();
    final pageHeight = doc.document.pdfPageList.pages.single.pageFormat.height;
    if (!pageHeight.isFinite) throw StateError('Invalid paper height');
    // Windows drivers rotate pages wider than they are tall.
    measured?.call(PdfPageFormat(paperWidth * PdfPageFormat.mm,
        pageHeight.clamp((paperWidth + 1) * PdfPageFormat.mm, double.infinity).toDouble()));
    return result;
  }

  static Future<void> printPaymentReceipt(
      String venue, String billSnapshot) async {
    if (!windows) return;
    final cfg = await settings(venue);
    final route = (await WorkstationHardwareStore.instance.load()).printRoutes['paymentReceipt'] ?? cfg['printer'];
    if (route == null)
      throw StateError('Choose a counter printer');
    final printer =
        (await printers()).where((p) => p.url == route).firstOrNull;
    if (printer == null || !printer.isAvailable)
      throw StateError('Printer offline');
    final b = jsonDecode(billSnapshot) as Map<String, dynamic>;
    b['venue'] = venue;
    b['magical'] = venue.toLowerCase() == 'magical lounge';
    late PdfPageFormat paper;
    final bytes = await pdf(b, 0, measured: (f) => paper = f);
    final sent = await Printing.directPrintPdf(
        printer: printer,
        name: 'PAID ${b['number']}',
        format: paper,
        dynamicLayout: false,
        onLayout: (_) => bytes);
    if (!sent) throw StateError('Check printer');
  }

  static final Set<String> _busy = {};
  static Future<void> dispatch(String venue, String station,
      {Map<String, dynamic>? copy}) async {
    if (copy == null) throw StateError('Select a specific bill to print.');
    if (!windows || !_busy.add(station)) {
      if (copy != null) throw StateError('Printer busy');
      return;
    }
    try {
      final cfg = await settings(venue);
      final route = (await WorkstationHardwareStore.instance.load()).printRoutes['customerBill'] ?? cfg['printer'];
      if (cfg['station'] != station || route == null) return;
      final printer =
          (await printers()).where((p) => p.url == route).firstOrNull;
      if (printer == null || !printer.isAvailable)
        throw StateError('Printer offline');
      Future<Map<String, dynamic>> call(
          String action, Map<String, dynamic> args) async {
        final res = await ApiService.barControls(venue,
            action: 'till/$action', body: {'stationId': station, ...args});
        if (res['error'] != null) throw StateError(res['error']);
        return res;
      }

      for (int n = 0; n < 8; n++) {
        final job =
            copy == null ? await call('claim', {}) : await call('copy', copy);
        if (job['empty'] == true) break;
        final b = jsonDecode(job['billSnapshot']);
        b['venue'] = job['venue'];
        b['magical'] =
            job['venue'].toString().trim().toLowerCase() == 'magical lounge';
        late PdfPageFormat paper;
        final bytes = await pdf(b, job['copy'], measured: (f) => paper = f);
        final sent = await Printing.directPrintPdf(
            printer: printer,
            name: b['number'],
            format: paper,
            dynamicLayout: false,
            onLayout: (_) => bytes);
        if (!sent) throw StateError('Check printer / Kagua printa');
        await call('ack', {'ticketId': job['id'], 'token': job['printToken']});
        if (copy != null) break;
      }
    } finally {
      _busy.remove(station);
    }
  }
}
