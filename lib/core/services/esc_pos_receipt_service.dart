import 'dart:convert';
import '../models/app_models.dart' hide InvoiceLineItem;
import '../models/invoice_models.dart';
import '../state/app_state.dart';

enum ReceiptPaperWidth {
  width80mm(48),
  width58mm(32);

  final int columns;
  const ReceiptPaperWidth(this.columns);
}

/// Industrial ESC/POS thermal receipt formatting engine.
/// Compatible with all ESC/POS standard hardware: Epson, Rongta, Xprinter, Citizen, Star, Bixolon.
/// Includes support for paper cutting, multi-column tabulation, and cash drawer kick pulse.
class EscPosReceiptService {
  // ESC/POS Command Constants
  static const List<int> cmdInit = [0x1B, 0x40];
  static const List<int> cmdAlignLeft = [0x1B, 0x61, 0x00];
  static const List<int> cmdAlignCenter = [0x1B, 0x61, 0x01];
  static const List<int> cmdAlignRight = [0x1B, 0x61, 0x02];

  static const List<int> cmdBoldOn = [0x1B, 0x45, 0x01];
  static const List<int> cmdBoldOff = [0x1B, 0x45, 0x00];

  static const List<int> cmdTextNormal = [0x1D, 0x21, 0x00];
  static const List<int> cmdTextDoubleHeight = [0x1D, 0x21, 0x01];
  static const List<int> cmdTextDoubleWidth = [0x1D, 0x21, 0x10];
  static const List<int> cmdTextDoubleSize = [0x1D, 0x21, 0x11];

  static const List<int> cmdFeedAndCut = [0x1D, 0x56, 0x42, 0x00];
  static const List<int> cmdFeed3Lines = [0x1B, 0x64, 0x03];

  /// Cash Drawer Kick Pulse (Pin 2 and Pin 5)
  static const List<int> cmdKickDrawerPin2 = [0x1B, 0x70, 0x00, 0x19, 0xFA];
  static const List<int> cmdKickDrawerPin5 = [0x1B, 0x70, 0x01, 0x19, 0xFA];

  /// Returns bytes to open a standard cash drawer connected to the thermal printer RJ11/RJ12 port.
  static List<int> buildCashDrawerKickBytes({bool pin5 = false}) {
    return [
      ...cmdInit,
      if (pin5) ...cmdKickDrawerPin5 else ...cmdKickDrawerPin2,
    ];
  }

  /// Builds a complete ESC/POS thermal receipt for an Invoice.
  static List<int> buildInvoiceReceiptBytes(
    Invoice invoice, {
    ReceiptPaperWidth width = ReceiptPaperWidth.width80mm,
    bool kickCashDrawer = false,
    AppLanguage language = AppLanguage.english,
  }) {
    final bytes = <int>[];
    final cols = width.columns;
    final isSwahili = language == AppLanguage.swahili;

    void addText(String text, {List<int>? align, bool bold = false, List<int>? size}) {
      if (align != null) bytes.addAll(align);
      if (bold) bytes.addAll(cmdBoldOn);
      if (size != null) bytes.addAll(size);
      bytes.addAll(utf8.encode(text));
      if (size != null) bytes.addAll(cmdTextNormal);
      if (bold) bytes.addAll(cmdBoldOff);
    }

    void addLine(String text, {List<int>? align, bool bold = false, List<int>? size}) {
      addText(text, align: align, bold: bold, size: size);
      bytes.add(0x0A);
    }

    void addDivider({String char = '-'}) {
      bytes.addAll(cmdAlignLeft);
      bytes.addAll(utf8.encode(char * cols));
      bytes.add(0x0A);
    }

    void addRow(String left, String right, {bool bold = false}) {
      bytes.addAll(cmdAlignLeft);
      if (bold) bytes.addAll(cmdBoldOn);
      final spaceCount = cols - left.length - right.length;
      if (spaceCount > 0) {
        bytes.addAll(utf8.encode(left + (' ' * spaceCount) + right));
      } else {
        bytes.addAll(utf8.encode('$left $right'));
      }
      bytes.add(0x0A);
      if (bold) bytes.addAll(cmdBoldOff);
    }

    // 1. Initialize
    bytes.addAll(cmdInit);

    // 2. Header
    addLine('MAGIQUE GROUP', align: cmdAlignCenter, bold: true, size: cmdTextDoubleSize);
    addLine('PREMIUM EVENT PRODUCTION & ASSET MANAGEMENT', align: cmdAlignCenter, bold: true);
    addLine('Dar es Salaam, Tanzania', align: cmdAlignCenter);
    addLine('Tel: +255 700 000 000 | info@magique.co.tz', align: cmdAlignCenter);
    addLine('TIN: 100-200-300 | VRN: 40012345', align: cmdAlignCenter);
    addDivider(char: '=');

    // 3. Receipt / Document Title
    final docTitle = invoice.documentType == DocumentType.taxInvoice
        ? (isSwahili ? 'RISITI YA KODI (TAX INVOICE)' : 'TAX INVOICE')
        : (invoice.documentType == DocumentType.proForma
            ? (isSwahili ? 'INVOISI YA MAKADIRIO (PROFORMA)' : 'PROFORMA INVOICE')
            : (isSwahili ? 'RISITI YA MALIPO' : 'PAYMENT RECEIPT'));

    addLine(docTitle, align: cmdAlignCenter, bold: true, size: cmdTextDoubleHeight);
    addDivider();

    // 4. Meta Details
    addRow(isSwahili ? 'Nambari:' : 'Inv No:', invoice.invoiceNumber, bold: true);
    final dateStr = invoice.issueDate.toString().split('.')[0];
    addRow(isSwahili ? 'Tarehe:' : 'Date:', dateStr);
    addRow(isSwahili ? 'Mteja:' : 'Client:', invoice.clientDisplayName);
    final clientTin = invoice.registeredClient?.tinNumber ?? invoice.walkInClientTin;
    if (clientTin != null && clientTin.isNotEmpty) {
      addRow('Client TIN:', clientTin);
    }
    addRow(isSwahili ? 'Hali:' : 'Status:', invoice.formattedStatus);
    addDivider();

    // 5. Line Items Header
    if (width == ReceiptPaperWidth.width80mm) {
      addRow('ITEM / DESCRIPTION', 'QTY x PRICE       TOTAL', bold: true);
    } else {
      addRow('ITEM', 'QTY / TOTAL', bold: true);
    }
    addDivider(char: '-');

    // 6. Line Items
    for (final item in invoice.items) {
      addLine(item.description, align: cmdAlignLeft, bold: true);
      final qtyPrice = '${item.quantity} x ${item.unitPrice.toStringAsFixed(0)}';
      final total = item.total.toStringAsFixed(0);
      addRow('  $qtyPrice', '${invoice.currencyCode} $total');
    }
    addDivider();

    // 7. Totals
    addRow(
      isSwahili ? 'Jumla Ndogo (Subtotal):' : 'Subtotal:',
      '${invoice.currencyCode} ${invoice.subtotal.toStringAsFixed(0)}',
    );
    addRow(
      'VAT (18%):',
      '${invoice.currencyCode} ${invoice.totalVat.toStringAsFixed(0)}',
    );
    addDivider(char: '=');
    addRow(
      isSwahili ? 'JUMLA KUU (TOTAL):' : 'GRAND TOTAL:',
      '${invoice.currencyCode} ${invoice.grandTotal.toStringAsFixed(0)}',
      bold: true,
    );
    addRow(
      isSwahili ? 'Kiasi Kilicholipwa:' : 'Amount Paid:',
      '${invoice.currencyCode} ${invoice.amountPaid.toStringAsFixed(0)}',
    );
    addRow(
      isSwahili ? 'Baki (Balance Due):' : 'Balance Due:',
      '${invoice.currencyCode} ${invoice.balanceDue.toStringAsFixed(0)}',
      bold: true,
    );
    addDivider();

    // 8. Footer Notice
    addLine(isSwahili ? 'Asante kwa kuchagua Magique Group!' : 'Thank you for choosing Magique Group!', align: cmdAlignCenter, bold: true);
    addLine(isSwahili ? 'Bidhaa zikipokelewa hazirudishwi.' : 'Goods received in good order are non-refundable.', align: cmdAlignCenter);
    addLine('Powered by Magique Business OS', align: cmdAlignCenter);

    // 9. Extra feeds
    bytes.addAll(cmdFeed3Lines);

    // 10. Cash Drawer Kick Pulse (if enabled)
    if (kickCashDrawer) {
      bytes.addAll(cmdKickDrawerPin2);
    }

    // 11. Partial Paper Cut
    bytes.addAll(cmdFeedAndCut);

    return bytes;
  }

  /// Builds a warehouse item dispatch / return slip for equipment hand-over.
  static List<int> buildAssetVoucherBytes({
    required AssetItem asset,
    required String custodian,
    required String eventOrProject,
    required String actionType, // 'DISPATCH' or 'RETURN'
    ReceiptPaperWidth width = ReceiptPaperWidth.width80mm,
    AppLanguage language = AppLanguage.english,
  }) {
    final bytes = <int>[];
    final cols = width.columns;
    final isSwahili = language == AppLanguage.swahili;

    void addLine(String text, {List<int>? align, bool bold = false, List<int>? size}) {
      if (align != null) bytes.addAll(align);
      if (bold) bytes.addAll(cmdBoldOn);
      if (size != null) bytes.addAll(size);
      bytes.addAll(utf8.encode(text));
      if (size != null) bytes.addAll(cmdTextNormal);
      if (bold) bytes.addAll(cmdBoldOff);
      bytes.add(0x0A);
    }

    void addDivider({String char = '-'}) {
      bytes.addAll(cmdAlignLeft);
      bytes.addAll(utf8.encode(char * cols));
      bytes.add(0x0A);
    }

    void addRow(String left, String right, {bool bold = false}) {
      bytes.addAll(cmdAlignLeft);
      if (bold) bytes.addAll(cmdBoldOn);
      final spaceCount = cols - left.length - right.length;
      if (spaceCount > 0) {
        bytes.addAll(utf8.encode(left + (' ' * spaceCount) + right));
      } else {
        bytes.addAll(utf8.encode('$left $right'));
      }
      bytes.add(0x0A);
      if (bold) bytes.addAll(cmdBoldOff);
    }

    bytes.addAll(cmdInit);

    // Header
    addLine('MAGIQUE ASSET LOGISTICS', align: cmdAlignCenter, bold: true, size: cmdTextDoubleSize);
    addLine('EQUIPMENT DISPATCH & RETURN VOUCHER', align: cmdAlignCenter, bold: true);
    addDivider(char: '=');

    final title = actionType.toUpperCase() == 'DISPATCH'
        ? (isSwahili ? 'HATI YA KUTOA KIFAA (OUTBOUND)' : 'OUTBOUND GATE PASS')
        : (isSwahili ? 'HATI YA KURUDISHA KIFAA (INBOUND)' : 'INBOUND RETURN SLIP');

    addLine(title, align: cmdAlignCenter, bold: true, size: cmdTextDoubleHeight);
    addDivider();

    final now = DateTime.now().toString().split('.')[0];
    addRow(isSwahili ? 'Muda:' : 'Timestamp:', now);
    addRow(isSwahili ? 'Tukio/Mradi:' : 'Event/Project:', eventOrProject, bold: true);
    addRow(isSwahili ? 'Mhusika:' : 'Custodian:', custodian, bold: true);
    addDivider();

    // Equipment Details
    addLine(isSwahili ? 'MAELEZO YA KIFAA:' : 'EQUIPMENT DETAILS:', bold: true);
    addRow(isSwahili ? 'Kitambulisho (Tag):' : 'Asset Tag:', asset.displayTag, bold: true);
    addRow(isSwahili ? 'Jina:' : 'Name:', asset.name);
    addRow(isSwahili ? 'Aina (Category):' : 'Category:', asset.category);
    if (asset.serialNumber.isNotEmpty) {
      addRow(isSwahili ? 'Serial No:' : 'Serial No:', asset.serialNumber);
    }
    addRow(isSwahili ? 'Hali:' : 'Status:', asset.status);
    addDivider(char: '=');

    // Signatures
    bytes.addAll(cmdFeed3Lines);
    if (width == ReceiptPaperWidth.width80mm) {
      addRow('DISPATCHED BY: ____________', 'RECEIVED BY: ____________', bold: true);
    } else {
      addLine('DISPATCHED BY: ___________________', bold: true);
      bytes.add(0x0A);
      addLine('RECEIVED BY:   ___________________', bold: true);
    }

    bytes.addAll(cmdFeed3Lines);
    addLine(isSwahili ? 'Hakiki vifaa vyote kabla ya kuondoka eneo la stoo.' : 'Verify all items before leaving the warehouse dock.', align: cmdAlignCenter);
    bytes.addAll(cmdFeed3Lines);
    bytes.addAll(cmdFeedAndCut);

    return bytes;
  }

  /// Self-test pattern for thermal printers and cash drawer triggers.
  static List<int> buildSelfTestBytes({bool is80mm = true, bool kickDrawer = true}) {
    final bytes = <int>[];
    bytes.addAll(cmdInit);
    bytes.addAll(cmdAlignCenter);
    bytes.addAll(cmdBoldOn);
    bytes.addAll(cmdTextDoubleSize);
    bytes.addAll(utf8.encode('MAGIQUE THERMAL TEST\n'));
    bytes.addAll(cmdTextNormal);
    bytes.addAll(cmdBoldOff);
    bytes.addAll(utf8.encode('Thermal Printer: OK (Port 9100)\n'));
    bytes.addAll(utf8.encode('Paper Width: ${is80mm ? "80mm (48 col)" : "58mm (32 col)"}\n'));
    bytes.addAll(utf8.encode('Date: ${DateTime.now().toString().split(".")[0]}\n'));
    bytes.addAll(utf8.encode('--------------------------------\n'));
    bytes.addAll(cmdAlignCenter);
    bytes.addAll(utf8.encode('Hardware Link Tested Successfully!\n'));
    bytes.addAll(cmdFeed3Lines);
    if (kickDrawer) {
      bytes.addAll(cmdKickDrawerPin2);
    }
    bytes.addAll(cmdFeedAndCut);
    return bytes;
  }
}
