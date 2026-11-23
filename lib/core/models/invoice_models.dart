enum InvoiceStatus {
  draft,
  proForma,
  sent,
  partiallyPaid,
  paid,
  overdue,
  cancelled,
}

enum DocumentType {
  taxInvoice,
  proForma,
  creditNote,
  receipt,
}

class InvoiceLineItem {
  final String id;
  final String description;
  final int quantity;
  final double unitPrice;
  final bool applyVat;
  final double discount;

  const InvoiceLineItem({
    required this.id,
    required this.description,
    required this.quantity,
    required this.unitPrice,
    this.applyVat = true,
    this.discount = 0.0,
  });

  double get subtotal => (quantity * unitPrice) - discount;
  double get vatAmount => applyVat ? subtotal * 0.18 : 0.0;
  double get total => subtotal + vatAmount;
}

class ClientProfile {
  final String id;
  final String name;
  final String? tinNumber;
  final String? vrnNumber;
  final String billingAddress;
  final String? contactPerson;
  final String? email;
  final String? phone;
  final double? maxCreditLimit;

  const ClientProfile({
    required this.id,
    required this.name,
    this.tinNumber,
    this.vrnNumber,
    required this.billingAddress,
    this.contactPerson,
    this.email,
    this.phone,
    this.maxCreditLimit,
  });
}

class PaymentRecord {
  final String id;
  final String invoiceId;
  final double amount;
  final DateTime date;
  final String paymentMethod;
  final String? referenceNote;

  const PaymentRecord({
    required this.id,
    required this.invoiceId,
    required this.amount,
    required this.date,
    required this.paymentMethod,
    this.referenceNote,
  });
}

class Invoice {
  final String id;
  final String invoiceNumber;
  final String businessUnitId;
  final String businessUnitName;
  final ClientProfile? registeredClient;
  final String? walkInClientName; // For unregistered clients
  final String? walkInClientTin;
  final String? walkInClientAddress;

  final DocumentType documentType;
  final InvoiceStatus status;
  
  final String currencyCode;
  final double exchangeRate;
  final String? clientPoNumber;

  final DateTime issueDate;
  final DateTime dueDate;

  final List<InvoiceLineItem> items;
  final List<PaymentRecord> payments;
  final String? notes;

  const Invoice({
    required this.id,
    required this.invoiceNumber,
    required this.businessUnitId,
    required this.businessUnitName,
    this.registeredClient,
    this.walkInClientName,
    this.walkInClientTin,
    this.walkInClientAddress,
    required this.documentType,
    required this.status,
    this.currencyCode = 'TZS',
    this.exchangeRate = 1.0,
    this.clientPoNumber,
    required this.issueDate,
    required this.dueDate,
    required this.items,
    this.payments = const [],
    this.notes,
  });

  String get clientDisplayName => registeredClient?.name ?? walkInClientName ?? 'Unknown Client';

  double get subtotal => items.fold(0, (sum, item) => sum + item.subtotal);
  double get totalVat => items.fold(0, (sum, item) => sum + item.vatAmount);
  double get grandTotal => subtotal + totalVat;

  double get amountPaid => payments.fold(0, (sum, payment) => sum + payment.amount);
  double get balanceDue => grandTotal - amountPaid;

  bool get isOverdue => balanceDue > 0 && DateTime.now().isAfter(dueDate) && status != InvoiceStatus.draft && status != InvoiceStatus.proForma;

  String get formattedStatus {
    if (status == InvoiceStatus.proForma) return 'PRO-FORMA';
    if (isOverdue) return 'OVERDUE';
    if (status == InvoiceStatus.partiallyPaid) return 'PARTIAL';
    if (status == InvoiceStatus.paid) return 'PAID';
    if (status == InvoiceStatus.sent) return 'SENT';
    if (status == InvoiceStatus.draft) return 'DRAFT';
    return status.name.toUpperCase();
  }

  Invoice copyWith({
    InvoiceStatus? status,
    List<PaymentRecord>? payments,
  }) {
    return Invoice(
      id: id,
      invoiceNumber: invoiceNumber,
      businessUnitId: businessUnitId,
      businessUnitName: businessUnitName,
      registeredClient: registeredClient,
      walkInClientName: walkInClientName,
      walkInClientTin: walkInClientTin,
      walkInClientAddress: walkInClientAddress,
      documentType: documentType,
      status: status ?? this.status,
      currencyCode: currencyCode,
      exchangeRate: exchangeRate,
      clientPoNumber: clientPoNumber,
      issueDate: issueDate,
      dueDate: dueDate,
      items: items,
      payments: payments ?? this.payments,
      notes: notes,
    );
  }
}
