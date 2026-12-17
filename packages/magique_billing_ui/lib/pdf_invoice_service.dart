import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:magique_core/core/models/app_models.dart' show BusinessUnit;
import 'package:magique_core/core/models/invoice_models.dart';
import 'package:magique_ui/core/theme/app_theme.dart';

class PdfInvoiceService {
  static Future<Uint8List> generateInvoicePdf(
    Invoice invoice, {
    BusinessUnit? businessUnit,
  }) async {
    final pdf = pw.Document();

    // Determine branding based on Business Unit
    PdfColor primaryColor = PdfColor.fromHex('#0F172A'); // Default dark
    if (invoice.businessUnitName.contains('Media')) {
      primaryColor = PdfColor.fromHex('#2563EB'); // Blue
    } else if (invoice.businessUnitName.contains('Lounge')) {
      primaryColor = PdfColor.fromHex('#D97706'); // Gold/Amber
    } else if (invoice.businessUnitName.contains('Events')) {
      primaryColor = PdfColor.fromHex('#7C3AED'); // Purple
    }

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (context) {
          final isDelivery = invoice.documentType == DocumentType.deliveryNote;
          final isQuote = invoice.documentType == DocumentType.quotation;

          return [
            if (invoice.status == InvoiceStatus.cancelled) ...[
              pw.Container(
                width: double.infinity,
                margin: const pw.EdgeInsets.only(bottom: 12),
                padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: pw.BoxDecoration(
                  color: PdfColors.red50,
                  border: pw.Border.all(color: PdfColors.red400),
                  borderRadius: pw.BorderRadius.circular(4),
                ),
                child: pw.Center(
                  child: pw.Text(
                    'VOID / CANCELLED DOCUMENT — NOT VALID FOR FISCAL SETTLEMENT',
                    style: pw.TextStyle(color: PdfColors.red800, fontSize: 10, fontWeight: pw.FontWeight.bold),
                  ),
                ),
              ),
            ],
            _buildHeader(invoice, primaryColor),
            pw.SizedBox(height: 18),
            _buildAddresses(invoice, businessUnit: businessUnit),
            pw.SizedBox(height: 22),
            if (isDelivery)
              _buildDeliveryLineItems(invoice, primaryColor)
            else
              _buildLineItems(invoice, primaryColor),
            pw.SizedBox(height: 18),
            if (isDelivery)
              _buildDeliveryLogisticsAndSignatures(invoice, primaryColor)
            else ...[
              _buildTotals(invoice, primaryColor),
              pw.SizedBox(height: 18),
              if (isQuote)
                _buildQuotationAcceptanceBlock(invoice, primaryColor)
              else
                _buildBankingAndQrBlock(invoice, primaryColor, businessUnit: businessUnit),
              if (invoice.payments.isNotEmpty) ...[
                pw.SizedBox(height: 20),
                _buildPaymentHistoryTable(invoice, primaryColor),
              ],
            ],
            if (invoice.notes != null && invoice.notes!.isNotEmpty) ...[
              pw.SizedBox(height: 20),
              _buildNotes(invoice.notes!),
            ],
          ];
        },
        footer: (context) => _buildFooter(invoice),
      ),
    );

    return pdf.save();
  }

  static Future<Uint8List> generateClientStatementPdf(
    ClientProfile client,
    List<Invoice> invoices,
    DateTime startDate,
    DateTime endDate,
  ) async {
    final pdf = pw.Document();
    final primaryColor = PdfColor.fromHex('#0F172A');

    // Chronologically sort commercial transactions (exclude cancelled, draft, pro-forma, quote, delivery note)
    final entries = <_StatementEntry>[];
    for (final inv in invoices) {
      final matchesClient = inv.registeredClient?.id == client.id ||
          inv.clientDisplayName.toLowerCase() == client.name.toLowerCase();
      final isStatementDocument = inv.isReceivable || inv.documentType == DocumentType.creditNote;
      if (matchesClient && isStatementDocument && inv.status != InvoiceStatus.cancelled) {
        if (inv.documentType == DocumentType.creditNote) {
          entries.add(_StatementEntry(
            date: inv.issueDate,
            type: 'CREDIT',
            docNum: inv.invoiceNumber,
            description: 'Credit Note ${inv.invoiceNumber}',
            debit: 0,
            credit: inv.grandTotal,
          ));
        } else {
          entries.add(_StatementEntry(
            date: inv.issueDate,
            type: 'INVOICE',
            docNum: inv.invoiceNumber,
            description: 'Tax Invoice ${inv.invoiceNumber}',
            debit: inv.grandTotal,
            credit: 0,
          ));
        }
        for (final p in inv.payments) {
          entries.add(_StatementEntry(
            date: p.date,
            type: 'PAYMENT',
            docNum: inv.invoiceNumber,
            description: 'Payment (${p.paymentMethod}${p.referenceNote != null ? " · ${p.referenceNote}" : ""})',
            debit: 0,
            credit: p.amount,
          ));
        }
      }
    }

    entries.sort((a, b) => a.date.compareTo(b.date));

    double runningBalance = 0;
    final rows = <List<String>>[];

    for (final e in entries) {
      if (e.date.isBefore(startDate)) {
        runningBalance += (e.debit - e.credit);
        continue;
      }
      if (e.date.isAfter(endDate)) continue;
      runningBalance += (e.debit - e.credit);
      rows.add([
        e.date.toString().split(' ')[0],
        e.type,
        e.docNum,
        e.description,
        e.debit > 0 ? formatTzs(e.debit) : '-',
        e.credit > 0 ? formatTzs(e.credit) : '-',
        formatTzs(runningBalance),
      ]);
    }

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (context) {
          return [
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text('STATEMENT OF ACCOUNT', style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold, color: primaryColor)),
                    pw.SizedBox(height: 4),
                    pw.Text('Magique Group Holding', style: const pw.TextStyle(fontSize: 12, color: PdfColors.grey700)),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text('DATE RANGE', style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: PdfColors.grey600)),
                    pw.Text('${startDate.toString().split(' ')[0]} to ${endDate.toString().split(' ')[0]}', style: const pw.TextStyle(fontSize: 11)),
                  ],
                ),
              ],
            ),
            pw.SizedBox(height: 20),
            pw.Container(
              padding: const pw.EdgeInsets.all(12),
              decoration: pw.BoxDecoration(color: PdfColors.grey100, borderRadius: pw.BorderRadius.circular(6)),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text('CLIENT NAME:', style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: PdfColors.grey600)),
                      pw.Text(client.name, style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
                      if (client.tinNumber != null) pw.Text('TIN: ${client.tinNumber}', style: const pw.TextStyle(fontSize: 10)),
                    ],
                  ),
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      pw.Text('CLOSING OUTSTANDING BALANCE:', style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: PdfColors.grey600)),
                      pw.Text(formatTzs(runningBalance), style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold, color: primaryColor)),
                    ],
                  ),
                ],
              ),
            ),
            pw.SizedBox(height: 24),
            pw.TableHelper.fromTextArray(
              headers: ['Date', 'Type', 'Doc #', 'Description', 'Invoiced (Debit)', 'Paid (Credit)', 'Balance'],
              data: rows,
              border: const pw.TableBorder(bottom: pw.BorderSide(color: PdfColors.grey300), horizontalInside: pw.BorderSide(color: PdfColors.grey200)),
              headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9, color: PdfColors.white),
              headerDecoration: pw.BoxDecoration(color: primaryColor),
              cellHeight: 22,
              cellStyle: const pw.TextStyle(fontSize: 8),
              cellAlignments: {
                0: pw.Alignment.centerLeft,
                1: pw.Alignment.centerLeft,
                2: pw.Alignment.centerLeft,
                3: pw.Alignment.centerLeft,
                4: pw.Alignment.centerRight,
                5: pw.Alignment.centerRight,
                6: pw.Alignment.centerRight,
              },
            ),
          ];
        },
      ),
    );

    return pdf.save();
  }

  static pw.Widget _buildHeader(Invoice invoice, PdfColor color) {
    String docTitle;
    String docSubtitle;
    switch (invoice.documentType) {
      case DocumentType.deliveryNote:
        docTitle = 'DELIVERY NOTE';
        docSubtitle = 'EQUIPMENT DISPATCH & WAYBILL';
        break;
      case DocumentType.quotation:
        docTitle = 'QUOTATION';
        docSubtitle = 'COMMERCIAL BID & PROPOSAL';
        break;
      case DocumentType.proForma:
        docTitle = 'PRO-FORMA INVOICE';
        docSubtitle = 'ADVANCE PROCUREMENT NOTICE';
        break;
      case DocumentType.creditNote:
        docTitle = 'CREDIT NOTE';
        docSubtitle = 'FISCAL ADJUSTMENT MEMO';
        break;
      case DocumentType.receipt:
        docTitle = 'PAYMENT RECEIPT';
        docSubtitle = 'OFFICIAL SETTLEMENT RECORD';
        break;
      case DocumentType.taxInvoice:
        docTitle = 'TAX INVOICE';
        docSubtitle = 'TRA E-FISCAL TAX INVOICE';
        break;
    }

    return pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        // Company Brand & Logo Monogram Header
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.center,
          children: [
            pw.Container(
              width: 44,
              height: 44,
              decoration: pw.BoxDecoration(
                color: color,
                borderRadius: pw.BorderRadius.circular(6),
              ),
              alignment: pw.Alignment.center,
              child: pw.Text(
                'MQ',
                style: pw.TextStyle(
                  color: PdfColors.white,
                  fontSize: 18,
                  fontWeight: pw.FontWeight.bold,
                  letterSpacing: 1.5,
                ),
              ),
            ),
            pw.SizedBox(width: 10),
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  invoice.businessUnitName,
                  style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold, color: color),
                ),
                pw.SizedBox(height: 2),
                pw.Text('Magique Group Ltd', style: const pw.TextStyle(fontSize: 11, color: PdfColors.grey700)),
                pw.Text(docSubtitle, style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: PdfColors.grey600)),
              ],
            ),
          ],
        ),
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.end,
          children: [
            pw.Text(
              docTitle,
              style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold, color: color),
            ),
            pw.SizedBox(height: 3),
            pw.Text(invoice.invoiceNumber, style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)),
            pw.SizedBox(height: 2),
            pw.Text('Issue Date: ${invoice.issueDate.toString().split(' ')[0]}', style: const pw.TextStyle(fontSize: 9)),
            if (invoice.documentType == DocumentType.quotation)
              pw.Text(
                'Valid Until: ${invoice.validUntil != null ? invoice.validUntil!.toString().split(' ')[0] : invoice.issueDate.add(const Duration(days: 14)).toString().split(' ')[0]}',
                style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: color),
              )
            else if (invoice.documentType == DocumentType.deliveryNote)
              pw.Text('Gate Pass #: ${invoice.gatePassNumber ?? "GP-${invoice.invoiceNumber}"}', style: const pw.TextStyle(fontSize: 9))
            else
              pw.Text('Due Date: ${invoice.dueDate.toString().split(' ')[0]}', style: const pw.TextStyle(fontSize: 9)),
          ],
        ),
      ],
    );
  }

  static pw.Widget _buildDeliveryLineItems(Invoice invoice, PdfColor color) {
    return pw.TableHelper.fromTextArray(
      headers: ['#', 'Dispatched Item Description', 'Qty', 'Packaging / Case', 'Inspection Status'],
      data: List.generate(invoice.items.length, (i) {
        final item = invoice.items[i];
        return [
          '${i + 1}',
          item.description,
          '${item.quantity}',
          'Flight Case / Packaged',
          'Operational & Verified',
        ];
      }),
      border: const pw.TableBorder(
        bottom: pw.BorderSide(color: PdfColors.grey300),
        horizontalInside: pw.BorderSide(color: PdfColors.grey300),
      ),
      headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: PdfColors.white, fontSize: 9),
      headerDecoration: pw.BoxDecoration(color: color),
      cellHeight: 26,
      cellStyle: const pw.TextStyle(fontSize: 8.5),
      cellAlignments: {
        0: pw.Alignment.center,
        1: pw.Alignment.centerLeft,
        2: pw.Alignment.center,
        3: pw.Alignment.centerLeft,
        4: pw.Alignment.center,
      },
    );
  }

  static pw.Widget _buildDeliveryLogisticsAndSignatures(Invoice invoice, PdfColor color) {
    final vehicle = invoice.vehicleReg ?? 'T 884 DZG';
    final driver = invoice.deliveredBy ?? 'Magique Logistics Team';

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        // Logistics Metadata strip
        pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: pw.BoxDecoration(
            color: PdfColors.grey100,
            borderRadius: pw.BorderRadius.circular(4),
            border: pw.Border.all(color: PdfColors.grey300),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text('DISPATCH VEHICLE: $vehicle', style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold)),
              pw.Text('DISPATCH LOGISTICS: $driver', style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold)),
              pw.Text('SECURITY GATE PASS: VERIFIED', style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold, color: color)),
            ],
          ),
        ),
        pw.SizedBox(height: 12),

        // Legal Handover Clause
        pw.Text(
          'EQUIPMENT RECEIPT INDEMNITY: The receiving party confirms that all assets and accessories listed above have been inspected, tested, and received complete in good working order. The client assumes operational custody and agrees to safe return according to hire contract terms.',
          style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey700),
        ),
        pw.SizedBox(height: 14),

        // Dual Signature Boxes
        pw.Row(
          children: [
            pw.Expanded(
              child: pw.Container(
                padding: const pw.EdgeInsets.all(10),
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(color: PdfColors.grey400),
                  borderRadius: pw.BorderRadius.circular(4),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text('DISPATCHED BY (MAGIQUE GROUP):', style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: color)),
                    pw.SizedBox(height: 24),
                    pw.Divider(thickness: 0.8, color: PdfColors.grey400),
                    pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                        pw.Text('Sign & Stamp', style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey600)),
                        pw.Text('Date: ${DateTime.now().toString().split(' ')[0]}', style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey600)),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            pw.SizedBox(width: 14),
            pw.Expanded(
              child: pw.Container(
                padding: const pw.EdgeInsets.all(10),
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(color: PdfColors.grey400),
                  borderRadius: pw.BorderRadius.circular(4),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text('RECEIVED IN GOOD ORDER (CLIENT SITE):', style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: color)),
                    pw.SizedBox(height: 24),
                    pw.Divider(thickness: 0.8, color: PdfColors.grey400),
                    pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                        pw.Text('Client Name & Signature', style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey600)),
                        pw.Text('Phone / ID: _____________', style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey600)),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  static pw.Widget _buildQuotationAcceptanceBlock(Invoice invoice, PdfColor color) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        color: PdfColors.grey50,
        borderRadius: pw.BorderRadius.circular(4),
        border: pw.Border.all(color: PdfColors.grey300),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Expanded(
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text('PROPOSAL ACCEPTANCE TERMS:', style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold, color: color)),
                pw.SizedBox(height: 2),
                pw.Text('To accept this quote, please sign below or return signed PO to lock dates & asset reservation.', style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey700)),
              ],
            ),
          ),
          pw.SizedBox(width: 14),
          pw.Container(
            width: 160,
            padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: PdfColors.grey400),
              borderRadius: pw.BorderRadius.circular(4),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text('Authorized Signature & Date:', style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey600)),
                pw.SizedBox(height: 16),
                pw.Divider(thickness: 0.7, color: PdfColors.grey300),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildBankingAndQrBlock(Invoice invoice, PdfColor color, {BusinessUnit? businessUnit}) {
    final tin = (businessUnit?.tinNumber != null && businessUnit!.tinNumber!.trim().isNotEmpty)
        ? businessUnit.tinNumber!.trim()
        : '145-882-901';
    final vrn = (businessUnit?.vrnNumber != null && businessUnit!.vrnNumber!.trim().isNotEmpty)
        ? businessUnit.vrnNumber!.trim()
        : '40-228193-X';
    final qrBarcode = pw.Barcode.qrCode(errorCorrectLevel: pw.BarcodeQRCorrectionLevel.medium);
    final qrPayload = 'TRA-EFD|INV:${invoice.invoiceNumber}|BU:${invoice.businessUnitName}|AMT:${invoice.grandTotal}|TIN:$tin|VRN:$vrn';

    return pw.Container(
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        color: PdfColors.grey50,
        borderRadius: pw.BorderRadius.circular(6),
        border: pw.Border.all(color: PdfColors.grey300),
      ),
      child: pw.Row(
        children: [
          pw.Expanded(
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text('OFFICIAL BANK DISBURSEMENT & DIGITAL PAYMENT:', style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold, color: color)),
                pw.SizedBox(height: 4),
                pw.Row(
                  children: [
                    pw.Text('Bank: ', style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold)),
                    pw.Text('CRDB Bank Plc (Oysterbay Corporate Branch)', style: const pw.TextStyle(fontSize: 8)),
                  ],
                ),
                pw.Row(
                  children: [
                    pw.Text('Account Name: ', style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold)),
                    pw.Text('Magique Group Limited', style: const pw.TextStyle(fontSize: 8)),
                  ],
                ),
                pw.Row(
                  children: [
                    pw.Text('Account No: ', style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold)),
                    pw.Text('0150244982100', style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: color)),
                    pw.SizedBox(width: 10),
                    pw.Text('SWIFT: ', style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold)),
                    pw.Text('CORUTZTZ', style: const pw.TextStyle(fontSize: 8)),
                  ],
                ),
                pw.SizedBox(height: 2),
                pw.Row(
                  children: [
                    pw.Text('Lipa Namba (M-Pesa / Tigo Pesa): ', style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold)),
                    pw.Text('5549210 (Magique Group)', style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: PdfColors.green800)),
                  ],
                ),
              ],
            ),
          ),
          pw.SizedBox(width: 10),
          pw.Column(
            children: [
              pw.BarcodeWidget(
                barcode: qrBarcode,
                data: qrPayload,
                width: 48,
                height: 48,
                drawText: false,
              ),
              pw.SizedBox(height: 2),
              pw.Text('TRA E-Fiscal Verify', style: const pw.TextStyle(fontSize: 6, color: PdfColors.grey600)),
            ],
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildAddresses(Invoice invoice, {BusinessUnit? businessUnit}) {
    final fromLocation = (businessUnit?.officeLocation != null && businessUnit!.officeLocation.trim().isNotEmpty)
        ? '${businessUnit.officeLocation.trim()}, Dar es Salaam'
        : 'Mikocheni Industrial Area, Dar es Salaam';
    final fromTin = (businessUnit?.tinNumber != null && businessUnit!.tinNumber!.trim().isNotEmpty)
        ? businessUnit.tinNumber!.trim()
        : '145-882-901';
    final fromVrn = (businessUnit?.vrnNumber != null && businessUnit!.vrnNumber!.trim().isNotEmpty)
        ? businessUnit.vrnNumber!.trim()
        : '40-228193-X';

    return pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Expanded(
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text('FROM', style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: PdfColors.grey600)),
              pw.SizedBox(height: 4),
              pw.Text(invoice.businessUnitName, style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
              pw.Text(fromLocation),
              pw.Text('TIN: $fromTin | VRN: $fromVrn'),
            ],
          ),
        ),
        pw.Expanded(
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text('BILL TO', style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: PdfColors.grey600)),
              pw.SizedBox(height: 4),
              pw.Text(invoice.clientDisplayName, style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
              if (invoice.clientPoNumber != null && invoice.clientPoNumber!.isNotEmpty)
                pw.Text('PO Number: ${invoice.clientPoNumber}', style: pw.TextStyle(color: PdfColors.grey700, fontWeight: pw.FontWeight.bold)),
              if (invoice.registeredClient != null) ...[
                pw.Text(invoice.registeredClient!.billingAddress),
                if (invoice.registeredClient!.tinNumber != null) pw.Text('TIN: ${invoice.registeredClient!.tinNumber}'),
                if (invoice.registeredClient!.vrnNumber != null) pw.Text('VRN: ${invoice.registeredClient!.vrnNumber}'),
              ] else if (invoice.walkInClientAddress != null) ...[
                pw.Text(invoice.walkInClientAddress!),
                if (invoice.walkInClientTin != null) pw.Text('TIN: ${invoice.walkInClientTin}'),
              ],
            ],
          ),
        ),
      ],
    );
  }

  static pw.Widget _buildLineItems(Invoice invoice, PdfColor color) {
    final hasDiscounts = invoice.totalDiscount > 0;
    final headers = hasDiscounts
        ? ['Description', 'Qty', 'Unit Price (${invoice.currencyCode})', 'Disc', 'VAT', 'Total (${invoice.currencyCode})']
        : ['Description', 'Qty', 'Unit Price (${invoice.currencyCode})', 'VAT', 'Total (${invoice.currencyCode})'];

    return pw.TableHelper.fromTextArray(
      headers: headers,
      data: invoice.items.map((item) {
        final priceStr = invoice.formatAmount(item.unitPrice);
        final discStr = item.effectiveDiscount > 0 ? invoice.formatAmount(item.effectiveDiscount) : '-';
        final totalStr = invoice.formatAmount(item.total);

        return hasDiscounts
            ? [
                item.description,
                item.quantity.toString(),
                priceStr,
                discStr,
                item.applyVat ? '18%' : '0%',
                totalStr,
              ]
            : [
                item.description,
                item.quantity.toString(),
                priceStr,
                item.applyVat ? '18%' : '0%',
                totalStr,
              ];
      }).toList(),
      border: const pw.TableBorder(
        bottom: pw.BorderSide(color: PdfColors.grey300),
        horizontalInside: pw.BorderSide(color: PdfColors.grey300),
      ),
      headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: PdfColors.white),
      headerDecoration: pw.BoxDecoration(color: color),
      cellHeight: 30,
      cellAlignments: hasDiscounts
          ? {
              0: pw.Alignment.centerLeft,
              1: pw.Alignment.centerRight,
              2: pw.Alignment.centerRight,
              3: pw.Alignment.centerRight,
              4: pw.Alignment.centerRight,
              5: pw.Alignment.centerRight,
            }
          : {
              0: pw.Alignment.centerLeft,
              1: pw.Alignment.centerRight,
              2: pw.Alignment.centerRight,
              3: pw.Alignment.centerRight,
              4: pw.Alignment.centerRight,
            },
    );
  }

  static pw.Widget _buildTotals(Invoice invoice, PdfColor color) {
    return pw.Container(
      alignment: pw.Alignment.centerRight,
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.end,
        children: [
          pw.Spacer(flex: 6),
          pw.Expanded(
            flex: 4,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                if (invoice.totalDiscount > 0) ...[
                  _buildTotalRow('Discounts:', '-${invoice.formatAmount(invoice.totalDiscount)}'),
                  pw.SizedBox(height: 4),
                ],
                _buildTotalRow('Subtotal:', invoice.formatAmount(invoice.subtotal)),
                pw.SizedBox(height: 4),
                _buildTotalRow('VAT (18%):', invoice.formatAmount(invoice.totalVat)),
                pw.Divider(color: PdfColors.grey400),
                _buildTotalRow(
                  'Grand Total:',
                  invoice.formatAmount(invoice.grandTotal),
                  isBold: true,
                  color: color,
                ),
                if (invoice.amountPaid > 0) ...[
                  pw.SizedBox(height: 4),
                  _buildTotalRow('Amount Paid:', invoice.formatAmount(invoice.amountPaid)),
                  pw.Divider(color: PdfColors.grey400),
                  _buildTotalRow(
                    'Balance Due:',
                    invoice.formatAmount(invoice.balanceDue),
                    isBold: true,
                  ),
                ]
              ],
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildPaymentHistoryTable(Invoice invoice, PdfColor color) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          'Payment & Installment History',
          style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: color),
        ),
        pw.SizedBox(height: 6),
        pw.TableHelper.fromTextArray(
          headers: ['Date', 'Method', 'Reference / Swift', 'Amount Paid (${invoice.currencyCode})'],
          data: invoice.payments.map((p) {
            final amtStr = invoice.currencyCode == 'TZS'
                ? formatTzs(p.amount)
                : '${invoice.currencyCode} ${p.amount.toStringAsFixed(2)}';
            return [
              p.date.toString().split(' ')[0],
              p.paymentMethod,
              p.referenceNote ?? 'N/A',
              amtStr,
            ];
          }).toList(),
          border: const pw.TableBorder(
            bottom: pw.BorderSide(color: PdfColors.grey300),
            horizontalInside: pw.BorderSide(color: PdfColors.grey200),
          ),
          headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9, color: PdfColors.white),
          headerDecoration: pw.BoxDecoration(color: PdfColors.grey700),
          cellHeight: 22,
          cellStyle: const pw.TextStyle(fontSize: 9),
          cellAlignments: {
            0: pw.Alignment.centerLeft,
            1: pw.Alignment.centerLeft,
            2: pw.Alignment.centerLeft,
            3: pw.Alignment.centerRight,
          },
        ),
      ],
    );
  }

  static pw.Widget _buildTotalRow(String label, String value, {bool isBold = false, PdfColor? color}) {
    return pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Text(label, style: pw.TextStyle(fontWeight: isBold ? pw.FontWeight.bold : null, color: color)),
        pw.Text(value, style: pw.TextStyle(fontWeight: isBold ? pw.FontWeight.bold : null, color: color)),
      ],
    );
  }

  static pw.Widget _buildNotes(String notes) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text('Terms & Notes', style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 4),
        pw.Text(notes, style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700)),
      ],
    );
  }

  static pw.Widget _buildFooter(Invoice invoice) {
    return pw.Column(
      mainAxisSize: pw.MainAxisSize.min,
      crossAxisAlignment: pw.CrossAxisAlignment.center,
      children: [
        pw.Divider(color: PdfColors.grey300),
        pw.SizedBox(height: 4),
        pw.Text(
          'Thank you for your business!',
          style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey600),
        ),
        pw.Text(
          'Generated securely by Magique Business OS',
          style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey500),
        ),
      ],
    );
  }
}

class _StatementEntry {
  final DateTime date;
  final String type;
  final String docNum;
  final String description;
  final double debit;
  final double credit;

  _StatementEntry({
    required this.date,
    required this.type,
    required this.docNum,
    required this.description,
    required this.debit,
    required this.credit,
  });
}
