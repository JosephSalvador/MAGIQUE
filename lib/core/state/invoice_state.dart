import 'package:flutter/material.dart';
import '../models/app_models.dart' hide InvoiceLineItem;
import '../models/invoice_models.dart';
import 'app_state.dart';

class InvoiceState extends ChangeNotifier {
  final List<Invoice> _invoices = [];
  final List<ClientProfile> _clients = [];

  final AppState appState;

  InvoiceState(this.appState) {
    appState.addListener(_onAppStateChanged);
    _seedInitialData();
  }

  @override
  void dispose() {
    appState.removeListener(_onAppStateChanged);
    super.dispose();
  }

  void _onAppStateChanged() {
    notifyListeners();
  }

  // Active Business Unit for Invoice Module
  String get activeBusinessUnitId {
    if (appState.currentPersona.scope == UserScope.businessUnit) {
      return appState.currentPersona.businessUnitId ?? '11111111-1111-1111-1111-111111111111';
    }
    if (appState.selectedBusinessUnitId != null) {
      return appState.selectedBusinessUnitId!;
    }
    return appState.businessUnits.first.id;
  }

  String get activeBusinessUnitName {
    final id = activeBusinessUnitId;
    return appState.businessUnits.firstWhere(
      (b) => b.id == id,
      orElse: () => appState.businessUnits.first,
    ).name;
  }

  List<Invoice> get invoices => List.unmodifiable(_invoices);
  List<ClientProfile> get clients => List.unmodifiable(_clients);

  List<Invoice> get activeInvoices =>
      _invoices.where((i) => i.businessUnitId == activeBusinessUnitId).toList();

  double get totalOutstandingBalance =>
      activeInvoices.fold(0.0, (sum, i) => sum + i.balanceDue);

  double get totalRevenuePaid =>
      activeInvoices.fold(0.0, (sum, i) => sum + i.amountPaid);

  int get overdueInvoicesCount =>
      activeInvoices.where((i) => i.status == InvoiceStatus.overdue).length;

  int get proFormaCount =>
      activeInvoices.where((i) => i.status == InvoiceStatus.proForma).length;

  void _seedInitialData() {
    _clients.addAll([
      const ClientProfile(
        id: 'client-1',
        name: 'Vodacom Tanzania PLC',
        tinNumber: '100-890-123',
        vrnNumber: '40098765',
        billingAddress: 'Vodacom Tower, Ursino Estate, Dar es Salaam',
        email: 'procurement@vodacom.co.tz',
        maxCreditLimit: 50000000, // 50M TZS
      ),
      const ClientProfile(
        id: 'client-2',
        name: 'CRDB Bank Foundation',
        tinNumber: '101-555-888',
        vrnNumber: '40055588',
        billingAddress: 'CRDB HQ, Azikiwe St, Dar es Salaam',
        email: 'events@crdbbank.co.tz',
        maxCreditLimit: 20000000, // 20M TZS
      ),
      const ClientProfile(
        id: 'client-3',
        name: 'East African Breweries Ltd',
        tinNumber: '102-777-999',
        vrnNumber: '40077799',
        billingAddress: 'Mbagala Industrial Area',
        email: 'brand@eabl.com',
        maxCreditLimit: 100000000, // 100M TZS
      ),
    ]);

    // Sample invoices for BU-01
    _invoices.addAll([
      Invoice(
        id: 'inv-101',
        invoiceNumber: 'INV-PROD-2026-001',
        businessUnitId: '11111111-1111-1111-1111-111111111111',
        businessUnitName: 'Magique Productions',
        registeredClient: _clients[0],
        currencyCode: 'TZS',
        exchangeRate: 1.0,
        documentType: DocumentType.taxInvoice,
        status: InvoiceStatus.partiallyPaid,
        issueDate: DateTime.now().subtract(const Duration(days: 10)),
        dueDate: DateTime.now().add(const Duration(days: 20)),
        items: const [
          InvoiceLineItem(
            id: 'li-1',
            description: 'Stage Lighting & Truss Rigging - 3 Days',
            quantity: 1,
            unitPrice: 12000000,
            applyVat: true,
          ),
          InvoiceLineItem(
            id: 'li-2',
            description: 'Sound Engineering & Line Array Audio',
            quantity: 1,
            unitPrice: 8500000,
            applyVat: true,
          ),
        ],
        payments: [
          PaymentRecord(
            id: 'pay-1',
            invoiceId: 'inv-101',
            amount: 10000000,
            date: DateTime.now().subtract(const Duration(days: 2)),
            paymentMethod: 'Bank Wire',
            referenceNote: 'REF-TX-889922',
          ),
        ],
      ),
      Invoice(
        id: 'inv-102',
        invoiceNumber: 'PRO-PROD-2026-002',
        businessUnitId: '11111111-1111-1111-1111-111111111111',
        businessUnitName: 'Magique Productions',
        registeredClient: _clients[1],
        currencyCode: 'TZS',
        exchangeRate: 1.0,
        documentType: DocumentType.proForma,
        status: InvoiceStatus.proForma,
        issueDate: DateTime.now().subtract(const Duration(days: 3)),
        dueDate: DateTime.now().add(const Duration(days: 11)),
        items: const [
          InvoiceLineItem(
            id: 'li-3',
            description: 'LED Video Wall P2.9 (8m x 4m) Rental',
            quantity: 1,
            unitPrice: 15000000,
            applyVat: true,
          ),
        ],
      ),
      Invoice(
        id: 'inv-103',
        invoiceNumber: 'INV-PROD-2026-003',
        businessUnitId: '11111111-1111-1111-1111-111111111111',
        businessUnitName: 'Magique Productions',
        walkInClientName: 'Kibo Safaris Ltd',
        walkInClientTin: '109-888-777',
        walkInClientAddress: 'Arusha Road, Moshi',
        currencyCode: 'TZS',
        exchangeRate: 1.0,
        documentType: DocumentType.taxInvoice,
        status: InvoiceStatus.sent,
        issueDate: DateTime.now().subtract(const Duration(days: 16)),
        dueDate: DateTime.now().subtract(const Duration(days: 2)), // Overdue
        items: const [
          InvoiceLineItem(
            id: 'li-4',
            description: 'Wireless Microphones & Backup Generator',
            quantity: 2,
            unitPrice: 1500000,
            applyVat: true,
          ),
        ],
      ),
    ]);
  }

  void registerPayment(String invoiceId, double amount, String method, String reference) {
    final index = _invoices.indexWhere((i) => i.id == invoiceId);
    if (index == -1) return;

    final invoice = _invoices[index];
    final payment = PaymentRecord(
      id: 'pay-${DateTime.now().millisecondsSinceEpoch}',
      invoiceId: invoiceId,
      amount: amount,
      date: DateTime.now(),
      paymentMethod: method,
      referenceNote: reference,
    );

    final updatedPayments = List<PaymentRecord>.from(invoice.payments)..add(payment);
    final totalPaid = updatedPayments.fold(0.0, (sum, p) => sum + p.amount);

    InvoiceStatus newStatus = invoice.status;
    if (totalPaid >= invoice.grandTotal) {
      newStatus = InvoiceStatus.paid;
    } else if (totalPaid > 0) {
      newStatus = InvoiceStatus.partiallyPaid;
    }

    _invoices[index] = Invoice(
      id: invoice.id,
      invoiceNumber: invoice.invoiceNumber,
      businessUnitId: invoice.businessUnitId,
      businessUnitName: invoice.businessUnitName,
      registeredClient: invoice.registeredClient,
      walkInClientName: invoice.walkInClientName,
      walkInClientTin: invoice.walkInClientTin,
      walkInClientAddress: invoice.walkInClientAddress,
      currencyCode: invoice.currencyCode,
      exchangeRate: invoice.exchangeRate,
      clientPoNumber: invoice.clientPoNumber,
      documentType: invoice.documentType,
      status: newStatus,
      issueDate: invoice.issueDate,
      dueDate: invoice.dueDate,
      items: invoice.items,
      payments: updatedPayments,
      notes: invoice.notes,
    );

    notifyListeners();
  }

  String _generateNextInvoiceNumber(DocumentType type) {
    final prefix = type == DocumentType.taxInvoice ? 'INV' : 'PRO';
    final buPrefix = appState.businessUnits.firstWhere(
      (b) => b.id == activeBusinessUnitId,
      orElse: () => appState.businessUnits.first,
    ).code.substring(0, 3).toUpperCase();
    final year = DateTime.now().year;

    final relatedInvoices = _invoices.where((i) =>
      i.businessUnitId == activeBusinessUnitId &&
      i.documentType == type
    ).toList();

    final count = relatedInvoices.length + 1;
    return '$prefix-$buPrefix-$year-${count.toString().padLeft(3, '0')}';
  }

  Invoice createInvoice({
    required ClientProfile? registeredClient,
    String? walkInName,
    String? walkInTin,
    String? walkInAddress,
    required List<InvoiceLineItem> items,
    required DocumentType type,
    String currencyCode = 'TZS',
    double exchangeRate = 1.0,
    String? clientPoNumber,
    String? notes,
  }) {
    // Client Credit Limit Check
    if (registeredClient != null && registeredClient.maxCreditLimit != null) {
      final currentBalance = _invoices
          .where((i) => i.clientDisplayName == registeredClient.name && i.status != InvoiceStatus.draft && i.status != InvoiceStatus.proForma)
          .fold(0.0, (sum, i) => sum + i.balanceDue);
          
      final newInvoiceTotal = items.fold(0.0, (sum, item) => sum + item.total);
      
      if ((currentBalance + newInvoiceTotal) > registeredClient.maxCreditLimit!) {
        throw Exception("CREDIT HOLD: Client's credit limit of ${registeredClient.maxCreditLimit} exceeded. Outstanding: $currentBalance. New Invoice: $newInvoiceTotal.");
      }
    }

    final invoice = Invoice(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      invoiceNumber: _generateNextInvoiceNumber(type),
      businessUnitId: activeBusinessUnitId,
      businessUnitName: activeBusinessUnitName,
      registeredClient: registeredClient,
      walkInClientName: walkInName,
      walkInClientTin: walkInTin,
      walkInClientAddress: walkInAddress,
      currencyCode: currencyCode,
      exchangeRate: exchangeRate,
      clientPoNumber: clientPoNumber,
      documentType: type,
      status: type == DocumentType.proForma ? InvoiceStatus.proForma : InvoiceStatus.sent, // Auto-sent for demo
      issueDate: DateTime.now(),
      dueDate: DateTime.now().add(const Duration(days: 14)),
      items: items,
      notes: notes,
    );
    _invoices.insert(0, invoice);
    notifyListeners();
    return invoice;
  }

  void convertProFormaToTaxInvoice(String invoiceId) {
    final index = _invoices.indexWhere((i) => i.id == invoiceId);
    if (index == -1) return;

    final old = _invoices[index];
    if (old.documentType != DocumentType.proForma) return;

    final newInvoice = Invoice(
      id: old.id,
      invoiceNumber: _generateNextInvoiceNumber(DocumentType.taxInvoice),
      businessUnitId: old.businessUnitId,
      businessUnitName: old.businessUnitName,
      registeredClient: old.registeredClient,
      walkInClientName: old.walkInClientName,
      walkInClientTin: old.walkInClientTin,
      walkInClientAddress: old.walkInClientAddress,
      currencyCode: old.currencyCode,
      exchangeRate: old.exchangeRate,
      clientPoNumber: old.clientPoNumber,
      documentType: DocumentType.taxInvoice,
      status: InvoiceStatus.sent,
      issueDate: DateTime.now(),
      dueDate: DateTime.now().add(const Duration(days: 14)),
      items: old.items,
      payments: old.payments,
      notes: old.notes,
    );

    _invoices[index] = newInvoice;
    notifyListeners();
  }
}
