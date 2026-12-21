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
    final config = thermal ? await WorkstationHardwareStore.instance.load() : null;
    final paperWidthMm = config?.receiptPaperWidthMm ?? 80;
    final compact58 = thermal && paperWidthMm <= 60;
    var paper = thermal
        ? PdfPageFormat(
            paperWidthMm * PdfPageFormat.mm,
            rows.length <= 24 ? double.infinity : 230 * PdfPageFormat.mm,
            marginAll: (compact58 ? 2.5 : 3.5) * PdfPageFormat.mm)
        : PdfPageFormat.a4;
    final logo = await _loungeLogo();
    final doc = pw.Document(theme: pw.ThemeData.withFont(base: pw.Font.helvetica(), bold: pw.Font.helveticaBold(), italic: pw.Font.helveticaOblique()));
    pw.Widget rule() => pw.Column(children:[pw.Divider(height:1.5,thickness:.5),pw.Divider(height:1.5,thickness:.3)]);
    pw.Widget heading() => pw.Column(children: [
      pw.Center(child:pw.Image(logo,width:(thermal?(compact58?13:16):20)*PdfPageFormat.mm,height:(thermal?(compact58?13:16):20)*PdfPageFormat.mm)), pw.SizedBox(height:2.5),rule(),
      pw.Text(title,style:pw.TextStyle(fontSize:thermal?(compact58?9.5:10.5):14,fontWeight:pw.FontWeight.bold)),
      pw.Text('$date EAT',style:pw.TextStyle(fontSize:thermal?(compact58?7:7.5):9)),rule(),pw.SizedBox(height:2.5)]);
    pw.Widget contents() => pw.TableHelper.fromTextArray(headers:headers,data:rows,
      border:null,headerDecoration:const pw.BoxDecoration(),cellPadding:pw.EdgeInsets.symmetric(vertical:thermal?1.8:4,horizontal:thermal?1.5:3),
      cellStyle:pw.TextStyle(fontSize:thermal?(compact58?7.5:8.2):9),headerStyle:pw.TextStyle(fontSize:thermal?(compact58?7.8:8.5):9.5,fontWeight:pw.FontWeight.bold));
    if(thermal && rows.length<=24){
      doc.addPage(pw.Page(pageFormat:paper,build:(_)=>pw.Column(mainAxisSize:pw.MainAxisSize.min,children:[
        heading(),contents(),rule(),pw.SizedBox(height:3),pw.Text('THE LOUNGE EXPERIENCE',style:pw.TextStyle(fontSize:compact58?6.5:7))])));
    }else{
      doc.addPage(pw.MultiPage(maxPages:250,pageFormat:paper,header:(_)=>heading(),
        footer:(c)=>pw.Align(alignment:pw.Alignment.centerRight,child:pw.Text('${c.pageNumber} / ${c.pagesCount}',style:const pw.TextStyle(fontSize:7.5))),build:(_)=>[contents()]));
    }
    final bytes = await doc.save();
    if(thermal && rows.length<=24) paper=PdfPageFormat(paperWidthMm*PdfPageFormat.mm,doc.document.pdfPageList.pages.first.pageFormat.height.clamp((paperWidthMm+1)*PdfPageFormat.mm,double.infinity).toDouble());
    if (thermal) {
      final hw = config ?? await WorkstationHardwareStore.instance.load();
      final route = hw.printRoutes['customerBill'];
      if (windows && (route != null || hw.receiptPrinterName.isNotEmpty)) {
        final devices = await printers();
        final printer = route != null
            ? devices.where((p) => p.url == route).firstOrNull
            : devices.where((p) => p.name == hw.receiptPrinterName || p.url == hw.receiptTarget).firstOrNull;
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
    final is58 = paperWidth <= 60;
    final format = PdfPageFormat(
      paperWidth * PdfPageFormat.mm,
      double.infinity,
      marginAll: (is58 ? 2.5 : 3.5) * PdfPageFormat.mm,
    );
    final titleSz = is58 ? 9.5 : 10.5;
    final metaSz = is58 ? 7.5 : 8.0;
    final itemSz = is58 ? 8.2 : 9.0;
    doc.addPage(pw.Page(pageFormat: format, build: (_) => pw.Column(
      mainAxisSize: pw.MainAxisSize.min,
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Center(child: pw.Image(logo, width: (is58 ? 13 : 16) * PdfPageFormat.mm, height: (is58 ? 13 : 16) * PdfPageFormat.mm)),
        pw.SizedBox(height: 2),
        pw.Center(child: pw.Text(ticket.stationName.toUpperCase(), style: pw.TextStyle(fontSize: titleSz, fontWeight: pw.FontWeight.bold))),
        pw.SizedBox(height: 1.5),
        pw.Text('ODA  ${ticket.orderNumber}', style: pw.TextStyle(fontSize: itemSz, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 2),
        pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.Expanded(child: pw.Text(ticket.tableOrTabLabel, style: pw.TextStyle(fontSize: itemSz, fontWeight: pw.FontWeight.bold))),
          pw.SizedBox(width: 4),
          pw.Expanded(child: pw.Text(ticket.waiterName, textAlign: pw.TextAlign.right, style: pw.TextStyle(fontSize: metaSz, fontWeight: pw.FontWeight.bold))),
        ]),
        pw.Divider(height: 5, thickness: 0.6),
        for (final item in ticket.items.where((i) => !i.isVoided))
          pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 2.2),
            child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
              pw.SizedBox(width: is58 ? 20 : 24, child: pw.Text('${item.quantity}x', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: itemSz))),
              pw.Expanded(child: pw.Text(item.itemName, style: pw.TextStyle(fontSize: itemSz, fontWeight: pw.FontWeight.bold))),
            ]),
          ),
        pw.Divider(height: 4, thickness: 0.5),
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
    final is58 = paperWidth <= 60;
    final titleSz = is58 ? 9.2 : 10.5;
    final totalSz = is58 ? 8.8 : 10.0;
    final bodySz = is58 ? 7.8 : 8.5;
    final metaSz = is58 ? 7.0 : 7.5;
    final when = DateTime.parse(b['time'])
        .toUtc()
        .add(const Duration(hours: 3))
        .toIso8601String()
        .substring(0, 16)
        .replaceFirst('T', ' ');
    pw.Widget label(Object? text, {bool bold = false, double? size}) =>
        pw.Text(
            (text ?? '').toString().replaceAll(RegExp(r'[^\x20-\x7e]'), '?'),
            style: pw.TextStyle(
                fontSize: size ?? bodySz,
                fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal));
    pw.Widget row(String left, String right, {bool bold = false, double? size}) =>
        pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.Expanded(child: label(left, bold: bold, size: size)),
          pw.SizedBox(width: 4),
          label(right, bold: bold, size: size)
        ]);
    pw.Widget writingLine(String title) => pw.Row(children: [
      label(title, size: metaSz), pw.SizedBox(width: 6),
      pw.Expanded(child: pw.Container(height: 11, decoration: const pw.BoxDecoration(
        border: pw.Border(bottom: pw.BorderSide(width: .5))))),
    ]);
    pw.Widget line() => pw.Padding(padding: const pw.EdgeInsets.symmetric(vertical: 2),
      child: pw.Column(children: [pw.Divider(height: 1, thickness: .5), pw.SizedBox(height: 0.8), pw.Divider(height: 1, thickness: .3)]));
    final page = PdfPageFormat(paperWidth * PdfPageFormat.mm, double.infinity,
        marginAll: (is58 ? 2.5 : 3.5) * PdfPageFormat.mm);
    final discount = (b['discount'] as num? ?? 0).toDouble();
    doc.addPage(pw.Page(
        pageFormat: page,
        build: (_) => pw.Column(mainAxisSize: pw.MainAxisSize.min, children: [
              pw.Image(logo, width: (is58 ? 13 : 16) * PdfPageFormat.mm, height: (is58 ? 13 : 16) * PdfPageFormat.mm),
              pw.SizedBox(height: 2),
              if (copy > 0)
                pw.Container(
                  margin: const pw.EdgeInsets.only(bottom: 2),
                  padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                  decoration: pw.BoxDecoration(border: pw.Border.all(width: 0.6)),
                  child: label('*** REPRINT / COPY #$copy ***', bold: true, size: metaSz),
                ),
              label(b['receipt'] == true ? 'PAYMENT RECEIPT' : "CUSTOMER'S BILL",
                  bold: true, size: titleSz),
              label(b['receipt'] == true ? 'RISITI YA MALIPO' : 'BILI YA MTEJA',
                  size: metaSz),
              if (b['amended'] == true)
                label('ADJUSTED ORDER / IMEREKEBISHWA', bold: true, size: metaSz),
              if ((b['sequence'] as num? ?? 0) > 1)
                label('NYONGEZA / ADDITION #${b['sequence']}', bold: true, size: metaSz),
              pw.SizedBox(height: 2),
              row(b['number']?.toString() ?? '', b['table']?.toString() ?? '', bold: true, size: bodySz),
              row((b['waiter'] ?? '').toString(), when, size: metaSz),
              line(),
              pw.Padding(padding: const pw.EdgeInsets.symmetric(vertical: 1.2),
                child: row('QTY  ITEM', 'TZS', bold: true, size: metaSz)),
              line(),
              for (final i in items)
                pw.Padding(padding: const pw.EdgeInsets.symmetric(vertical: 1.6), child: pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                    pw.SizedBox(width: is58 ? 18 : 22, child: label(i['qty'], bold: true, size: bodySz)),
                    pw.Expanded(child: label(i['name'], bold: false, size: bodySz)),
                    pw.SizedBox(width: 4), label(money(i['amount'] as num? ?? 0), bold: true, size: bodySz),
                  ])),
              if (b['amended'] == true) ...[
                line(),
                for (final a in (b['amendments'] as List? ?? const []))
                  label('${a['from']} -> ${a['to'] ?? 'Removed'}: ${a['reason'] ?? ''}', size: metaSz),
              ],
              line(),
              row('SUBTOTAL', money(b['total'] as num? ?? 0), size: bodySz),
              if (discount > 0)
                row('DISCOUNT', '-${money(discount)}', size: bodySz),
              if (b['receipt'] == true) ...[
                pw.SizedBox(height: 1),
                row('PAID / MALIPO', money(b['paidAmount'] as num? ?? 0), bold: true, size: totalSz),
                row('BALANCE / SALIO', '${money(b['balance'] as num? ?? 0)}/=', bold: true, size: bodySz),
                pw.SizedBox(height: 1.5),
                for (final p in (b['payments'] as List? ?? const []))
                  row('  ${p['paymentMethod']}', money(p['amountTzs'] as num? ?? 0),
                      bold: false, size: metaSz),
              ] else if (b['paid'] != true)
                pw.Padding(padding: const pw.EdgeInsets.symmetric(vertical: 1.5),
                  child: row('TOTAL DUE', '${money(b['balance'] as num? ?? 0)}/=', bold: true, size: totalSz)),
              if (b['signedBy'] != null && b['signedBy'].toString().isNotEmpty) ...[
                line(),
                row('SIGNED BY', b['signedBy'].toString(), bold: true, size: metaSz),
              ],
              line(),
              writingLine('Customer'),
              pw.SizedBox(height: 3.5),
              writingLine('Note'),
              line(),
              if (magical) ...[
                if (b['paid'] != true)
                  label('M-PESA LIPA NAMBA: 36201460', bold: true, size: metaSz),
                label('THE LOUNGE EXPERIENCE', bold: true, size: metaSz),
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

  /// Generates a clean A4 Goods Received Note (GRN) PDF with Prepared/Checked signature lines.
  static Future<Uint8List> grnA4Pdf({
    required String venueName,
    required String grnNumber,
    required String supplierName,
    required String invoiceRef,
    required String locationName,
    required String dateStr,
    required String preparedBy,
    String? notes,
    required List<Map<String, dynamic>> lines,
  }) async {
    final doc = pw.Document(theme: pw.ThemeData.withFont(base: pw.Font.helvetica(), bold: pw.Font.helveticaBold()));
    final logo = await _loungeLogo();
    final totalUnits = lines.fold<num>(0, (s, l) => s + ((l['totalUnits'] as num?) ?? 0));
    final grandTotal = lines.fold<num>(0, (s, l) => s + ((l['lineTotalTzs'] as num?) ?? 0));

    doc.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(28),
      build: (_) => [
        pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.Row(children: [
            pw.Image(logo, width: 42, height: 42),
            pw.SizedBox(width: 12),
            pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
              pw.Text(venueName.toUpperCase(), style: pw.TextStyle(fontSize: 15, fontWeight: pw.FontWeight.bold, color: PdfColors.blueGrey900)),
              pw.Text('MAGIQUE BUSINESS OS · GOODS RECEIVED NOTE', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
            ]),
          ]),
          pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
            pw.Text('GRN #: $grnNumber', style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
            pw.Text('Date: $dateStr', style: const pw.TextStyle(fontSize: 9.5)),
            pw.Text('Invoice/LPO: ${invoiceRef.isEmpty ? "-" : invoiceRef}', style: const pw.TextStyle(fontSize: 9.5)),
          ]),
        ]),
        pw.SizedBox(height: 12),
        pw.Divider(thickness: 1, color: PdfColors.grey400),
        pw.SizedBox(height: 8),
        pw.Container(
          padding: const pw.EdgeInsets.all(10),
          decoration: pw.BoxDecoration(color: PdfColors.grey100, borderRadius: pw.BorderRadius.circular(6)),
          child: pw.Row(children: [
            pw.Expanded(child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
              pw.Text('SUPPLIER / VENDOR', style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: PdfColors.grey700)),
              pw.SizedBox(height: 2),
              pw.Text(supplierName, style: pw.TextStyle(fontSize: 10.5, fontWeight: pw.FontWeight.bold)),
            ])),
            pw.Expanded(child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
              pw.Text('RECEIVING LOCATION', style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: PdfColors.grey700)),
              pw.SizedBox(height: 2),
              pw.Text(locationName, style: pw.TextStyle(fontSize: 10.5, fontWeight: pw.FontWeight.bold)),
            ])),
            pw.Expanded(child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
              pw.Text('PREPARED BY', style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: PdfColors.grey700)),
              pw.SizedBox(height: 2),
              pw.Text(preparedBy, style: pw.TextStyle(fontSize: 10.5, fontWeight: pw.FontWeight.bold)),
            ])),
          ]),
        ),
        pw.SizedBox(height: 14),
        pw.TableHelper.fromTextArray(
          headers: ['#', 'Code', 'Product', 'Pack', 'Qty', 'Units', 'Unit Cost', 'Line Total (TZS)'],
          data: [
            for (var i = 0; i < lines.length; i++) [
              '${i + 1}',
              '${lines[i]['code'] ?? ''}',
              '${lines[i]['name'] ?? ''}',
              '${lines[i]['pack'] ?? 'Unit'}',
              '${lines[i]['qty'] ?? 0}',
              '${lines[i]['totalUnits'] ?? 0}',
              money(lines[i]['unitCostTzs'] as num? ?? 0),
              money(lines[i]['lineTotalTzs'] as num? ?? 0),
            ]
          ],
          headerDecoration: const pw.BoxDecoration(color: PdfColors.blueGrey900),
          headerStyle: pw.TextStyle(color: PdfColors.white, fontSize: 9, fontWeight: pw.FontWeight.bold),
          cellStyle: const pw.TextStyle(fontSize: 9),
          cellPadding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
          cellAlignments: {
            4: pw.Alignment.centerRight,
            5: pw.Alignment.centerRight,
            6: pw.Alignment.centerRight,
            7: pw.Alignment.centerRight,
          },
        ),
        pw.SizedBox(height: 12),
        pw.Row(mainAxisAlignment: pw.MainAxisAlignment.end, children: [
          pw.Container(
            width: 240,
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(border: pw.Border.all(color: PdfColors.grey400), borderRadius: pw.BorderRadius.circular(6)),
            child: pw.Column(children: [
              pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
                pw.Text('Total Units Received:', style: const pw.TextStyle(fontSize: 9.5)),
                pw.Text(money(totalUnits), style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold)),
              ]),
              pw.SizedBox(height: 4),
              pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
                pw.Text('GRAND TOTAL:', style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
                pw.Text('TZS ${money(grandTotal)}', style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
              ]),
            ]),
          ),
        ]),
        if (notes != null && notes.trim().isNotEmpty) ...[
          pw.SizedBox(height: 12),
          pw.Text('Notes: ${notes.trim()}', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey800)),
        ],
        pw.SizedBox(height: 40),
        pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
          pw.Expanded(child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            pw.Container(height: 1, color: PdfColors.grey700),
            pw.SizedBox(height: 4),
            pw.Text('Prepared By (Storekeeper): $preparedBy', style: const pw.TextStyle(fontSize: 8.5)),
          ])),
          pw.SizedBox(width: 40),
          pw.Expanded(child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            pw.Container(height: 1, color: PdfColors.grey700),
            pw.SizedBox(height: 4),
            pw.Text('Checked & Approved By (Manager): ________________', style: const pw.TextStyle(fontSize: 8.5)),
          ])),
        ]),
      ],
    ));
    return doc.save();
  }

  static Future<void> printOrSaveGrnA4({
    required String venueName,
    required String grnNumber,
    required String supplierName,
    required String invoiceRef,
    required String locationName,
    required String dateStr,
    required String preparedBy,
    String? notes,
    required List<Map<String, dynamic>> lines,
  }) async {
    final bytes = await grnA4Pdf(
      venueName: venueName, grnNumber: grnNumber, supplierName: supplierName,
      invoiceRef: invoiceRef, locationName: locationName, dateStr: dateStr,
      preparedBy: preparedBy, notes: notes, lines: lines,
    );
    await downloadReport(bytes, 'Magique-GRN-$grnNumber.pdf', 'application/pdf');
  }

  /// Generates a clean A4 Stock-Transfer Voucher PDF (Main Store -> Counter).
  static Future<Uint8List> transferVoucherPdf({
    required String venueName,
    required String refNumber,
    required String fromLocation,
    required String toLocation,
    required String dateStr,
    required String reportBy,
    String? notes,
    required List<Map<String, dynamic>> lines,
  }) async {
    final doc = pw.Document(theme: pw.ThemeData.withFont(base: pw.Font.helvetica(), bold: pw.Font.helveticaBold()));
    final logo = await _loungeLogo();
    final totalIssued = lines.fold<num>(0, (s, l) => s + ((l['issued'] as num?) ?? 0));
    final totalValue = lines.fold<num>(0, (s, l) => s + ((l['issuedValueTzs'] as num?) ?? 0));

    doc.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(28),
      build: (_) => [
        pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.Row(children: [
            pw.Image(logo, width: 42, height: 42),
            pw.SizedBox(width: 12),
            pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
              pw.Text(venueName.toUpperCase(), style: pw.TextStyle(fontSize: 15, fontWeight: pw.FontWeight.bold, color: PdfColors.blueGrey900)),
              pw.Text('STOCK TRANSFER VOUCHER', style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold, color: PdfColors.teal800)),
            ]),
          ]),
          pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
            pw.Text('REF #: $refNumber', style: pw.TextStyle(fontSize: 11.5, fontWeight: pw.FontWeight.bold)),
            pw.Text('Date: $dateStr', style: const pw.TextStyle(fontSize: 9.5)),
            pw.Text('Report By: $reportBy', style: const pw.TextStyle(fontSize: 9.5)),
          ]),
        ]),
        pw.SizedBox(height: 10),
        pw.Container(
          width: double.infinity,
          padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: pw.BoxDecoration(color: PdfColors.blue50, border: pw.Border.all(color: PdfColors.blue200), borderRadius: pw.BorderRadius.circular(6)),
          child: pw.Text('FROM: ${fromLocation.toUpperCase()}   --->   TO: ${toLocation.toUpperCase()}',
              style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold, color: PdfColors.blue900)),
        ),
        pw.SizedBox(height: 12),
        pw.TableHelper.fromTextArray(
          headers: ['#', 'Code', 'Product', 'Available', 'Ordered', 'Issued', 'Unit Val', 'Issued Val (TZS)'],
          data: [
            for (var i = 0; i < lines.length; i++) [
              '${i + 1}',
              '${lines[i]['code'] ?? ''}',
              '${lines[i]['name'] ?? ''}',
              '${lines[i]['available'] ?? 0}',
              '${lines[i]['ordered'] ?? 0}',
              '${lines[i]['issued'] ?? 0}',
              money(lines[i]['unitValueTzs'] as num? ?? 0),
              money(lines[i]['issuedValueTzs'] as num? ?? 0),
            ]
          ],
          headerDecoration: const pw.BoxDecoration(color: PdfColors.blueGrey900),
          headerStyle: pw.TextStyle(color: PdfColors.white, fontSize: 9, fontWeight: pw.FontWeight.bold),
          cellStyle: const pw.TextStyle(fontSize: 9),
          cellPadding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
          cellAlignments: {
            3: pw.Alignment.centerRight,
            4: pw.Alignment.centerRight,
            5: pw.Alignment.centerRight,
            6: pw.Alignment.centerRight,
            7: pw.Alignment.centerRight,
          },
        ),
        pw.SizedBox(height: 12),
        pw.Row(mainAxisAlignment: pw.MainAxisAlignment.end, children: [
          pw.Container(
            width: 240,
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(border: pw.Border.all(color: PdfColors.grey400), borderRadius: pw.BorderRadius.circular(6)),
            child: pw.Column(children: [
              pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
                pw.Text('Total Units Issued:', style: const pw.TextStyle(fontSize: 9.5)),
                pw.Text(money(totalIssued), style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold)),
              ]),
              pw.SizedBox(height: 4),
              pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
                pw.Text('TOTAL VALUE:', style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
                pw.Text('TZS ${money(totalValue)}', style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
              ]),
            ]),
          ),
        ]),
        if (notes != null && notes.trim().isNotEmpty) ...[
          pw.SizedBox(height: 10),
          pw.Text('Note: ${notes.trim()}', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey800)),
        ],
        pw.SizedBox(height: 40),
        pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
          pw.Expanded(child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            pw.Container(height: 1, color: PdfColors.grey700),
            pw.SizedBox(height: 4),
            pw.Text('Issued By (Main Store): $reportBy', style: const pw.TextStyle(fontSize: 8.5)),
          ])),
          pw.SizedBox(width: 40),
          pw.Expanded(child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            pw.Container(height: 1, color: PdfColors.grey700),
            pw.SizedBox(height: 4),
            pw.Text('Received By ($toLocation): ________________', style: const pw.TextStyle(fontSize: 8.5)),
          ])),
        ]),
      ],
    ));
    return doc.save();
  }

  static Future<void> printOrSaveTransferVoucher({
    required String venueName,
    required String refNumber,
    required String fromLocation,
    required String toLocation,
    required String dateStr,
    required String reportBy,
    String? notes,
    required List<Map<String, dynamic>> lines,
  }) async {
    final bytes = await transferVoucherPdf(
      venueName: venueName, refNumber: refNumber, fromLocation: fromLocation,
      toLocation: toLocation, dateStr: dateStr, reportBy: reportBy, notes: notes, lines: lines,
    );
    await downloadReport(bytes, 'Magique-Transfer-$refNumber.pdf', 'application/pdf');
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
