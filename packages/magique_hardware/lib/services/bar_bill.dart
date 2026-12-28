import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_core/core/models/bar_models.dart';
import 'compact_receipt_typography.dart';
import 'workstation_hardware_store.dart';
import 'pos_report_download.dart';
import 'report_workbook.dart';

class BarBill {
  static Future<Uint8List> grnA4Pdf({required String venueName,required String grnNumber,required String supplierName,
    required String invoiceRef,required String locationName,required String dateStr,required String preparedBy,
    String? notes,required List<Map<String,dynamic>> lines}) => reportPdf('$venueName GRN $grnNumber',
      ['Code / Details','Product','Pack','Quantity','Units','Unit cost','Total TSh'],[
        ['Supplier: $supplierName','Invoice: $invoiceRef','Location: $locationName','Date: $dateStr','Prepared: $preparedBy',notes??'',''],
        for(final line in lines)['${line['code']??''}','${line['name']??''}','${line['pack']??''}','${line['qty']??''}',
          '${line['totalUnits']??''}','${line['unitCostTzs']??''}','${line['lineTotalTzs']??''}'],
      ]);
  static Future<Uint8List> transferVoucherPdf({required String venueName,required String refNumber,required String fromLocation,
    required String toLocation,required String dateStr,required String reportBy,String? notes,required List<Map<String,dynamic>> lines}) =>
      reportPdf('$venueName Transfer $refNumber',['Code / Details','Product','Available','Ordered','Issued','Unit value','Total TSh'],[
        ['From: $fromLocation','To: $toLocation','Date: $dateStr','By: $reportBy',notes??'','',''],
        for(final line in lines)['${line['code']??''}','${line['name']??''}','${line['available']??''}','${line['ordered']??''}',
          '${line['issued']??''}','${line['unitValueTzs']??''}','${line['issuedValueTzs']??''}'],
      ]);
  static Future<Uint8List> reportPdf(String title, List<String> headers, List<List<String>> rows,
      {bool thermal = false, int paperWidthMm = 80}) async {
    final date = DateTime.now().toUtc().add(const Duration(hours: 3)).toIso8601String().substring(0, 10);
    final style = CompactReceiptStyle.forWidth(paperWidthMm);
    final paper = thermal ? PdfPageFormat(paperWidthMm * PdfPageFormat.mm, 230 * PdfPageFormat.mm,
        marginAll: style.marginMm * PdfPageFormat.mm) : PdfPageFormat.a4;
    final logo = await _loungeLogo();
    final doc = pw.Document();
    doc.addPage(pw.MultiPage(
      maxPages: 250,
      pageFormat: paper,
      header: (_) => pw.Column(children: [
        pw.Center(child: pw.Image(logo, width: thermal ? style.logoSize : 36, height: thermal ? style.logoSize : 36)),
        pw.SizedBox(height: 2),
        pw.Text(
          CompactReceiptStyle.ascii(title),
          style: pw.TextStyle(fontSize: thermal ? style.headingSize : 11, fontWeight: pw.FontWeight.bold),
          textAlign: pw.TextAlign.center,
        ),
        pw.Text(
          '$date EAT',
          style: pw.TextStyle(fontSize: thermal ? style.metaSize : 8),
        ),
        style.divider(),
      ]),
      footer: (context) => pw.Align(
        alignment: pw.Alignment.centerRight,
        child: pw.Text(
          '${context.pageNumber} / ${context.pagesCount}',
          style: pw.TextStyle(fontSize: thermal ? style.metaSize : 7.5),
        ),
      ),
      build: (_) => thermal
          ? [
              for (final row in rows)
                pw.Padding(
                  padding: pw.EdgeInsets.symmetric(vertical: style.rowPaddingV),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      for (var i = 0; i < row.length && i < headers.length; i++)
                        if (row[i].isNotEmpty)
                          style.text(
                            '${headers[i]}: ${row[i]}',
                            size: i == row.length - 1 ? style.bodySize : style.metaSize,
                            bold: i == row.length - 1,
                          ),
                      style.divider(thickness: 0.3),
                    ],
                  ),
                ),
            ]
          : [
              pw.TableHelper.fromTextArray(
                headers: headers,
                data: rows,
                headerDecoration: const pw.BoxDecoration(color: PdfColors.grey200),
                cellStyle: const pw.TextStyle(fontSize: 8.2),
                headerStyle: pw.TextStyle(fontSize: 8.2, fontWeight: pw.FontWeight.bold),
                cellPadding: const pw.EdgeInsets.symmetric(vertical: 3, horizontal: 4),
              ),
            ],
    ));
    return doc.save();
  }

  static Future<void> printOrSaveGrnA4({required String venueName,required String grnNumber,required String supplierName,
    required String invoiceRef,required String locationName,required String dateStr,required String preparedBy,
    required List<Map<String,dynamic>> lines}) => report('$venueName GRN $grnNumber',
      ['Code / Details','Product','Pack','Quantity','Units','Unit cost','Total TSh'],[
        ['Supplier: $supplierName','Invoice: $invoiceRef','Location: $locationName','Date: $dateStr','Prepared: $preparedBy','',''],
        for(final line in lines)['${line['code']??''}','${line['name']??''}','${line['pack']??''}','${line['qty']??''}',
          '${line['totalUnits']??''}','${line['unitCostTzs']??''}','${line['lineTotalTzs']??''}'],
      ],'pdf');
  static Future<void> printOrSaveTransferVoucher({required String venueName,required String refNumber,required String fromLocation,
    required String toLocation,required String dateStr,required String reportBy,required List<Map<String,dynamic>> lines}) =>
      report('$venueName Transfer $refNumber',['Code / Details','Product','Available','Ordered','Issued','Unit value','Total TSh'],[
        ['From: $fromLocation','To: $toLocation','Date: $dateStr','By: $reportBy','','',''],
        for(final line in lines)['${line['code']??''}','${line['name']??''}','${line['available']??''}','${line['ordered']??''}',
          '${line['issued']??''}','${line['unitValueTzs']??''}','${line['issuedValueTzs']??''}'],
      ],'pdf');
  /// A document is sent only to its configured workstation printer.
  static Future<void> printDocument(String routeKey, Uint8List bytes, String name, {PdfPageFormat? format}) async {
    final config = await WorkstationHardwareStore.instance.load();
    final route = config.printRoutes[routeKey];
    if (route == null || route.isEmpty) {
      throw StateError('Chagua printer ya $routeKey kwenye Printer Setup / Configure this document printer first.');
    }
    final devices = await printers();
    final selected = devices.where((p) => p.url == route).firstOrNull;
    if (selected == null || !selected.isAvailable) {
      throw StateError('Printer ya $routeKey haipatikani / Configured printer unavailable.');
    }
    final ok = await Printing.directPrintPdf(printer: selected, name: name,
      format: format ?? PdfPageFormat.a4, dynamicLayout: false, onLayout: (_) => bytes);
    if (!ok) throw StateError('Print haijakubaliwa / Print was not accepted.');
  }

  static Future<void> report(
    String title,
    List<String> headers,
    List<List<String>> rows,
    String format, {
    int? paperWidthMm,
  }) async {
    final generated = DateTime.now().toUtc().add(const Duration(hours: 3));
    final date = generated.toIso8601String().substring(0, 10);
    final name = 'Magique-$title-$date';
    if (format == 'xlsx') {
      final asset = await rootBundle.load('packages/magique_hardware/assets/lounge.png');
      await downloadReport(
        Uint8List.fromList(reportWorkbook([
          ['Magical Lounge', title, date],
          headers,
          ...rows,
        ], asset.buffer.asUint8List(asset.offsetInBytes, asset.lengthInBytes))),
        '$name.xlsx',
        'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      );
      return;
    }
    final thermal = format == 'print';
    final printA4 = format == 'printA4';
    final config = thermal ? await WorkstationHardwareStore.instance.load() : null;
    final style = CompactReceiptStyle.forWidth(paperWidthMm ?? config?.receiptPaperWidthMm ?? 80);
    final paper = thermal
        ? PdfPageFormat(
            style.paperWidthMm * PdfPageFormat.mm,
            230 * PdfPageFormat.mm,
            marginAll: style.marginMm * PdfPageFormat.mm,
          )
        : PdfPageFormat.a4;
    final bytes = await reportPdf(title, headers, rows, thermal: thermal, paperWidthMm: style.paperWidthMm);
    if (thermal) {
      await printDocument('reports', bytes, name, format: paper);
    } else if (printA4) {
      await printDocument('reports', bytes, name, format: PdfPageFormat.a4);
    } else if (BarBill.windows || kIsWeb) {
      await downloadReport(bytes, '$name.pdf', 'application/pdf');
    } else {
      await Printing.sharePdf(bytes: bytes, filename: '$name.pdf');
    }
  }

  static bool _isMagicalLounge(Object? venue) =>
      venue.toString().trim().toLowerCase().contains('magical');

  static Future<pw.MemoryImage> _loungeLogo() async {
    final asset = await rootBundle.load('packages/magique_hardware/assets/lounge.png');
    return pw.MemoryImage(asset.buffer.asUint8List());
  }

  static Printer? findPrinter(List<Printer> devices, String? route) {
    if (route == null || route.trim().isEmpty) return null;
    final value = route.trim().toLowerCase();
    final exact = devices.where((p) => p.url.trim().toLowerCase() == value).firstOrNull;
    if (exact != null) return exact.isAvailable ? exact : null;
    final names = devices.where((p) => p.name.trim().toLowerCase() == value).toList();
    return names.length == 1 && names.single.isAvailable ? names.single : null;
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

  static Future<void> testPrinter(Printer printer, {int? paperWidthMm}) async {
    final width = paperWidthMm ?? (await WorkstationHardwareStore.instance.load()).receiptPaperWidthMm;
    final style = CompactReceiptStyle.forWidth(width);
    final doc = pw.Document();
    final page = style.infiniteRollPage();
    doc.addPage(pw.Page(
      pageFormat: page,
      build: (_) => pw.Column(
        mainAxisSize: pw.MainAxisSize.min,
        children: [
          style.text('MAGIQUE POS - PRINTER TEST', bold: true, size: style.headingSize, align: pw.TextAlign.center),
          style.metaText('Width: ${style.paperWidthMm}mm  |  Compact Scale'),
          style.divider(),
          style.itemHeader(),
          style.itemRow(qty: 1, name: 'Test Alignment Item (Long Name Wrap Check)', amount: 15000),
          style.divider(),
          style.pair('TOTAL TEST', 'TZS 15,000/=', bold: true, size: style.totalSize),
          style.metaText('Submitted to Windows spooler OK'),
        ],
      ),
    ));
    final bytes = await doc.save();
    final measuredHeight = doc.document.pdfPageList.pages.single.pageFormat.height;
    final format = style.clampMeasuredHeight(measuredHeight);
    if (!await Printing.directPrintPdf(
      printer: printer,
      name: 'Magique printer test',
      format: format,
      dynamicLayout: false,
      onLayout: (_) => bytes,
    )) {
      throw StateError('Printer rejected test');
    }
  }

  static Future<Printer?> stationPrinter(String stationId, {String? venue}) async {
    if (!windows) return null;
    final route = (await WorkstationHardwareStore.instance.load()).printRoutes['station:$stationId'];
    if (route == null) return null;
    return (await printers()).where((p) => p.url == route && p.isAvailable).firstOrNull;
  }

  static Future<Uint8List> buildStationTicketPdf(
    BarStationTicketModel ticket, {
    int paperWidthMm = 80,
    String? venueName,
    bool isReprint = false,
    int copyNumber = 0,
  }) async {
    final style = CompactReceiptStyle.forWidth(paperWidthMm);
    final doc = pw.Document();
    final logo = _isMagicalLounge(venueName) ? await _loungeLogo() : null;
    final page = style.infiniteRollPage();
    final activeItems = ticket.items.where((i) => !i.isVoided).toList();
    doc.addPage(pw.Page(
      pageFormat: page,
      build: (_) => pw.Column(
        mainAxisSize: pw.MainAxisSize.min,
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          if (logo != null) pw.Center(child: pw.Image(logo, width: style.logoSize * 0.9, height: style.logoSize * 0.9)),
          pw.Center(child: style.text(ticket.stationName.toUpperCase(), bold: true, size: style.headingSize)),
          pw.Center(child: style.metaText('ORDER TICKET / ODA  ${ticket.orderNumber}', bold: true)),
          if (isReprint || copyNumber > 0) style.reprintBanner(copyNumber),
          style.divider(),
          style.pair(ticket.tableOrTabLabel, ticket.waiterName, bold: true, size: style.bodySize),
          style.metaText(
            DateTime.now().toUtc().add(const Duration(hours: 3)).toIso8601String().substring(0, 16).replaceFirst('T', ' '),
          ),
          style.divider(),
          for (final item in activeItems)
            pw.Padding(
              padding: pw.EdgeInsets.symmetric(vertical: style.rowPaddingV),
              child: pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.SizedBox(width: style.qtyColWidth + 4, child: style.text('${item.quantity}x', bold: true)),
                  pw.Expanded(child: style.text(item.itemName)),
                ],
              ),
            ),
          style.divider(),
          style.metaText('Ticket: ${ticket.ticketNumber}', align: pw.TextAlign.center),
        ],
      ),
    ));
    return doc.save();
  }

  static Future<void> printStationTicket(
    BarStationTicketModel ticket,
    Printer printer, {
    String? venueName,
    bool isReprint = false,
    int copyNumber = 0,
  }) async {
    final config = await WorkstationHardwareStore.instance.load();
    final style = CompactReceiptStyle.forWidth(config.receiptPaperWidthMm);
    final doc = pw.Document();
    final logo = _isMagicalLounge(venueName) ? await _loungeLogo() : null;
    final page = style.infiniteRollPage();
    final activeItems = ticket.items.where((i) => !i.isVoided).toList();
    doc.addPage(pw.Page(
      pageFormat: page,
      build: (_) => pw.Column(
        mainAxisSize: pw.MainAxisSize.min,
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          if (logo != null) pw.Center(child: pw.Image(logo, width: style.logoSize * 0.9, height: style.logoSize * 0.9)),
          pw.Center(child: style.text(ticket.stationName.toUpperCase(), bold: true, size: style.headingSize)),
          pw.Center(child: style.metaText('ORDER TICKET / ODA  ${ticket.orderNumber}', bold: true)),
          if (isReprint || copyNumber > 0) style.reprintBanner(copyNumber),
          style.divider(),
          style.pair(ticket.tableOrTabLabel, ticket.waiterName, bold: true, size: style.bodySize),
          style.metaText(
            DateTime.now().toUtc().add(const Duration(hours: 3)).toIso8601String().substring(0, 16).replaceFirst('T', ' '),
          ),
          style.divider(),
          for (final item in activeItems)
            pw.Padding(
              padding: pw.EdgeInsets.symmetric(vertical: style.rowPaddingV),
              child: pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.SizedBox(width: style.qtyColWidth + 4, child: style.text('${item.quantity}x', bold: true)),
                  pw.Expanded(child: style.text(item.itemName)),
                ],
              ),
            ),
          style.divider(),
          style.metaText('Ticket: ${ticket.ticketNumber}', align: pw.TextAlign.center),
        ],
      ),
    ));
    final bytes = await doc.save();
    final measuredHeight = doc.document.pdfPageList.pages.single.pageFormat.height;
    final format = style.clampMeasuredHeight(measuredHeight);
    final sent = await Printing.directPrintPdf(
      printer: printer,
      name: ticket.ticketNumber,
      format: format,
      dynamicLayout: false,
      onLayout: (_) => bytes,
    );
    if (!sent) throw StateError('Printer rejected order ticket');
  }

  static Future<bool> printCustomerBill(Map<String, dynamic> snapshot, {int copy = 0}) async {
    final config = await WorkstationHardwareStore.instance.load();
    late PdfPageFormat paper;
    final bytes = await pdf(
      snapshot,
      copy,
      paperWidth: config.receiptPaperWidthMm,
      measured: (format) => paper = format,
    );
    final route = config.printRoutes['customerBill'];
    if (windows && (route != null || config.receiptPrinterName.isNotEmpty)) {
      final devices = await printers();
      final printer = route != null
          ? devices.where((p) => p.url == route).firstOrNull
          : devices.where((p) => p.name == config.receiptPrinterName || p.url == config.receiptTarget).firstOrNull;
      if (printer == null || !printer.isAvailable) throw StateError('Configured receipt printer is unavailable.');
      final sent = await Printing.directPrintPdf(
        printer: printer,
        name: 'Bill ${snapshot['number']}',
        format: paper,
        dynamicLayout: false,
        onLayout: (_) => bytes,
      );
      if (!sent) throw StateError('Printer rejected the bill.');
      return true;
    } else {
      return await Printing.layoutPdf(name: 'Bill ${snapshot['number']}', format: paper, onLayout: (_) => bytes);
    }
  }

  static bool get windows => !kIsWeb && defaultTargetPlatform == TargetPlatform.windows;
  static Future<List<Printer>> printers() => Printing.listPrinters();

  static Future<Map<String, dynamic>> settings(String venue) async {
    final prefs = await SharedPreferences.getInstance();
    return jsonDecode(prefs.getString('barPrinter.$venue') ?? '{}');
  }

  static Future<void> configure(String venue, String station, Printer? printer) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      'barPrinter.$venue',
      jsonEncode({'station': station, 'printer': printer?.url, 'name': printer?.name}),
    );
  }

  static String money(num n) => CompactReceiptStyle.money(n);

  static Future<Uint8List> pdf(
    Map<String, dynamic> b,
    int copy, {
    int paperWidth = 80,
    void Function(PdfPageFormat)? measured,
  }) async {
    final style = CompactReceiptStyle.forWidth(paperWidth);
    final doc = pw.Document();
    final items = (b['items'] as List? ?? const []);
    final magical = b['magical'] == true || _isMagicalLounge(b['venue']);
    final logo = magical ? await _loungeLogo() : null;
    final rawTime = b['time']?.toString();
    final when = rawTime == null || rawTime.isEmpty
        ? DateTime.now().toUtc().add(const Duration(hours: 3)).toIso8601String().substring(0, 16).replaceFirst('T', ' ')
        : DateTime.parse(rawTime).toUtc().add(const Duration(hours: 3)).toIso8601String().substring(0, 16).replaceFirst('T', ' ');
    final isReceipt = b['receipt'] == true;
    final isReprint = copy > 0 || b['isReprint'] == true;
    final discount = (b['discount'] as num?) ?? 0;

    final page = style.infiniteRollPage();
    doc.addPage(pw.Page(
      pageFormat: page,
      build: (_) => pw.Column(
        mainAxisSize: pw.MainAxisSize.min,
        children: [
          if (logo != null) pw.Image(logo, width: style.logoSize, height: style.logoSize),
          style.text(b['venue'] ?? 'MAGIQUE', bold: true, size: style.headingSize, align: pw.TextAlign.center),
          if (isReprint) style.reprintBanner(copy),
          style.text(
            isReceipt ? 'PAYMENT RECEIPT / RISITI YA MALIPO' : "CUSTOMER'S BILL / BILI YA MTEJA",
            bold: true,
            size: style.docTitleSize,
            align: pw.TextAlign.center,
          ),
          if (b['splitLabel'] != null && b['splitLabel'].toString().isNotEmpty)
            style.metaText('SPLIT: ${b['splitLabel']}', bold: true),
          if (b['amended'] == true) style.metaText('ADJUSTED ORDER / ODA IMEREKEBISHWA', bold: true),
          if ((b['sequence'] as num? ?? 0) > 1) style.metaText('NYONGEZA / ADDITION #${b['sequence']}', bold: true),
          style.divider(),
          style.pair(b['number']?.toString() ?? '', b['table']?.toString() ?? '', bold: true),
          style.pair('Waiter: ${b['waiter'] ?? '-'}', when, size: style.metaSize),
          style.divider(),
          style.itemHeader(),
          for (final i in items)
            style.itemRow(
              qty: (i['qty'] as num?) ?? 1,
              name: (i['name'] ?? '').toString(),
              amount: (i['amount'] as num?) ?? 0,
              unitPrice: i['price'] as num?,
              discount: (i['discount'] as num?) ?? 0,
            ),
          if (b['amended'] == true) ...[
            style.divider(),
            for (final a in (b['amendments'] as List? ?? const []))
              style.metaText('${a['from']} -> ${a['to'] ?? 'Removed'}: ${a['reason'] ?? ''}'),
          ],
          style.divider(),
          style.pair('SUBTOTAL', money(b['total'] as num? ?? 0), size: style.bodySize),
          if (discount > 0) style.pair('DISCOUNT', '-${money(discount)}', size: style.bodySize),
          if (isReceipt) ...[
            style.pair('PAID / MALIPO', 'TZS ${money(b['paidAmount'] ?? 0)}', bold: true, size: style.totalSize),
            style.pair('BALANCE', 'TZS ${money(b['balance'] as num? ?? 0)}/=', bold: true, size: style.bodySize),
            for (final p in (b['payments'] as List? ?? const []))
              style.pair(
                '  ${p['paymentMethod']}${p['referenceCode'] != null && p['referenceCode'].toString().isNotEmpty ? ' (${p['referenceCode']})' : ''}',
                money(p['amountTzs'] as num? ?? 0),
                size: style.metaSize,
              ),
          ] else if (b['paid'] != true) ...[
            pw.Container(
              color: PdfColors.grey200,
              padding: const pw.EdgeInsets.symmetric(vertical: 2.5, horizontal: 3),
              child: style.pair(
                'TOTAL DUE',
                'TZS ${money(b['balance'] as num? ?? 0)}/=',
                bold: true,
                size: style.totalSize,
              ),
            ),
            style.metaText('NOT A PAYMENT RECEIPT / HII SI RISITI YA MALIPO', bold: true, align: pw.TextAlign.center),
          ],
          style.divider(),
          if (magical && b['paid'] != true) style.metaText('M-PESA LIPA NAMBA: 36201460', bold: true),
          style.metaText('Non-fiscal internal receipt (not EFD)', align: pw.TextAlign.center),
          if (magical) style.metaText('THE LOUNGE EXPERIENCE', bold: true, align: pw.TextAlign.center),
        ],
      ),
    ));
    final result = await doc.save();
    final pageHeight = doc.document.pdfPageList.pages.single.pageFormat.height;
    measured?.call(style.clampMeasuredHeight(pageHeight));
    return result;
  }

  /// Compact Cash Handover Slip (58mm/80mm).
  static Future<Uint8List> buildHandoverSlipPdf(
    Map<String, dynamic> data, {
    int paperWidthMm = 80,
    void Function(PdfPageFormat)? measured,
  }) async {
    final style = CompactReceiptStyle.forWidth(paperWidthMm);
    final doc = pw.Document();
    doc.addPage(pw.Page(
      pageFormat: style.infiniteRollPage(),
      build: (_) => pw.Column(
        mainAxisSize: pw.MainAxisSize.min,
        children: [
          style.text('CASH HANDOVER SLIP', bold: true, size: style.headingSize, align: pw.TextAlign.center),
          style.metaText(data['referenceNumber']?.toString() ?? ''),
          style.divider(),
          style.pair('Staff', data['staffName']?.toString() ?? '-'),
          style.pair('Cashier', data['cashierName']?.toString() ?? '-'),
          style.pair('Type', data['handoverType']?.toString() ?? 'Threshold'),
          style.divider(),
          style.pair('Expected', 'TZS ${money(data['expectedCashTzs'] as num? ?? 0)}'),
          style.pair('Received', 'TZS ${money(data['actualReceivedTzs'] as num? ?? 0)}', bold: true, size: style.totalSize),
          style.pair('Difference', 'TZS ${money(data['differenceTzs'] as num? ?? 0)}', bold: true),
          if ((data['differenceReason'] ?? '').toString().isNotEmpty)
            style.metaText('Reason: ${data['differenceReason']}'),
          style.divider(),
          style.pair('Staff Sign', '______________'),
          style.pair('Cashier Sign', '______________'),
        ],
      ),
    ));
    final bytes = await doc.save();
    measured?.call(style.clampMeasuredHeight(doc.document.pdfPageList.pages.single.pageFormat.height));
    return bytes;
  }

  /// Compact Cashier Shift Closeout Slip (58mm/80mm).
  static Future<Uint8List> buildShiftCloseoutSlipPdf(
    Map<String, dynamic> c, {
    int paperWidthMm = 80,
    void Function(PdfPageFormat)? measured,
    bool isReprint = false,
  }) async {
    final style = CompactReceiptStyle.forWidth(paperWidthMm);
    final doc = pw.Document();
    doc.addPage(pw.Page(
      pageFormat: style.infiniteRollPage(),
      build: (_) => pw.Column(
        mainAxisSize: pw.MainAxisSize.min,
        children: [
          style.text('SHIFT CLOSEOUT REPORT', bold: true, size: style.headingSize, align: pw.TextAlign.center),
          style.metaText('${c['closeoutNumber'] ?? ''}  |  ${c['businessDate'] ?? ''}'),
          if (isReprint) style.reprintBanner(c['printCount'] as int? ?? 1),
          style.divider(),
          style.pair('Cashier', c['cashierName']?.toString() ?? '-'),
          style.pair('Shift', c['reportingShiftName']?.toString() ?? 'Unscheduled'),
          style.divider(),
          style.pair('Total Sales', money(c['salesTotalTzs'] as num? ?? 0), bold: true),
          style.pair('  Cash', money(c['cashPaymentsTzs'] as num? ?? 0), size: style.metaSize),
          style.pair('  Mobile', money(c['mobilePaymentsTzs'] as num? ?? 0), size: style.metaSize),
          style.pair('  Card', money(c['cardPaymentsTzs'] as num? ?? 0), size: style.metaSize),
          style.pair('  Prepaid Used', money(c['prepaidAppliedTzs'] as num? ?? 0), size: style.metaSize),
          style.pair('Discounts', money(c['discountsTotalTzs'] as num? ?? 0), size: style.metaSize),
          style.pair('Cancellations', money(c['cancellationsTotalTzs'] as num? ?? 0), size: style.metaSize),
          style.divider(),
          style.pair('Prepaid Deposits', money(c['prepaidDepositsTzs'] as num? ?? 0), size: style.metaSize),
          style.pair('Prepaid Refunds', money(c['prepaidRefundsTzs'] as num? ?? 0), size: style.metaSize),
          style.pair('Expenses', money(c['expensesTotalTzs'] as num? ?? 0), size: style.metaSize),
          style.divider(),
          style.pair('Expected Drawer', 'TZS ${money(c['expectedCashInDrawerTzs'] as num? ?? 0)}', bold: true),
          style.pair('Counted Cash', 'TZS ${money(c['countedCashTzs'] as num? ?? 0)}', bold: true, size: style.totalSize),
          style.pair('Variance', 'TZS ${money(c['cashVarianceTzs'] as num? ?? 0)}', bold: true),
          style.divider(),
          style.pair('Pending Bills (${c['outstandingPendingBillsCount'] ?? 0})', money(c['outstandingPendingBillsTotalTzs'] as num? ?? 0), size: style.metaSize),
          style.metaText('Disposition: ${c['pendingBillsDisposition'] ?? 'CarryForward'}'),
        ],
      ),
    ));
    final bytes = await doc.save();
    measured?.call(style.clampMeasuredHeight(doc.document.pdfPageList.pages.single.pageFormat.height));
    return bytes;
  }

  static Future<void> printHandoverSlip(Map<String, dynamic> data) async {
    final cfg = await WorkstationHardwareStore.instance.load();
    PdfPageFormat? paper;
    final bytes = await buildHandoverSlipPdf(data, paperWidthMm: cfg.receiptPaperWidthMm, measured: (f) => paper = f);
    await printDocument('cashHandover', bytes, data['referenceNumber']?.toString() ?? 'Handover', format: paper);
  }
  static Future<void> printCloseoutSlip(Map<String, dynamic> data) async {
    final cfg = await WorkstationHardwareStore.instance.load();
    PdfPageFormat? paper;
    final bytes = await buildShiftCloseoutSlipPdf(data, paperWidthMm: cfg.receiptPaperWidthMm, measured: (f) => paper = f);
    await printDocument('closeout', bytes, data['closeoutNumber']?.toString() ?? 'Closeout', format: paper);
  }

  static Future<void> printPaymentReceipt(String venue, String billSnapshot, {int copy = 0}) async {
    if (!windows) return;
    final config = await WorkstationHardwareStore.instance.load();
    final cfg = await settings(venue);
    final route = config.printRoutes['paymentReceipt'] ?? cfg['printer'];
    if (route == null) throw StateError('Choose a counter printer');
    final printer = (await printers()).where((p) => p.url == route).firstOrNull;
    if (printer == null || !printer.isAvailable) throw StateError('Printer offline');
    final b = jsonDecode(billSnapshot) as Map<String, dynamic>;
    b['venue'] = venue;
    b['magical'] = _isMagicalLounge(venue);
    late PdfPageFormat paper;
    final bytes = await pdf(b, copy, paperWidth: config.receiptPaperWidthMm, measured: (f) => paper = f);
    final sent = await Printing.directPrintPdf(
      printer: printer,
      name: 'PAID ${b['number']}',
      format: paper,
      dynamicLayout: false,
      onLayout: (_) => bytes,
    );
    if (!sent) throw StateError('Check printer');
  }

  static final Set<String> _busy = {};
  static Future<void> dispatch(
    String venue,
    String station, {
    required Map<String, dynamic> copy,
  }) async {
    if (!windows || !_busy.add(station)) {
      throw StateError('Printer busy');
    }
    try {
      final config = await WorkstationHardwareStore.instance.load();
      final cfg = await settings(venue);
      final route = config.printRoutes['customerBill'] ?? cfg['printer'];
      if (cfg['station'] != station || route == null) return;
      final printer = (await printers()).where((p) => p.url == route).firstOrNull;
      if (printer == null || !printer.isAvailable) throw StateError('Printer offline');
      Future<Map<String, dynamic>> call(String action, Map<String, dynamic> args) async {
        final res = await ApiService.barControls(venue, action: 'till/$action', body: {'stationId': station, ...args});
        if (res['error'] != null) throw StateError(res['error']);
        return res;
      }

      final job = await call('copy', copy);
      final b = jsonDecode(job['billSnapshot']);
      b['venue'] = job['venue'];
      b['magical'] = _isMagicalLounge(job['venue']);
      late PdfPageFormat paper;
      final bytes = await pdf(b, job['copy'], paperWidth: config.receiptPaperWidthMm, measured: (f) => paper = f);
      final sent = await Printing.directPrintPdf(
        printer: printer,
        name: b['number'],
        format: paper,
        dynamicLayout: false,
        onLayout: (_) => bytes,
      );
      if (!sent) throw StateError('Check printer / Kagua printa');
      await call('ack', {'ticketId': job['id'], 'token': job['printToken']});
    } finally {
      _busy.remove(station);
    }
  }
}
