import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:magique_core/core/models/bar_models.dart';
import 'package:magique_hardware/services/bar_bill.dart';
import 'package:magique_hardware/services/esc_pos_receipt_service.dart';
import 'package:magique_hardware/services/store_documents_pdf.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final outDir = Directory('../../artifacts/receipt-previews');

  setUpAll(() {
    if (!outDir.existsSync()) outDir.createSync(recursive: true);
  });

  Map<String, dynamic> sampleBill({
    required bool receipt,
    bool isReprint = false,
  }) =>
      {
        'venue': 'MAGIQUE LOUNGE',
        'magical': false,
        'number': 'MG-211226-042',
        'table': 'Table 12 / VIP',
        'waiter': 'Attendant A',
        'time': '2026-12-21T18:30:00Z',
        'receipt': receipt,
        'paid': receipt,
        'isReprint': isReprint,
        'total': 1216500,
        'discount': 45000,
        'paidAmount': receipt ? 1171500 : 0,
        'balance': receipt ? 0 : 1171500,
        'items': [
          {'qty': 2, 'name': 'Hennessy VSOP Cognac 700ml Premium Reserve Gift Box Edition', 'price': 280000, 'discount': 20000, 'amount': 540000},
          {'qty': 12, 'name': 'Safari Lager 500ml Cold Bottle', 'price': 3500, 'discount': 0, 'amount': 42000},
          {'qty': 6, 'name': 'Castle Lite 350ml', 'price': 3000, 'discount': 0, 'amount': 18000},
          {'qty': 4, 'name': '7UP Citrus 350ml', 'price': 1500, 'discount': 0, 'amount': 6000},
          {'qty': 3, 'name': 'Mbuzi Makange Special Platter with Chips', 'price': 25000, 'discount': 0, 'amount': 75000},
          {'qty': 2, 'name': 'Grilled Nile Perch Fillet & Ugali', 'price': 18000, 'discount': 0, 'amount': 36000},
          {'qty': 5, 'name': 'Kilimanjaro Water 500ml', 'price': 1500, 'discount': 0, 'amount': 7500},
          {'qty': 2, 'name': 'Red Bull Energy Drink 250ml', 'price': 5000, 'discount': 0, 'amount': 10000},
          {'qty': 1, 'name': 'Johnnie Walker Gold Label 750ml', 'price': 220000, 'discount': 25000, 'amount': 195000},
          {'qty': 4, 'name': 'Savanna Dry Cider 330ml', 'price': 5000, 'discount': 0, 'amount': 20000},
          {'qty': 4, 'name': 'Heineken Lager 330ml', 'price': 4500, 'discount': 0, 'amount': 18000},
          {'qty': 2, 'name': 'Tropical Fresh Fruit Juice Pitcher', 'price': 12000, 'discount': 0, 'amount': 24000},
          {'qty': 10, 'name': 'Chicken Mishkaki Skewers', 'price': 2500, 'discount': 0, 'amount': 25000},
          {'qty': 3, 'name': 'Chips Mayai Special', 'price': 5000, 'discount': 0, 'amount': 15000},
          {'qty': 1, 'name': 'Jameson Irish Whiskey 1 Litre', 'price': 140000, 'discount': 0, 'amount': 140000},
        ],
        'payments': receipt
            ? [
                {'paymentMethod': 'Cash', 'amountTzs': 800000, 'referenceCode': ''},
                {'paymentMethod': 'M-Pesa', 'amountTzs': 300000, 'referenceCode': 'MPX99201'},
                {'paymentMethod': 'Prepaid', 'amountTzs': 71500, 'referenceCode': 'ADV-019'},
              ]
            : [],
      };

  test('generates compact 58mm, 80mm, ticket, handover, closeout and A4 previews', () async {
    final bill58 = await BarBill.pdf(sampleBill(receipt: false), 0, paperWidth: 58);
    final bill80 = await BarBill.pdf(sampleBill(receipt: false), 0, paperWidth: 80);
    final rec58 = await BarBill.pdf(sampleBill(receipt: true), 0, paperWidth: 58);
    final rec80 = await BarBill.pdf(sampleBill(receipt: true), 0, paperWidth: 80);
    final rep80 = await BarBill.pdf(sampleBill(receipt: false, isReprint: true), 2, paperWidth: 80);

    final ticket = BarStationTicketModel(
      id: 'tkt-1',
      ticketNumber: 'TKT-BAR-001',
      orderId: 'ord-1',
      orderNumber: 'MG-211226-042',
      tableOrTabLabel: 'Table 12 / VIP',
      waiterName: 'Attendant A',
      paymentMode: 'OpenTab',
      paymentStatus: 'Unpaid',
      stationId: 'stn-1',
      stationName: 'POS - BAR 1',
      status: 'Issued',
      createdAt: DateTime.utc(2026, 12, 21, 18, 30),
      items: const [
        BarOrderLineModel(id: '1', stationName: 'POS - BAR 1', saleMode: 'WholeUnit', itemName: 'Safari Lager 500ml Cold Bottle', quantity: 6, unitPriceTzs: 3500, lineTotalTzs: 21000, isVoided: false),
        BarOrderLineModel(id: '2', stationName: 'POS - BAR 1', saleMode: 'WholeUnit', itemName: '7UP Citrus 350ml', quantity: 2, unitPriceTzs: 1500, lineTotalTzs: 3000, isVoided: false),
        BarOrderLineModel(id: '3', stationName: 'POS - BAR 1', saleMode: 'WholeUnit', itemName: 'Hennessy VSOP Cognac 700ml Premium Reserve Gift Box Edition', quantity: 1, unitPriceTzs: 280000, lineTotalTzs: 280000, isVoided: false),
      ],
    );

    final tkt58 = await BarBill.buildStationTicketPdf(ticket, paperWidthMm: 58);
    final tkt80 = await BarBill.buildStationTicketPdf(ticket, paperWidthMm: 80, isReprint: true, copyNumber: 2);

    final handover = await BarBill.buildHandoverSlipPdf({
      'referenceNumber': 'HOV-20261221-001',
      'staffName': 'Attendant A',
      'cashierName': 'Cashier B',
      'handoverType': 'Threshold',
      'expectedCashTzs': 200000,
      'actualReceivedTzs': 200000,
      'differenceTzs': 0,
    });

    final closeout = await BarBill.buildShiftCloseoutSlipPdf({
      'closeoutNumber': 'CLS-20261221-001',
      'businessDate': '2026-12-21',
      'cashierName': 'Cashier B',
      'reportingShiftName': 'Shift 2',
      'salesTotalTzs': 1171500,
      'cashPaymentsTzs': 800000,
      'mobilePaymentsTzs': 700000,
      'cardPaymentsTzs': 0,
      'prepaidAppliedTzs': 300000,
      'discountsTotalTzs': 45000,
      'cancellationsTotalTzs': 12000,
      'prepaidDepositsTzs': 150000,
      'prepaidRefundsTzs': 20000,
      'expensesTotalTzs': 35000,
      'expectedCashInDrawerTzs': 895000,
      'countedCashTzs': 895000,
      'cashVarianceTzs': 0,
      'outstandingPendingBillsCount': 4,
      'outstandingPendingBillsTotalTzs': 128000,
      'pendingBillsDisposition': 'CarryForward',
    });

    final grnA4 = await StoreDocumentsPdf.buildGrnA4Pdf(
      venueName: 'MAGIQUE LOUNGE',
      grnNumber: 'GRN-20261221-001',
      locationName: 'MAIN STORE',
      vendorName: 'Sample Beverage Supplier',
      dateStr: '21-Dec-2026',
      invoiceNo: 'INV-9001',
      lines: [
        {'product': 'Savanna Dry 330ml', 'unit': 'Bottle', 'qty': 24, 'pack': 1, 'pieces': 24, 'rate': 3667, 'amount': 88008},
        {'product': 'Heineken 330ml', 'unit': 'Bottle', 'qty': 48, 'pack': 1, 'pieces': 48, 'rate': 3500, 'amount': 168000},
      ],
      preparedBy: 'Storekeeper',
      checkedBy: 'Manager',
    );

    final trfA4 = await StoreDocumentsPdf.buildTransferNoteA4Pdf(
      venueName: 'MAGIQUE LOUNGE',
      refNumber: 'TRF-20261221-001',
      fromLocation: 'MAIN STORE',
      toLocation: 'POS - BAR 1',
      dateStr: '21-Dec-2026 20:45',
      reportBy: 'Storekeeper',
      lines: [
        {'product': 'Savanna Dry 330ml', 'unit': 'Bottle', 'ordered': 24, 'issued': 24, 'reqValue': 88008, 'issuedValue': 88008},
        {'product': 'Heineken 330ml', 'unit': 'Bottle', 'ordered': 48, 'issued': 48, 'reqValue': 168000, 'issuedValue': 168000},
      ],
    );

    File('${outDir.path}/customer-bill-58mm.pdf').writeAsBytesSync(bill58);
    File('${outDir.path}/customer-bill-80mm.pdf').writeAsBytesSync(bill80);
    File('${outDir.path}/payment-receipt-58mm.pdf').writeAsBytesSync(rec58);
    File('${outDir.path}/payment-receipt-80mm.pdf').writeAsBytesSync(rec80);
    File('${outDir.path}/reprint-bill-80mm.pdf').writeAsBytesSync(rep80);
    File('${outDir.path}/order-ticket-58mm.pdf').writeAsBytesSync(tkt58);
    File('${outDir.path}/order-ticket-80mm.pdf').writeAsBytesSync(tkt80);
    File('${outDir.path}/handover-slip-80mm.pdf').writeAsBytesSync(handover);
    File('${outDir.path}/shift-closeout-80mm.pdf').writeAsBytesSync(closeout);
    File('${outDir.path}/grn-a4.pdf').writeAsBytesSync(grnA4);
    File('${outDir.path}/transfer-note-a4.pdf').writeAsBytesSync(trfA4);

    for (final f in [bill58, bill80, rec58, rec80, rep80, tkt58, tkt80, handover, closeout, grnA4, trfA4]) {
      expect(f.length, greaterThan(500));
    }
  });

  test('ESC/POS compact receipts contain NO double-height or double-size commands', () {
    final posBytes = EscPosReceiptService.buildPosReceiptBytes(
      sampleBill(receipt: true, isReprint: true),
      width: ReceiptPaperWidth.width58mm,
      copyNumber: 2,
    );
    final testBytes = EscPosReceiptService.buildTestReceiptBytes(
      companyName: 'MAGIQUE',
      stationName: 'BAR 1',
      printerName: 'XPrinter 80mm',
    );
    for (final bytes in [posBytes, testBytes]) {
      for (var i = 0; i < bytes.length - 2; i++) {
        final isGsExcl = bytes[i] == 0x1D && bytes[i + 1] == 0x21;
        if (isGsExcl) {
          expect(bytes[i + 2], equals(0x00), reason: 'Expected normal 1x1 ESC/POS text mode only');
        }
      }
    }
  });
}
