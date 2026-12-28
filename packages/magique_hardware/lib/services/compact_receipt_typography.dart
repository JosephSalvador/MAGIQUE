import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

/// Shared compact typography tokens for all thermal printed receipts (58mm & 80mm).
/// Uses normal compact print-scale sizes and bold emphasis rather than oversized headers
/// or double-width/double-height banners.
class CompactReceiptStyle {
  final int paperWidthMm;
  final double marginMm;
  final double logoSize;
  final double headingSize;
  final double docTitleSize;
  final double totalSize;
  final double bodySize;
  final double metaSize;
  final double reprintSize;
  final double dividerHeight;
  final double rowPaddingV;
  final double qtyColWidth;
  final double priceColWidth;
  final double amountColWidth;

  const CompactReceiptStyle({
    required this.paperWidthMm,
    required this.marginMm,
    required this.logoSize,
    required this.headingSize,
    required this.docTitleSize,
    required this.totalSize,
    required this.bodySize,
    required this.metaSize,
    required this.reprintSize,
    required this.dividerHeight,
    required this.rowPaddingV,
    required this.qtyColWidth,
    required this.priceColWidth,
    required this.amountColWidth,
  });

  factory CompactReceiptStyle.forWidth(int paperWidthMm) {
    final is58 = paperWidthMm <= 60;
    if (is58) {
      return const CompactReceiptStyle(
        paperWidthMm: 58,
        marginMm: 2.5,
        logoSize: 24,
        headingSize: 9.5,
        docTitleSize: 8.5,
        totalSize: 9.5,
        bodySize: 7.5,
        metaSize: 6.8,
        reprintSize: 8.5,
        dividerHeight: 3.5,
        rowPaddingV: 1.0,
        qtyColWidth: 16,
        priceColWidth: 32,
        amountColWidth: 38,
      );
    }
    return const CompactReceiptStyle(
      paperWidthMm: 80,
      marginMm: 3.0,
      logoSize: 28,
      headingSize: 10.5,
      docTitleSize: 9.5,
      totalSize: 10.0,
      bodySize: 8.2,
      metaSize: 7.2,
      reprintSize: 9.0,
      dividerHeight: 4.0,
      rowPaddingV: 1.4,
      qtyColWidth: 20,
      priceColWidth: 40,
      amountColWidth: 48,
    );
  }

  PdfPageFormat infiniteRollPage() => PdfPageFormat(
        paperWidthMm * PdfPageFormat.mm,
        double.infinity,
        marginAll: marginMm * PdfPageFormat.mm,
      );

  /// Windows printer drivers rotate pages that are wider than they are tall.
  PdfPageFormat clampMeasuredHeight(double measuredHeightPt) {
    if (!measuredHeightPt.isFinite) {
      throw StateError('Invalid receipt paper height');
    }
    final minHeight = (paperWidthMm + 2) * PdfPageFormat.mm;
    return PdfPageFormat(
      paperWidthMm * PdfPageFormat.mm,
      measuredHeightPt < minHeight ? minHeight : measuredHeightPt,
    );
  }

  static String ascii(Object? value) =>
      (value ?? '').toString().replaceAll(RegExp(r'[^\x20-\x7e]'), '?');

  static String money(num n) => n
      .toStringAsFixed(n % 1 == 0 ? 0 : 2)
      .replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+(?!\d))'), (m) => '${m[1]},');

  pw.Widget text(
    Object? value, {
    bool bold = false,
    double? size,
    pw.TextAlign align = pw.TextAlign.left,
  }) =>
      pw.Text(
        ascii(value),
        textAlign: align,
        style: pw.TextStyle(
          fontSize: size ?? bodySize,
          fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
          lineSpacing: 0.6,
        ),
      );

  pw.Widget metaText(Object? value, {bool bold = false, pw.TextAlign align = pw.TextAlign.left}) =>
      text(value, bold: bold, size: metaSize, align: align);

  pw.Widget pair(String left, String right, {bool bold = false, double? size}) => pw.Padding(
        padding: pw.EdgeInsets.symmetric(vertical: rowPaddingV * 0.6),
        child: pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Expanded(child: text(left, bold: bold, size: size)),
            pw.SizedBox(width: 4),
            text(right, bold: bold, size: size, align: pw.TextAlign.right),
          ],
        ),
      );

  pw.Widget divider({double thickness = 0.5}) => pw.Divider(height: dividerHeight, thickness: thickness);

  pw.Widget reprintBanner(int copyNumber) => pw.Container(
        width: double.infinity,
        margin: const pw.EdgeInsets.symmetric(vertical: 2),
        padding: const pw.EdgeInsets.symmetric(vertical: 1.5, horizontal: 3),
        decoration: pw.BoxDecoration(
          border: pw.Border.all(width: 0.8),
        ),
        child: pw.Center(
          child: text(
            copyNumber > 0 ? '*** REPRINT #$copyNumber ***' : '*** REPRINT ***',
            bold: true,
            size: reprintSize,
          ),
        ),
      );

  pw.Widget itemHeader() => pw.Container(
        color: PdfColors.grey200,
        padding: const pw.EdgeInsets.symmetric(vertical: 2, horizontal: 2),
        child: pw.Row(
          children: [
            pw.SizedBox(width: qtyColWidth, child: text('QTY', bold: true, size: metaSize)),
            pw.Expanded(child: text('ITEM', bold: true, size: metaSize)),
            pw.SizedBox(
              width: amountColWidth,
              child: text('AMOUNT', bold: true, size: metaSize, align: pw.TextAlign.right),
            ),
          ],
        ),
      );

  pw.Widget itemRow({
    required num qty,
    required String name,
    required num amount,
    num? unitPrice,
    num discount = 0,
  }) =>
      pw.Padding(
        padding: pw.EdgeInsets.symmetric(vertical: rowPaddingV),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.SizedBox(
                  width: qtyColWidth,
                  child: text('${qty % 1 == 0 ? qty.toInt() : qty}', bold: true),
                ),
                pw.Expanded(child: text(name)),
                pw.SizedBox(width: 3),
                pw.SizedBox(
                  width: amountColWidth,
                  child: text(money(amount), align: pw.TextAlign.right),
                ),
              ],
            ),
            if (unitPrice != null && qty > 1)
              pw.Padding(
                padding: pw.EdgeInsets.only(left: qtyColWidth),
                child: metaText('@ ${money(unitPrice)}${discount > 0 ? ' (-${money(discount)})' : ''}'),
              )
            else if (discount > 0)
              pw.Padding(
                padding: pw.EdgeInsets.only(left: qtyColWidth),
                child: metaText('Discount: -${money(discount)}'),
              ),
          ],
        ),
      );
}
