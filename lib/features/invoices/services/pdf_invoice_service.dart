import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../../../core/models/invoice_models.dart';
import '../../../core/theme/app_theme.dart';

class PdfInvoiceService {
  static Future<Uint8List> generateInvoicePdf(Invoice invoice) async {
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
          return [
            _buildHeader(invoice, primaryColor),
            pw.SizedBox(height: 20),
            _buildAddresses(invoice),
            pw.SizedBox(height: 30),
            _buildLineItems(invoice, primaryColor),
            pw.SizedBox(height: 20),
            _buildTotals(invoice, primaryColor),
            if (invoice.payments.isNotEmpty) ...[
              pw.SizedBox(height: 24),
              _buildPaymentHistoryTable(invoice, primaryColor),
            ],
            if (invoice.notes != null && invoice.notes!.isNotEmpty) ...[
              pw.SizedBox(height: 30),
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

    // Chronologically sort transactions
    final entries = <_StatementEntry>[];
    for (final inv in invoices) {
      if (inv.registeredClient?.id == client.id || inv.clientDisplayName == client.name) {
        entries.add(_StatementEntry(
          date: inv.issueDate,
          type: 'INVOICE',
          docNum: inv.invoiceNumber,
          description: 'Tax Invoice ${inv.invoiceNumber}',
          debit: inv.grandTotal,
          credit: 0,
        ));
        for (final p in inv.payments) {
          entries.add(_StatementEntry(
            date: p.date,
            type: 'PAYMENT',
            docNum: inv.invoiceNumber,
            description: 'Payment (${p.paymentMethod})',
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
    return pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        // Company Name / Logo Placeholder
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              invoice.businessUnitName,
              style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold, color: color),
            ),
            pw.SizedBox(height: 4),
            pw.Text('Magique Group', style: const pw.TextStyle(fontSize: 12, color: PdfColors.grey700)),
          ],
        ),
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.end,
          children: [
            pw.Text(
              invoice.documentType == DocumentType.proForma ? 'PRO-FORMA INVOICE' : 'TAX INVOICE',
              style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold, color: color),
            ),
            pw.SizedBox(height: 4),
            pw.Text(invoice.invoiceNumber, style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
            pw.SizedBox(height: 4),
            pw.Text('Issue Date: ${invoice.issueDate.toString().split(' ')[0]}'),
            pw.Text('Due Date: ${invoice.dueDate.toString().split(' ')[0]}'),
          ],
        ),
      ],
    );
  }

  static pw.Widget _buildAddresses(Invoice invoice) {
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
              pw.Text('Mikocheni Industrial Area, Dar es Salaam'),
              pw.Text('TIN: 145-882-901 | VRN: 40-228193-X'), // In real app, pull from BU model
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
    return pw.TableHelper.fromTextArray(
      headers: ['Description', 'Qty', 'Unit Price (${invoice.currencyCode})', 'VAT', 'Total (${invoice.currencyCode})'],
      data: invoice.items.map((item) {
        final priceStr = invoice.currencyCode == 'TZS' ? formatTzs(item.unitPrice) : '${invoice.currencyCode} ${item.unitPrice.toStringAsFixed(2)}';
        final totalStr = invoice.currencyCode == 'TZS' ? formatTzs(item.total) : '${invoice.currencyCode} ${item.total.toStringAsFixed(2)}';
        
        return [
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
      cellAlignments: {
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
                _buildTotalRow('Subtotal:', invoice.currencyCode == 'TZS' ? formatTzs(invoice.subtotal) : '${invoice.currencyCode} ${invoice.subtotal.toStringAsFixed(2)}'),
                pw.SizedBox(height: 4),
                _buildTotalRow('VAT (18%):', invoice.currencyCode == 'TZS' ? formatTzs(invoice.totalVat) : '${invoice.currencyCode} ${invoice.totalVat.toStringAsFixed(2)}'),
                pw.Divider(color: PdfColors.grey400),
                _buildTotalRow(
                  'Grand Total:',
                  invoice.currencyCode == 'TZS' ? formatTzs(invoice.grandTotal) : '${invoice.currencyCode} ${invoice.grandTotal.toStringAsFixed(2)}',
                  isBold: true,
                  color: color,
                ),
                if (invoice.amountPaid > 0) ...[
                  pw.SizedBox(height: 4),
                  _buildTotalRow('Amount Paid:', invoice.currencyCode == 'TZS' ? formatTzs(invoice.amountPaid) : '${invoice.currencyCode} ${invoice.amountPaid.toStringAsFixed(2)}'),
                  pw.Divider(color: PdfColors.grey400),
                  _buildTotalRow(
                    'Balance Due:',
                    invoice.currencyCode == 'TZS' ? formatTzs(invoice.balanceDue) : '${invoice.currencyCode} ${invoice.balanceDue.toStringAsFixed(2)}',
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
