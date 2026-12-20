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
import 'pos_report_download.dart';
import 'report_workbook.dart';

class BarBill {
  static Future<void> report(String title, List<String> headers,
      List<List<String>> rows, String format) async {
    final generated = DateTime.now().toUtc().add(const Duration(hours: 3));
    final date = generated.toIso8601String().substring(0, 10);
    final name = 'Magique-$title-$date';
    if (format == 'xlsx') {
      final asset = await rootBundle.load('packages/magique_hardware/assets/lounge.png');
      await downloadReport(Uint8List.fromList(reportWorkbook([
        ['Magical Lounge', title, date], headers, ...rows,
      ], asset.buffer.asUint8List(asset.offsetInBytes, asset.lengthInBytes))),
        '$name.xlsx', 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet');
      return;
    }
    final thermal = format == 'print';
    final paper = thermal ? const PdfPageFormat(80 * PdfPageFormat.mm,
        230 * PdfPageFormat.mm, marginAll: 4 * PdfPageFormat.mm) : PdfPageFormat.a4;
    final logo = await _loungeLogo();
    final doc = pw.Document();
    doc.addPage(pw.MultiPage(
      maxPages: 250, pageFormat: paper,
      header: (_) => pw.Column(children: [
        pw.Center(child: pw.Image(logo, width: 42, height: 42)),
        pw.Text(title, style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
        pw.Text('$date EAT', style: const pw.TextStyle(fontSize: 8)),
        pw.Divider(),
      ]),
      footer: (context) => pw.Align(alignment: pw.Alignment.centerRight,
        child: pw.Text('${context.pageNumber} / ${context.pagesCount}', style: const pw.TextStyle(fontSize: 8))),
      build: (_) => thermal ? [
        for (final row in rows) pw.Padding(
          padding: const pw.EdgeInsets.symmetric(vertical: 3),
          child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            for (var i = 0; i < row.length && i < headers.length; i++)
              if (row[i].isNotEmpty) pw.Text('${headers[i]}  ${row[i]}',
                style: pw.TextStyle(fontSize: i == row.length - 1 ? 10 : 9,
                  fontWeight: i == row.length - 1 ? pw.FontWeight.bold : pw.FontWeight.normal)),
            pw.Divider(thickness: 0.4),
          ])),
      ] : [pw.TableHelper.fromTextArray(headers: headers, data: rows,
        headerDecoration: const pw.BoxDecoration(color: PdfColors.grey200),
        cellStyle: const pw.TextStyle(fontSize: 9),
        headerStyle: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold))],
    ));
    final bytes = await doc.save();
    if (thermal) {
      final config = await WorkstationHardwareStore.instance.load();
      final route = config.printRoutes['customerBill'];
      if (windows && (route != null || config.receiptPrinterName.isNotEmpty)) {
        final devices = await printers();
        final printer = route != null
            ? devices.where((p) => p.url == route).firstOrNull
            : devices.where((p) => p.name == config.receiptPrinterName || p.url == config.receiptTarget).firstOrNull;
        if (printer == null || !printer.isAvailable) throw StateError('Receipt printer unavailable.');
        if (!await Printing.directPrintPdf(printer: printer, name: name, format: paper,
            dynamicLayout: false, onLayout: (_) => bytes)) throw StateError('Printer rejected report.');
      } else {
        await Printing.layoutPdf(name: name, format: paper, onLayout: (_) => bytes);
      }
    } else if (BarBill.windows || kIsWeb) {
      await downloadReport(bytes, '$name.pdf', 'application/pdf');
    } else {
      await Printing.sharePdf(bytes: bytes, filename: '$name.pdf');
    }
  }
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
        pw.Center(child: pw.Text(ticket.stationName.toUpperCase(),
          style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold))),
        pw.Center(child: pw.Text('ODA  ${ticket.orderNumber}', style: const pw.TextStyle(fontSize: 10))),
        pw.SizedBox(height: 5),
        pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
          pw.Text(ticket.tableOrTabLabel, style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
          pw.Text(ticket.waiterName, style: const pw.TextStyle(fontSize: 9)),
        ]),
        pw.Divider(),
        for (final item in ticket.items.where((i) => !i.isVoided))
          pw.Padding(padding: const pw.EdgeInsets.only(bottom: 5),
            child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
              pw.SizedBox(width: 26, child: pw.Text('${item.quantity}x',
                style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 12))),
              pw.Expanded(child: pw.Text(item.itemName, style: const pw.TextStyle(fontSize: 11))),
            ])),
      ])));
    final bytes = await doc.save();
    final sent = await Printing.directPrintPdf(printer: printer, name: ticket.ticketNumber,
      format: format, dynamicLayout: false, onLayout: (_) => bytes);
    if (!sent) throw StateError('Printer rejected order ticket');
  }
  static Future<bool> printCustomerBill(Map<String, dynamic> snapshot) async {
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
      return true;
    } else {
      return await Printing.layoutPdf(name: 'Bill ${snapshot['number']}', format: paper, onLayout: (_) => bytes);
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
              if ((b['sequence'] as num? ?? 0) > 1)
                label('NYONGEZA / ADDITION #${b['sequence']}', bold: true),
              row(b['number']?.toString() ?? '', b['table']?.toString() ?? '', bold: true),
              row(b['waiter'] ?? '', when),
              line(),
              pw.Container(color: PdfColors.grey200, padding: const pw.EdgeInsets.all(4),
                child: row('QTY   ITEM', 'TZS', bold: true)),
              line(),
              for (final i in items)
                row("${i['qty']}    ${i['name']}", money(i['amount'] as num? ?? 0)),
              if (b['amended'] == true) ...[
                line(),
                for (final a in (b['amendments'] as List? ?? const []))
                  label('${a['from']} -> ${a['to'] ?? 'Removed'}: ${a['reason'] ?? ''}', size: 8),
              ],
              line(),
              row('SUBTOTAL', money(b['total'] as num? ?? 0)),
              if (b['receipt'] == true) ...[
                row('PAYMENT / MALIPO', '${money(b['paidAmount'] ?? 0)}', bold: true),
                row('BALANCE', '${money(b['balance'] as num? ?? 0)}/=', bold: true),
                for (final p in (b['payments'] as List? ?? const []))
                  row(p['paymentMethod'].toString(), money(p['amountTzs']),
                      bold: true),
              ] else if (b['paid'] != true)
                pw.Container(color: PdfColors.grey200, padding: const pw.EdgeInsets.all(5),
                  child: row('TOTAL DUE', '${money(b['balance'] as num? ?? 0)}/=', bold: true)),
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
      {required Map<String, dynamic> copy}) async {
    if (!windows || !_busy.add(station)) {
      throw StateError('Printer busy');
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

      {
        final job = await call('copy', copy);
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
      }
    } finally {
      _busy.remove(station);
    }
  }
}
