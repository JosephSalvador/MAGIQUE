import 'dart:async';
import 'package:flutter/material.dart';
import '../models/app_models.dart' hide InvoiceLineItem;
import '../models/invoice_models.dart';
import '../services/api_service.dart';
import 'app_state.dart';

class InvoiceState extends ChangeNotifier {
  final List<Invoice> _invoices = [];
  final List<ClientProfile> _clients = [];
  bool _isSyncing = false;

  final AppState appState;

  bool get isSyncing => _isSyncing;

  InvoiceState(this.appState) {
    appState.addListener(_onAppStateChanged);
    if (ApiService.hasActiveSession) {
      unawaited(syncLiveInvoicesFromApi());
    }
  }

  Future<void> syncLiveInvoicesFromApi() async {
    if (!ApiService.hasActiveSession || _isSyncing) return;
    _isSyncing = true;
    notifyListeners();
    try {
      final results = await Future.wait<List<Map<String, dynamic>>?>([
        ApiService.fetchClients(),
        ApiService.fetchInvoices(),
      ]);

      final liveClients = results[0];
      final liveInvoices = results[1];

      if (liveClients != null) {
        _clients
          ..clear()
          ..addAll(liveClients.map((c) => ClientProfile(
                id: (c['id'] ?? '').toString(),
                name: (c['name'] ?? '').toString(),
                tinNumber: c['tinNumber']?.toString(),
                vrnNumber: c['vrnNumber']?.toString(),
                billingAddress: (c['billingAddress'] ?? '').toString(),
                email: c['email']?.toString(),
                phone: c['phoneNumber']?.toString(),
                maxCreditLimit: (c['maxCreditLimit'] as num?)?.toDouble(),
              )));
      }

      if (liveInvoices != null) {
        final buNamesById = {for (final b in appState.businessUnits) b.id: b.name};
        _invoices
          ..clear()
          ..addAll(liveInvoices.map((inv) {
            final buId = (inv['businessUnitId'] ?? '').toString();
            final rawType = (inv['documentType'] ?? 'TaxInvoice').toString().toLowerCase();
            final docType = rawType.contains('proforma')
                ? DocumentType.proForma
                : (rawType.contains('credit')
                    ? DocumentType.creditNote
                    : (rawType.contains('receipt') ? DocumentType.receipt : DocumentType.taxInvoice));
            final rawStatus = (inv['status'] ?? 'Sent').toString().toLowerCase();
            final status = rawStatus.contains('draft')
                ? InvoiceStatus.draft
                : (rawStatus.contains('proforma')
                    ? InvoiceStatus.proForma
                    : (rawStatus.contains('partial')
                        ? InvoiceStatus.partiallyPaid
                        : (rawStatus.contains('paid')
                            ? InvoiceStatus.paid
                            : (rawStatus.contains('overdue')
                                ? InvoiceStatus.overdue
                                : (rawStatus.contains('cancel') ? InvoiceStatus.cancelled : InvoiceStatus.sent)))));
            final rawItems = (inv['items'] as List<dynamic>? ?? const []);
            final rawPayments = (inv['payments'] as List<dynamic>? ?? const []);
            final invId = (inv['id'] ?? '').toString();
            return Invoice(
              id: invId,
              invoiceNumber: (inv['invoiceNumber'] ?? '').toString(),
              businessUnitId: buId,
              businessUnitName: buNamesById[buId] ?? activeBusinessUnitName,
              walkInClientName: (inv['clientDisplayName'] ?? 'Client').toString(),
              currencyCode: (inv['currencyCode'] ?? 'TZS').toString(),
              exchangeRate: (inv['exchangeRate'] as num?)?.toDouble() ?? 1.0,
              clientPoNumber: inv['clientPoNumber']?.toString(),
              documentType: docType,
              status: status,
              issueDate: DateTime.tryParse((inv['issueDate'] ?? '').toString()) ?? DateTime.now(),
              dueDate: DateTime.tryParse((inv['dueDate'] ?? '').toString()) ?? DateTime.now(),
              items: rawItems
                  .map((item) => InvoiceLineItem(
                        id: (item['id'] ?? '').toString(),
                        description: (item['description'] ?? '').toString(),
                        quantity: (item['quantity'] as num?)?.toInt() ?? 1,
                        unitPrice: (item['unitPrice'] as num?)?.toDouble() ?? 0.0,
                        applyVat: item['applyVat'] != false,
                        discount: (item['discount'] as num?)?.toDouble() ?? 0.0,
                      ))
                  .toList(),
              payments: rawPayments
                  .map((p) => PaymentRecord(
                        id: (p['id'] ?? '').toString(),
                        invoiceId: invId,
                        amount: (p['amount'] as num?)?.toDouble() ?? 0.0,
                        date: DateTime.tryParse((p['paymentDate'] ?? '').toString()) ?? DateTime.now(),
                        paymentMethod: (p['paymentMethod'] ?? 'Cash').toString(),
                        referenceNote: p['referenceNote']?.toString(),
                      ))
                  .toList(),
            );
          }));
      }
    } finally {
      _isSyncing = false;
      notifyListeners();
    }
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

  Future<ClientProfile> addClient(ClientProfile client) async {
    _clients.add(client);
    notifyListeners();

    if (ApiService.hasActiveSession) {
      try {
        final res = await ApiService.createClient(
          name: client.name,
          tinNumber: client.tinNumber,
          vrnNumber: client.vrnNumber,
          billingAddress: client.billingAddress,
          email: client.email,
          phoneNumber: client.phone,
          maxCreditLimit: client.maxCreditLimit,
        );
        if (res != null) {
          await syncLiveInvoicesFromApi();
        }
      } catch (_) {}
    }

    return client;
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

    // Persist payment live to PostgreSQL / SQLite database (POST /api/v1/invoices/{id}/payments)
    if (ApiService.hasActiveSession) {
      unawaited(() async {
        try {
          final res = await ApiService.registerInvoicePayment(
            invoiceId: invoiceId,
            amountTzs: amount,
            paymentMethod: method,
            referenceNote: reference,
          );
          if (res['success'] == true) {
            await syncLiveInvoicesFromApi();
          }
        } catch (_) {}
      }());
    }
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

    // Persist live to PostgreSQL / SQLite database (POST /api/v1/invoices)
    if (ApiService.hasActiveSession) {
      unawaited(() async {
        try {
          final res = await ApiService.createInvoice(
            businessUnitId: activeBusinessUnitId,
            clientProfileId: registeredClient?.id,
            walkInClientName: walkInName,
            walkInClientTin: walkInTin,
            walkInClientAddress: walkInAddress,
            currencyCode: currencyCode,
            exchangeRate: exchangeRate,
            clientPoNumber: clientPoNumber,
            documentType: type == DocumentType.proForma ? 0 : 1,
            items: items.map((it) => {
              'description': it.description,
              'quantity': it.quantity,
              'unitPrice': it.unitPrice,
              'applyVat': it.applyVat,
              'discount': it.discount,
            }).toList(),
            notes: notes,
          );
          if (res != null) {
            await syncLiveInvoicesFromApi();
          }
        } catch (_) {}
      }());
    }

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

    // Persist conversion live to database (POST /api/v1/invoices/{id}/convert)
    if (ApiService.hasActiveSession) {
      unawaited(() async {
        try {
          final res = await ApiService.convertProFormaToTaxInvoice(invoiceId: invoiceId);
          if (res['success'] == true) {
            await syncLiveInvoicesFromApi();
          }
        } catch (_) {}
      }());
    }
  }
}
