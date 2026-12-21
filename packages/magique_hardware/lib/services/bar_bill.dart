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
    var paper = thermal ? PdfPageFormat(80 * PdfPageFormat.mm,
        rows.length <= 15 ? double.infinity : 230 * PdfPageFormat.mm, marginAll: 4 * PdfPageFormat.mm) : PdfPageFormat.a4;
    final logo = await _loungeLogo();
    final doc = pw.Document(theme: pw.ThemeData.withFont(base: pw.Font.helvetica(), bold: pw.Font.helveticaBold(), italic: pw.Font.helveticaOblique()));
    pw.Widget rule() => pw.Column(children:[pw.Divider(height:2,thickness:.6),pw.Divider(height:2,thickness:.4)]);
    pw.Widget heading() => pw.Column(children: [
      pw.Center(child:pw.Image(logo,width:32*PdfPageFormat.mm,height:32*PdfPageFormat.mm)), pw.SizedBox(height:4),rule(),
      pw.Text(title,style:pw.TextStyle(fontSize:thermal?14:16,fontWeight:pw.FontWeight.bold)),
      pw.Text('$date EAT',style:const pw.TextStyle(fontSize:11)),rule(),pw.SizedBox(height:4)]);
    pw.Widget contents() => pw.TableHelper.fromTextArray(headers:headers,data:rows,
      border:null,headerDecoration:const pw.BoxDecoration(),cellPadding:const pw.EdgeInsets.symmetric(vertical:4,horizontal:2),
      cellStyle:pw.TextStyle(fontSize:thermal?11:10),headerStyle:pw.TextStyle(fontSize:thermal?11:10,fontWeight:pw.FontWeight.bold));
    if(thermal && rows.length<=15){
      doc.addPage(pw.Page(pageFormat:paper,build:(_)=>pw.Column(mainAxisSize:pw.MainAxisSize.min,children:[
        heading(),contents(),rule(),pw.SizedBox(height:5),pw.Text('THE LOUNGE EXPERIENCE',style:const pw.TextStyle(fontSize:8))])));
    }else{
      doc.addPage(pw.MultiPage(maxPages:250,pageFormat:paper,header:(_)=>heading(),
        footer:(c)=>pw.Align(alignment:pw.Alignment.centerRight,child:pw.Text('${c.pageNumber} / ${c.pagesCount}',style:const pw.TextStyle(fontSize:8))),build:(_)=>[contents()]));
    }
    final bytes = await doc.save();
    if(thermal && rows.length<=15) paper=PdfPageFormat(80*PdfPageFormat.mm,doc.document.pdfPageList.pages.first.pageFormat.height.clamp(81*PdfPageFormat.mm,double.infinity).toDouble());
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
    final doc = pw.Document(theme: pw.ThemeData.withFont(base: pw.Font.helvetica(), bold: pw.Font.helveticaBold(), italic: pw.Font.helveticaOblique()));
    final format = PdfPageFormat(80 * PdfPageFormat.mm, 70 * PdfPageFormat.mm);
    doc.addPage(pw.Page(pageFormat: format, build: (_) => pw.Center(
      child: pw.Text('MAGIQUE · PRINTER TEST', style: pw.TextStyle(fontWeight: pw.FontWeight.bold)))));
    final bytes = await doc.save();
    if (!await Printing.directPrintPdf(printer: printer, name: 'Magique printer test',
        format: format, dynamicLayout: false, onLayout: (_) => bytes)) {
      throw StateError('Printer rejected test');
    }
  }
  static Printer? findPrinter(List<Printer> devices, String? route) {
    if (route == null || route.trim().isEmpty) return null;
    final value = route.trim().toLowerCase();
    final exact = devices.where((p) => p.url.trim().toLowerCase() == value).firstOrNull;
    if (exact != null) return exact.isAvailable ? exact : null;
    final names = devices.where((p) => p.name.trim().toLowerCase() == value).toList();
    return names.length == 1 && names.single.isAvailable ? names.single : null;
  }

  static Future<Printer?> stationPrinter(String stationId, {String? venue}) async {
    if (!windows) return null;
    final config = await WorkstationHardwareStore.instance.load();
    var route = config.printRoutes['station:$stationId'];
    // Older counter setup stored a per-venue binding. Only migrate that same
    // station; never silently send kitchen tickets to another counter.
    if (route == null && venue != null) {
      final legacy = await settings(venue);
      if (legacy['station'] == stationId) route = legacy['printer']?.toString();
    }
    return findPrinter(await printers(), route);
  }

  static Future<Uint8List> stationTicketPdf(BarStationTicketModel ticket,
      {int paperWidth = 80, void Function(PdfPageFormat)? measured}) async {
    final doc = pw.Document(theme: pw.ThemeData.withFont(base: pw.Font.helvetica(), bold: pw.Font.helveticaBold(), italic: pw.Font.helveticaOblique()));
    final logo = await _loungeLogo();
    final format = PdfPageFormat(paperWidth * PdfPageFormat.mm, double.infinity, marginAll: 4 * PdfPageFormat.mm);
    doc.addPage(pw.Page(pageFormat: format, build: (_) => pw.Column(
      mainAxisSize: pw.MainAxisSize.min,
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Center(child: pw.Image(logo, width: 32 * PdfPageFormat.mm, height: 32 * PdfPageFormat.mm)),
        pw.Center(child: pw.Text(ticket.stationName.toUpperCase(), style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold))),
        pw.Text('ODA  ${ticket.orderNumber}', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 5),
        pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.Expanded(child: pw.Text(ticket.tableOrTabLabel, style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold))),
          pw.SizedBox(width: 6),
          pw.Expanded(child: pw.Text(ticket.waiterName, style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold))),
        ]),
        pw.Divider(),
        for (final item in ticket.items.where((i) => !i.isVoided))
          pw.Padding(padding: const pw.EdgeInsets.only(bottom: 5), child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            pw.SizedBox(width: 34, child: pw.Text('${item.quantity}x', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 16))),
            pw.Expanded(child: pw.Text(item.itemName, style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold))),
          ])),
      ])));
    final bytes = await doc.save();
    measured?.call(PdfPageFormat(format.width, doc.document.pdfPageList.pages.first.pageFormat.height));
    return bytes;
  }

  static Future<void> printStationTicket(BarStationTicketModel ticket, Printer printer,
      {String? venueName}) async {
    final width = (await WorkstationHardwareStore.instance.load()).receiptPaperWidthMm;
    late PdfPageFormat format;
    final bytes = await stationTicketPdf(ticket, paperWidth: width, measured: (paper) => format = paper);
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
    final doc = pw.Document(theme: pw.ThemeData.withFont(base: pw.Font.helvetica(), bold: pw.Font.helveticaBold(), italic: pw.Font.helveticaOblique()));
    final items = b['items'] as List;
    final magical = b['magical'] == true || _isMagicalLounge(b['venue']);
    final logo = await _loungeLogo();
    final when = DateTime.parse(b['time'])
        .toUtc()
        .add(const Duration(hours: 3))
        .toIso8601String()
        .substring(0, 16)
        .replaceFirst('T', ' ');
    pw.Widget label(Object? text, {bool bold = false, double size = 12}) =>
        pw.Text(
            (text ?? '').toString().replaceAll(RegExp(r'[^\x20-\x7e]'), '?'),
            style: pw.TextStyle(
                fontSize: size,
                fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal));
    pw.Widget row(String left, String right, {bool bold = false, double size = 12}) =>
        pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.Expanded(child: label(left, bold: bold, size: size)),
          pw.SizedBox(width: 6),
          label(right, bold: bold, size: size)
        ]);
    pw.Widget writingLine(String title) => pw.Row(children: [
      label(title), pw.SizedBox(width: 8),
      pw.Expanded(child: pw.Container(height: 14, decoration: const pw.BoxDecoration(
        border: pw.Border(bottom: pw.BorderSide(width: .6))))),
    ]);
    pw.Widget line() => pw.Padding(padding: const pw.EdgeInsets.symmetric(vertical: 3),
      child: pw.Column(children: [pw.Divider(height: 1, thickness: .6), pw.SizedBox(height: 1), pw.Divider(height: 1, thickness: .4)]));
    final page = PdfPageFormat(paperWidth * PdfPageFormat.mm, double.infinity,
        marginAll: 4 * PdfPageFormat.mm);
    doc.addPage(pw.Page(
        pageFormat: page,
        build: (_) => pw.Column(mainAxisSize: pw.MainAxisSize.min, children: [
              pw.Image(logo, width: 32 * PdfPageFormat.mm, height: 32 * PdfPageFormat.mm),
              if (copy > 0) label('COPY #$copy', bold: true, size: 12),
              label(b['receipt'] == true ? 'PAYMENT RECEIPT / RISITI YA MALIPO' : "CUSTOMER'S BILL / BILI YA MTEJA",
                  bold: true, size: 14),
              if (b['amended'] == true)
                label('ADJUSTED ORDER / ODA IMEREKEBISHWA', bold: true, size: 11),
              if ((b['sequence'] as num? ?? 0) > 1)
                label('NYONGEZA / ADDITION #${b['sequence']}', bold: true),
              row(b['number']?.toString() ?? '', b['table']?.toString() ?? '', bold: true),
              row(b['waiter'] ?? '', when, size: 11),
              line(),
              pw.Container(padding: const pw.EdgeInsets.all(3),
                child: row('QTY   ITEM', 'TZS', bold: true)),
              line(),
              for (final i in items)
                pw.Padding(padding: const pw.EdgeInsets.symmetric(vertical: 3), child: pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                    pw.SizedBox(width: 30, child: label(i['qty'], bold: true, size: 13)),
                    pw.Expanded(child: label(i['name'], bold: true, size: 13)),
                    pw.SizedBox(width: 6), label(money(i['amount'] as num? ?? 0), bold: true, size: 13),
                  ])),
              if (b['amended'] == true) ...[
                line(),
                for (final a in (b['amendments'] as List? ?? const []))
                  label('${a['from']} -> ${a['to'] ?? 'Removed'}: ${a['reason'] ?? ''}', size: 11),
              ],
              line(),
              row('SUBTOTAL', money(b['total'] as num? ?? 0)),
              if (b['receipt'] == true) ...[
                row('MALIPO', '${money(b['paidAmount'] ?? 0)}', bold: true, size: 16),
                row('SALIO', '${money(b['balance'] as num? ?? 0)}/=', bold: true, size: 14),
                for (final p in (b['payments'] as List? ?? const []))
                  row(p['paymentMethod'].toString(), money(p['amountTzs']),
                      bold: true),
              ] else if (b['paid'] != true)
                pw.Container(padding: const pw.EdgeInsets.all(3),
                  child: row('TOTAL DUE', '${money(b['balance'] as num? ?? 0)}/=', bold: true, size: 16)),
              line(),
              writingLine('Customer'),
              pw.SizedBox(height: 6),
              writingLine('Note'),
              line(),
              if (magical) ...[
                if (b['paid'] != true)
                  label('M-PESA   LIPA NAMBA 36201460', bold: true),
                label('THE LOUNGE EXPERIENCE', bold: true, size: 11),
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
