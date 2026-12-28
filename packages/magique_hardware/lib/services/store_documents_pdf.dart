import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'compact_receipt_typography.dart';

/// A4 Storekeeper documents matching legacy MyPOS reference printouts (29.png, 33.png, 34.png).
/// Keeps readable A4 scaling (not tiny thermal fonts).
class StoreDocumentsPdf {
  static String _money(num v) => CompactReceiptStyle.money(v);

  /// A4 Goods Received Note (GRN) matching screenshot 29.png.
  static Future<Uint8List> buildGrnA4Pdf({
    required String venueName,
    required String grnNumber,
    required String locationName,
    required String vendorName,
    required String dateStr,
    String? invoiceNo,
    String? lpoNo,
    required List<Map<String, dynamic>> lines,
    required String preparedBy,
    required String checkedBy,
  }) async {
    final doc = pw.Document();
    final total = lines.fold<double>(0, (s, l) => s + ((l['amount'] as num?)?.toDouble() ?? 0));

    doc.addPage(pw.Page(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(28),
      build: (_) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Center(
            child: pw.Text(venueName.toUpperCase(),
                style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold, color: PdfColors.teal800)),
          ),
          pw.SizedBox(height: 6),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text('Location: $locationName', style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
              pw.Text('No. $grnNumber', style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
            ],
          ),
          pw.SizedBox(height: 4),
          pw.Center(
            child: pw.Text('GOODS RECEIVED NOTE',
                style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold, color: PdfColors.red900)),
          ),
          pw.SizedBox(height: 10),
          pw.Container(
            decoration: pw.BoxDecoration(border: pw.Border.all(width: 0.7)),
            padding: const pw.EdgeInsets.all(8),
            child: pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Expanded(
                  child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                    pw.Text('Vendor: $vendorName', style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
                  ]),
                ),
                pw.Expanded(
                  child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                    pw.Text('Date: $dateStr', style: const pw.TextStyle(fontSize: 9.5)),
                    pw.Text('Invoice No: ${invoiceNo?.isNotEmpty == true ? invoiceNo : '___________________'}',
                        style: const pw.TextStyle(fontSize: 9.5)),
                    pw.Text('LPO #: ${lpoNo?.isNotEmpty == true ? lpoNo : 'n/a'}',
                        style: const pw.TextStyle(fontSize: 9.5)),
                  ]),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 14),
          pw.TableHelper.fromTextArray(
            headers: ['PRODUCT', 'UNIT', 'QTY', 'PACK', 'Pc(s)', 'RATE', 'AMOUNT'],
            data: [
              for (final l in lines)
                [
                  (l['product'] ?? '').toString(),
                  (l['unit'] ?? 'Unit').toString(),
                  _money(l['qty'] as num? ?? 0),
                  _money(l['pack'] as num? ?? 1),
                  _money(l['pieces'] as num? ?? l['qty'] as num? ?? 0),
                  _money(l['rate'] as num? ?? 0),
                  _money(l['amount'] as num? ?? 0),
                ],
            ],
            headerDecoration: const pw.BoxDecoration(color: PdfColors.grey300),
            headerStyle: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold),
            cellStyle: const pw.TextStyle(fontSize: 9),
            cellPadding: const pw.EdgeInsets.symmetric(vertical: 4, horizontal: 5),
            columnWidths: {
              0: const pw.FlexColumnWidth(3.2),
              1: const pw.FlexColumnWidth(1.0),
              2: const pw.FlexColumnWidth(0.8),
              3: const pw.FlexColumnWidth(0.8),
              4: const pw.FlexColumnWidth(0.8),
              5: const pw.FlexColumnWidth(1.2),
              6: const pw.FlexColumnWidth(1.3),
            },
          ),
          pw.Align(
            alignment: pw.Alignment.centerRight,
            child: pw.Container(
              width: 180,
              padding: const pw.EdgeInsets.symmetric(vertical: 5, horizontal: 8),
              decoration: pw.BoxDecoration(border: pw.Border.all(width: 0.7)),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text('TOTAL', style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
                  pw.Text('TZS ${_money(total)}', style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
                ],
              ),
            ),
          ),
          pw.Spacer(),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text('Prepared By: $preparedBy  ________________', style: const pw.TextStyle(fontSize: 9.5)),
              pw.Text('Checked By: $checkedBy  ________________', style: const pw.TextStyle(fontSize: 9.5)),
            ],
          ),
        ],
      ),
    ));
    return doc.save();
  }

  /// A4 Inter-Store Stock Transfer Note matching screenshot 33.png.
  static Future<Uint8List> buildTransferNoteA4Pdf({
    required String venueName,
    required String refNumber,
    required String fromLocation,
    required String toLocation,
    required String dateStr,
    required String reportBy,
    required List<Map<String, dynamic>> lines,
  }) async {
    final doc = pw.Document();
    final reqVal = lines.fold<double>(0, (s, l) => s + ((l['reqValue'] as num?)?.toDouble() ?? 0));
    final issVal = lines.fold<double>(0, (s, l) => s + ((l['issuedValue'] as num?)?.toDouble() ?? 0));

    doc.addPage(pw.Page(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(28),
      build: (_) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Center(child: pw.Text(venueName.toUpperCase(), style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold))),
          pw.Center(child: pw.Text('STOCK-TRANSFER', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold))),
          pw.Center(child: pw.Text('$fromLocation TO $toLocation', style: const pw.TextStyle(fontSize: 10))),
          pw.Center(child: pw.Text(dateStr, style: const pw.TextStyle(fontSize: 9))),
          pw.SizedBox(height: 10),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text('Ref#: $refNumber', style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
              pw.Text('Report By: $reportBy', style: const pw.TextStyle(fontSize: 10)),
            ],
          ),
          pw.SizedBox(height: 8),
          pw.Text(
            '${lines.length} ITEMS | REQUESTED VALUE: TZS ${_money(reqVal)}/= | ISSUED VALUE: TZS ${_money(issVal)}/=',
            style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 8),
          pw.TableHelper.fromTextArray(
            headers: ['Product name', 'Unit', 'Ordered', 'Issued', 'Req Value', 'Issued Value'],
            data: [
              for (final l in lines)
                [
                  (l['product'] ?? '').toString(),
                  (l['unit'] ?? 'Unit').toString(),
                  _money(l['ordered'] as num? ?? 0),
                  _money(l['issued'] as num? ?? 0),
                  _money(l['reqValue'] as num? ?? 0),
                  _money(l['issuedValue'] as num? ?? 0),
                ],
            ],
            headerDecoration: const pw.BoxDecoration(color: PdfColors.grey300),
            headerStyle: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold),
            cellStyle: const pw.TextStyle(fontSize: 9),
            cellPadding: const pw.EdgeInsets.symmetric(vertical: 4, horizontal: 5),
          ),
          pw.Spacer(),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text('Dispatched By: ___________________', style: const pw.TextStyle(fontSize: 9.5)),
              pw.Text('Received By: ___________________', style: const pw.TextStyle(fontSize: 9.5)),
            ],
          ),
        ],
      ),
    ));
    return doc.save();
  }
}
