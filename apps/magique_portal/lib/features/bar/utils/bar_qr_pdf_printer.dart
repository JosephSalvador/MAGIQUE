import 'package:flutter/foundation.dart';
import 'package:magique_core/core/models/bar_models.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

/// Generates printable PDF table QR stickers (for VIP tracked tables / lodge rooms)
/// plus a General Venue Poster QR (for table-free Regular / Walk-In areas).
/// Every card shows: venue, table/room, QR, call-to-action and the short link in text.
class BarQrPdfPrinter {
  static String get _base => kIsWeb ? Uri.base.origin : 'https://magique.joberthix.xyz';

  static String buildGuestUrl(String qrToken) => '$_base/?table=$qrToken';

  /// Link printed under the QR in plain text (works if the camera can't scan).
  static String buildShortLink(String qrToken) {
    final host = Uri.parse(_base).host;
    return '$host/?table=$qrToken';
  }

  static pw.Widget _card({
    required String venueName,
    required String title,
    String? subtitle,
    required String token,
    required bool isSwahili,
    double qrSize = 140,
  }) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(14),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(width: 1.5, color: PdfColors.grey800),
        borderRadius: pw.BorderRadius.circular(10),
      ),
      child: pw.Column(
        mainAxisAlignment: pw.MainAxisAlignment.center,
        children: [
          pw.Text(venueName.toUpperCase(), style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 4),
          pw.Text(title, style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold)),
          if (subtitle != null && subtitle.isNotEmpty)
            pw.Text(subtitle, style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700)),
          pw.SizedBox(height: 10),
          pw.BarcodeWidget(
            barcode: pw.Barcode.qrCode(),
            data: buildGuestUrl(token),
            width: qrSize,
            height: qrSize,
          ),
          pw.SizedBox(height: 8),
          pw.Text(
            isSwahili ? 'SKANI KUONA MENYU & KUAGIZA' : 'SCAN FOR MENU & ORDER',
            style: pw.TextStyle(fontSize: 10.5, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 2),
          pw.Text(
            isSwahili ? 'Menyu | Agiza | Bili | Ita Mhudumu' : 'Menu | Order | Bill | Call Waiter',
            style: const pw.TextStyle(fontSize: 8.5, color: PdfColors.grey700),
          ),
          pw.SizedBox(height: 6),
          pw.Text(
            buildShortLink(token),
            style: const pw.TextStyle(fontSize: 8.5, color: PdfColors.blueGrey700),
          ),
        ],
      ),
    );
  }

  static Future<void> printTableQrPack({
    required BarWorkspaceSnapshot snapshot,
    required bool isSwahili,
    VenueZoneModel? onlyZone,
    VenueTableModel? onlyTable,
    bool universalOnly = false,
    String? universalQrToken,
    String? venueTitle,
  }) async {
    final doc = pw.Document();
    final cfg = snapshot.guestConfig;
    final venueName = (venueTitle != null && venueTitle.trim().isNotEmpty)
        ? venueTitle.trim()
        : (cfg?.venueDisplayName ?? 'Magique Lounge');
    final venueToken = (universalQrToken != null && universalQrToken.trim().isNotEmpty)
        ? universalQrToken.trim()
        : cfg?.venueQrToken;

    if (universalOnly && venueToken != null && venueToken.isNotEmpty) {
      doc.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          build: (ctx) => pw.Center(
            child: _card(
              venueName: venueName,
              title: isSwahili ? 'MENYU & ODA' : 'MENU & ORDER',
              subtitle: isSwahili
                  ? 'Skani hapa | Tazama Menyu | Agiza Moja kwa Moja'
                  : 'Scan once | View Menu | Order Instantly',
              token: venueToken,
              isSwahili: isSwahili,
              qrSize: 220,
            ),
          ),
        ),
      );
      await Printing.layoutPdf(
        onLayout: (format) async => doc.save(),
        name: '${venueName.replaceAll(' ', '_')}_Universal_QR.pdf',
      );
      return;
    }

    final trackedTables = snapshot.zones
        .where((z) => !z.isTableFree)
        .where((z) => onlyZone == null || z.id == onlyZone.id)
        .expand((z) => z.tables.map((t) => (zone: z, table: t)))
        .where((e) => onlyTable == null || e.table.id == onlyTable.id)
        .toList();

    final showVenuePoster =
        onlyZone == null && onlyTable == null && venueToken != null && venueToken.isNotEmpty;

    if (showVenuePoster) {
      doc.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          build: (ctx) => pw.Center(
            child: pw.SizedBox(
              width: 360,
              child: _card(
                venueName: venueName,
                title: isSwahili ? 'MENYU' : 'MENU',
                subtitle: isSwahili ? 'Kaunta | Wi-Fi | Zawadi' : 'Walk-In | Wi-Fi | Rewards',
                token: venueToken,
                isSwahili: isSwahili,
                qrSize: 220,
              ),
            ),
          ),
        ),
      );
    }

    for (var i = 0; i < trackedTables.length; i += 4) {
      final slice = trackedTables.skip(i).take(4).toList();
      doc.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          build: (ctx) => pw.GridView(
            crossAxisCount: 2,
            crossAxisSpacing: 16,
            mainAxisSpacing: 16,
            children: slice.map((item) {
              final token = item.table.qrToken.isNotEmpty ? item.table.qrToken : (venueToken ?? item.table.id);
              return _card(
                venueName: venueName,
                title: item.table.label,
                subtitle: item.zone.name,
                token: token,
                isSwahili: isSwahili,
              );
            }).toList(),
          ),
        ),
      );
    }

    if (!showVenuePoster && trackedTables.isEmpty) return;
    await Printing.layoutPdf(onLayout: (_) async => doc.save());
  }
}
