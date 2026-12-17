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
          ..addAll(liveClients.map(clientFromApiJson));
      }

      if (liveInvoices != null) {
        _invoices
          ..clear()
          ..addAll(liveInvoices.map(invoiceFromApiJson));
      }
    } finally {
      _isSyncing = false;
      notifyListeners();
    }
  }

  ClientProfile clientFromApiJson(Map<String, dynamic> c) => ClientProfile(
        id: (c['id'] ?? '').toString(),
        name: (c['name'] ?? '').toString(),
        tinNumber: c['tinNumber']?.toString(),
        vrnNumber: c['vrnNumber']?.toString(),
        billingAddress: (c['billingAddress'] ?? '').toString(),
        email: c['email']?.toString(),
        phone: c['phoneNumber']?.toString(),
        maxCreditLimit: (c['maxCreditLimit'] as num?)?.toDouble(),
      );

  Invoice invoiceFromApiJson(Map<String, dynamic> inv) {
    final buNamesById = {for (final b in appState.businessUnits) b.id: b.name};
    final clientsById = {for (final c in _clients) c.id: c};
    final buId = (inv['businessUnitId'] ?? '').toString();
    final rawType = (inv['documentType'] ?? 'TaxInvoice').toString();
    final docType = _fromBackendDocumentType(rawType);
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
    final clientProfileId = inv['clientProfileId']?.toString();
    final registeredClient = clientProfileId != null ? clientsById[clientProfileId] : null;
    return Invoice(
      id: invId,
      invoiceNumber: (inv['invoiceNumber'] ?? '').toString(),
      businessUnitId: buId,
      businessUnitName: buNamesById[buId] ?? 'Magique Group',
      registeredClient: registeredClient,
      walkInClientName: registeredClient == null ? (inv['clientDisplayName'] ?? 'Client').toString() : null,
      walkInClientTin: inv['walkInClientTin']?.toString(),
      walkInClientAddress: inv['walkInClientAddress']?.toString(),
      currencyCode: (inv['currencyCode'] ?? 'TZS').toString(),
      exchangeRate: (inv['exchangeRate'] as num?)?.toDouble() ?? 1.0,
      clientPoNumber: inv['clientPoNumber']?.toString(),
      documentType: docType,
      status: status,
      issueDate: DateTime.tryParse((inv['issueDate'] ?? '').toString()) ?? DateTime.now(),
      dueDate: DateTime.tryParse((inv['dueDate'] ?? '').toString()) ?? DateTime.now(),
      notes: inv['notes']?.toString(),
      parentInvoiceId: inv['parentInvoiceId']?.toString(),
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
  }

  @override
  void dispose() {
    appState.removeListener(_onAppStateChanged);
    super.dispose();
  }

  void _onAppStateChanged() {
    notifyListeners();
  }

  // Active Business Unit for Invoice Module (Empty/null in Global mode = All Companies)
  String? get selectedFilterBusinessUnitId {
    if (appState.currentPersona.scope == UserScope.businessUnit) {
      return appState.currentPersona.businessUnitId;
    }
    return appState.selectedBusinessUnitId;
  }

  String get activeBusinessUnitId {
    return selectedFilterBusinessUnitId ??
        (appState.businessUnits.isNotEmpty ? appState.businessUnits.first.id : '11111111-1111-1111-1111-111111111111');
  }

  String get activeBusinessUnitName {
    final filterId = selectedFilterBusinessUnitId;
    if (filterId == null) {
      return appState.isSwahili ? 'Kampuni Zote (Holding)' : 'All Companies (Holding)';
    }
    if (appState.businessUnits.isEmpty) return 'Magique Group';
    return appState.businessUnits.firstWhere(
      (b) => b.id == filterId,
      orElse: () => appState.businessUnits.first,
    ).name;
  }

  List<Invoice> get invoices => List.unmodifiable(_invoices);
  List<ClientProfile> get clients => List.unmodifiable(_clients);

  List<Invoice> get activeInvoices {
    final filterId = selectedFilterBusinessUnitId;
    if (filterId == null) return List.unmodifiable(_invoices);
    return _invoices.where((i) => i.businessUnitId == filterId).toList();
  }

  double get totalOutstandingBalance => activeInvoices
      .where((i) => i.isReceivable)
      .fold(0.0, (sum, i) => sum + i.balanceDue);

  double get totalRevenuePaid => activeInvoices
      .where((i) => i.status != InvoiceStatus.cancelled)
      .fold(0.0, (sum, i) => sum + i.amountPaid);

  int get overdueInvoicesCount => activeInvoices
      .where((i) => i.isOverdue || (i.status == InvoiceStatus.overdue && i.isReceivable))
      .length;

  int get proFormaCount => activeInvoices
      .where((i) => i.status != InvoiceStatus.cancelled && (i.status == InvoiceStatus.proForma || i.documentType == DocumentType.proForma))
      .length;

  double outstandingBalanceForClient(ClientProfile client) {
    return _invoices
        .where((i) =>
            i.isReceivable &&
            (i.registeredClient?.id == client.id ||
                i.clientDisplayName.toLowerCase() == client.name.toLowerCase()))
        .fold(0.0, (sum, i) => sum + i.balanceDue);
  }

  static int _toBackendDocumentType(DocumentType type) {
    switch (type) {
      case DocumentType.taxInvoice:
        return 0;
      case DocumentType.proForma:
        return 1;
      case DocumentType.creditNote:
        return 2;
      case DocumentType.receipt:
        return 3;
      case DocumentType.quotation:
        return 4;
      case DocumentType.deliveryNote:
        return 5;
    }
  }

  static DocumentType _fromBackendDocumentType(String raw) {
    final lower = raw.toLowerCase();
    if (lower.contains('proforma')) return DocumentType.proForma;
    if (lower.contains('credit')) return DocumentType.creditNote;
    if (lower.contains('receipt')) return DocumentType.receipt;
    if (lower.contains('quot')) return DocumentType.quotation;
    if (lower.contains('delivery')) return DocumentType.deliveryNote;
    return DocumentType.taxInvoice;
  }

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

  void registerPayment(
    String invoiceId,
    double amount,
    String method,
    String reference, {
    bool syncToApi = true,
  }) {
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

    _invoices[index] = invoice.copyWith(
      status: newStatus,
      payments: updatedPayments,
    );

    notifyListeners();

    // Persist payment live to PostgreSQL / SQLite database (POST /api/v1/invoices/{id}/payments)
    if (ApiService.hasActiveSession) {
      unawaited(() async {
        try {
          if (syncToApi) {
            final res = await ApiService.registerInvoicePayment(
              invoiceId: invoiceId,
              amountTzs: amount,
              paymentMethod: method,
              referenceNote: reference,
            );
            if (res['success'] == true) {
              await syncLiveInvoicesFromApi();
            }
          } else {
            await syncLiveInvoicesFromApi();
          }
        } catch (_) {}
      }());
    }
  }

  String _generateNextInvoiceNumber(DocumentType type) {
    final prefix = type.prefix;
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

  Invoice convertQuotationToInvoice(String quotationId) {
    final index = _invoices.indexWhere((i) => i.id == quotationId);
    final quote = _invoices[index];
    final invNumber = _generateNextInvoiceNumber(DocumentType.taxInvoice);
    final now = DateTime.now();
    final finalInvoice = Invoice(
      id: quote.id,
      invoiceNumber: invNumber,
      businessUnitId: quote.businessUnitId,
      businessUnitName: quote.businessUnitName,
      registeredClient: quote.registeredClient,
      walkInClientName: quote.walkInClientName,
      walkInClientTin: quote.walkInClientTin,
      walkInClientAddress: quote.walkInClientAddress,
      documentType: DocumentType.taxInvoice,
      status: InvoiceStatus.sent,
      currencyCode: quote.currencyCode,
      exchangeRate: quote.exchangeRate,
      clientPoNumber: quote.clientPoNumber,
      issueDate: now,
      dueDate: now.add(const Duration(days: 14)),
      items: quote.items,
      payments: const [],
      notes: 'Converted from Quotation ${quote.invoiceNumber}. ${quote.notes ?? ""}'.trim(),
    );
    _invoices[index] = finalInvoice;
    notifyListeners();

    if (ApiService.hasActiveSession) {
      unawaited(() async {
        try {
          final res = await ApiService.convertProFormaToTaxInvoice(invoiceId: quotationId);
          if (res['success'] == true) {
            await syncLiveInvoicesFromApi();
          }
        } catch (_) {}
      }());
    }
    return finalInvoice;
  }

  Invoice generateDeliveryNoteFromInvoice(String invoiceId) {
    final base = _invoices.firstWhere((i) => i.id == invoiceId);
    final dnNumber = _generateNextInvoiceNumber(DocumentType.deliveryNote);
    final deliveryNote = Invoice(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      invoiceNumber: dnNumber,
      businessUnitId: base.businessUnitId,
      businessUnitName: base.businessUnitName,
      registeredClient: base.registeredClient,
      walkInClientName: base.walkInClientName,
      walkInClientTin: base.walkInClientTin,
      walkInClientAddress: base.walkInClientAddress,
      documentType: DocumentType.deliveryNote,
      status: InvoiceStatus.sent,
      currencyCode: base.currencyCode,
      exchangeRate: base.exchangeRate,
      clientPoNumber: base.clientPoNumber,
      issueDate: DateTime.now(),
      dueDate: DateTime.now(),
      deliveredBy: 'Magique Logistics Team',
      gatePassNumber: 'GP-${base.invoiceNumber.replaceAll("INV-", "")}',
      items: base.items,
      payments: const [],
      notes: 'Official Equipment Dispatch & Waybill for Invoice ${base.invoiceNumber}. All assets inspected prior to loading.'.trim(),
      parentInvoiceId: base.id,
    );
    _invoices.insert(0, deliveryNote);
    notifyListeners();

    if (ApiService.hasActiveSession) {
      unawaited(() async {
        try {
          final res = await ApiService.createInvoice(
            businessUnitId: base.businessUnitId,
            clientProfileId: base.registeredClient?.id,
            walkInClientName: base.walkInClientName,
            walkInClientTin: base.walkInClientTin,
            walkInClientAddress: base.walkInClientAddress,
            currencyCode: base.currencyCode,
            exchangeRate: base.exchangeRate,
            clientPoNumber: base.clientPoNumber,
            documentType: _toBackendDocumentType(DocumentType.deliveryNote),
            items: base.items.map((it) => {
              'description': it.description,
              'quantity': it.quantity,
              'unitPrice': it.unitPrice,
              'applyVat': it.applyVat,
              'discount': it.effectiveDiscount,
            }).toList(),
            notes: deliveryNote.notes,
            dueDate: deliveryNote.dueDate,
            parentInvoiceId: base.id,
          );
          if (res != null) {
            await syncLiveInvoicesFromApi();
          }
        } catch (_) {}
      }());
    }

    return deliveryNote;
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
    DateTime? dueDate,
    bool saveAsDraft = false,
    String? parentInvoiceId,
  }) {
    // Client Credit Limit Check (only applies to non-draft billable Tax Invoices)
    if (!saveAsDraft && type == DocumentType.taxInvoice && registeredClient != null && registeredClient.maxCreditLimit != null) {
      final currentBalance = outstandingBalanceForClient(registeredClient);
      final newInvoiceTotal = items.fold(0.0, (sum, item) => sum + item.total);

      if ((currentBalance + newInvoiceTotal) > registeredClient.maxCreditLimit!) {
        throw Exception(
          "CREDIT HOLD: Client's credit limit of ${registeredClient.maxCreditLimit!.toStringAsFixed(0)} $currencyCode exceeded. Outstanding: ${currentBalance.toStringAsFixed(0)}. New Invoice: ${newInvoiceTotal.toStringAsFixed(0)}.",
        );
      }
    }

    final now = DateTime.now();
    final effectiveDueDate = dueDate ?? now.add(const Duration(days: 14));
    final initialStatus = saveAsDraft
        ? InvoiceStatus.draft
        : (type == DocumentType.proForma ? InvoiceStatus.proForma : InvoiceStatus.sent);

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
      status: initialStatus,
      issueDate: now,
      dueDate: effectiveDueDate,
      validUntil: type == DocumentType.quotation ? effectiveDueDate : null,
      items: items,
      notes: notes,
      parentInvoiceId: parentInvoiceId,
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
            documentType: _toBackendDocumentType(type),
            items: items.map((it) => {
              'description': it.description,
              'quantity': it.quantity,
              'unitPrice': it.unitPrice,
              'applyVat': it.applyVat,
              'discount': it.effectiveDiscount,
            }).toList(),
            notes: notes,
            dueDate: effectiveDueDate,
            saveAsDraft: saveAsDraft,
            parentInvoiceId: parentInvoiceId,
          );
          if (res != null) {
            await syncLiveInvoicesFromApi();
          }
        } catch (_) {}
      }());
    }

    return invoice;
  }

  Invoice issueCreditNote({
    required Invoice originalInvoice,
    required List<InvoiceLineItem> items,
    required String reason,
  }) {
    final note = 'Credit Note for ${originalInvoice.invoiceNumber}: ${reason.trim()}';
    return createInvoice(
      registeredClient: originalInvoice.registeredClient,
      walkInName: originalInvoice.walkInClientName,
      walkInTin: originalInvoice.walkInClientTin,
      walkInAddress: originalInvoice.walkInClientAddress,
      items: items,
      type: DocumentType.creditNote,
      currencyCode: originalInvoice.currencyCode,
      exchangeRate: originalInvoice.exchangeRate,
      clientPoNumber: originalInvoice.clientPoNumber,
      notes: note,
      dueDate: DateTime.now(),
      parentInvoiceId: originalInvoice.id,
    );
  }

  void convertProFormaToTaxInvoice(String invoiceId, {bool syncToApi = true}) {
    final index = _invoices.indexWhere((i) => i.id == invoiceId);
    if (index == -1) return;

    final old = _invoices[index];
    if (old.documentType != DocumentType.proForma && old.documentType != DocumentType.quotation) return;

    final newInvoice = old.copyWith(
      invoiceNumber: _generateNextInvoiceNumber(DocumentType.taxInvoice),
      documentType: DocumentType.taxInvoice,
      status: InvoiceStatus.sent,
      issueDate: DateTime.now(),
      dueDate: DateTime.now().add(const Duration(days: 14)),
    );

    _invoices[index] = newInvoice;
    notifyListeners();

    // Persist conversion live to database (POST /api/v1/invoices/{id}/convert)
    if (ApiService.hasActiveSession) {
      unawaited(() async {
        try {
          if (syncToApi) {
            final res = await ApiService.convertProFormaToTaxInvoice(invoiceId: invoiceId);
            if (res['success'] == true) {
              await syncLiveInvoicesFromApi();
            }
          } else {
            await syncLiveInvoicesFromApi();
          }
        } catch (_) {}
      }());
    }
  }

  Future<void> updateClient(ClientProfile client) async {
    final idx = _clients.indexWhere((c) => c.id == client.id);
    if (idx != -1) {
      _clients[idx] = client;
      notifyListeners();
    }
    if (ApiService.hasActiveSession) {
      try {
        final res = await ApiService.updateClient(
          clientId: client.id,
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
  }

  Future<void> updateInvoice({
    required String invoiceId,
    String? clientPoNumber,
    DateTime? dueDate,
    String? notes,
    List<InvoiceLineItem>? items,
    bool publishDraft = false,
  }) async {
    final idx = _invoices.indexWhere((i) => i.id == invoiceId);
    if (idx != -1) {
      final old = _invoices[idx];
      final nextStatus = (publishDraft && old.status == InvoiceStatus.draft)
          ? (old.documentType == DocumentType.proForma ? InvoiceStatus.proForma : InvoiceStatus.sent)
          : old.status;
      _invoices[idx] = old.copyWith(
        clientPoNumber: clientPoNumber ?? old.clientPoNumber,
        dueDate: dueDate ?? old.dueDate,
        items: items ?? old.items,
        notes: notes ?? old.notes,
        status: nextStatus,
      );
      notifyListeners();
    }
    if (ApiService.hasActiveSession) {
      try {
        final res = await ApiService.updateInvoice(
          invoiceId: invoiceId,
          clientPoNumber: clientPoNumber,
          dueDate: dueDate,
          notes: notes,
          items: items?.map((it) => {
            'description': it.description,
            'quantity': it.quantity,
            'unitPrice': it.unitPrice,
            'applyVat': it.applyVat,
            'discount': it.effectiveDiscount,
          }).toList(),
          publishDraft: publishDraft,
        );
        if (res != null) {
          await syncLiveInvoicesFromApi();
        }
      } catch (_) {}
    }
  }

  Future<void> voidInvoice(String invoiceId, {String? reason}) async {
    final idx = _invoices.indexWhere((i) => i.id == invoiceId);
    if (idx != -1) {
      final old = _invoices[idx];
      _invoices[idx] = old.copyWith(
        status: InvoiceStatus.cancelled,
        notes: reason != null ? '${old.notes ?? ""}\n[Cancelled: $reason]'.trim() : old.notes,
      );
      notifyListeners();
    }
    if (ApiService.hasActiveSession) {
      try {
        final ok = await ApiService.voidInvoice(invoiceId: invoiceId, reason: reason);
        if (ok) {
          await syncLiveInvoicesFromApi();
        }
      } catch (_) {}
    }
  }
}
