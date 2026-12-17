import '../utils/formatters.dart';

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
  taxInvoice('TAX INVOICE', 'INV', 'Official TRA-compliant commercial tax invoice'),
  proForma('PRO-FORMA INVOICE', 'PI', 'Advance billing for procurement, deposit & customs'),
  quotation('QUOTATION / ESTIMATE', 'QT', 'Commercial bid & proposal with price validity'),
  deliveryNote('DELIVERY NOTE / WAYBILL', 'DN', 'Equipment dispatch & receiving gate pass manifest'),
  creditNote('CREDIT NOTE', 'CN', 'Fiscal credit adjustment or returned asset reduction'),
  receipt('PAYMENT RECEIPT', 'RCT', 'Official settlement proof of payment received');

  final String label;
  final String prefix;
  final String description;

  const DocumentType(this.label, this.prefix, this.description);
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

  double get grossAmount => quantity * unitPrice;
  double get effectiveDiscount => discount.clamp(0.0, grossAmount);
  double get subtotal => grossAmount - effectiveDiscount;
  double get vatAmount => applyVat ? subtotal * 0.18 : 0.0;
  double get total => subtotal + vatAmount;

  InvoiceLineItem copyWith({
    String? id,
    String? description,
    int? quantity,
    double? unitPrice,
    bool? applyVat,
    double? discount,
  }) {
    return InvoiceLineItem(
      id: id ?? this.id,
      description: description ?? this.description,
      quantity: quantity ?? this.quantity,
      unitPrice: unitPrice ?? this.unitPrice,
      applyVat: applyVat ?? this.applyVat,
      discount: discount ?? this.discount,
    );
  }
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
  final DateTime? validUntil; // For Quotations (e.g. Valid for 14 days)

  // Logistics & Delivery Manifest metadata
  final String? deliveredBy;
  final String? receivedBy;
  final String? vehicleReg;
  final String? gatePassNumber;

  final String? bankDetails;
  final String templateStyle; // 'minimalist', 'corporate', 'industrial'

  final List<InvoiceLineItem> items;
  final List<PaymentRecord> payments;
  final String? notes;
  final String? parentInvoiceId;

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
    this.validUntil,
    this.deliveredBy,
    this.receivedBy,
    this.vehicleReg,
    this.gatePassNumber,
    this.bankDetails,
    this.templateStyle = 'corporate',
    required this.items,
    this.payments = const [],
    this.notes,
    this.parentInvoiceId,
  });

  String get clientDisplayName => registeredClient?.name ?? walkInClientName ?? 'Unknown Client';
  String? get clientTinDisplay => registeredClient?.tinNumber ?? walkInClientTin;
  String? get clientAddressDisplay => registeredClient?.billingAddress ?? walkInClientAddress;

  double get subtotal => items.fold(0, (sum, item) => sum + item.subtotal);
  double get totalDiscount => items.fold(0, (sum, item) => sum + item.effectiveDiscount);
  double get totalVat => items.fold(0, (sum, item) => sum + item.vatAmount);
  double get grandTotal => subtotal + totalVat;

  double get amountPaid => payments.fold(0, (sum, payment) => sum + payment.amount);
  double get balanceDue => (grandTotal - amountPaid).clamp(0.0, double.infinity);

  String formatAmount(double amount) {
    return currencyCode == 'TZS'
        ? formatTzs(amount)
        : '$currencyCode ${amount.toStringAsFixed(2)}';
  }

  /// True only for active commercial tax invoices with an unpaid balance past due date.
  bool get isOverdue =>
      balanceDue > 0 &&
      DateTime.now().isAfter(dueDate) &&
      status != InvoiceStatus.draft &&
      status != InvoiceStatus.proForma &&
      status != InvoiceStatus.cancelled &&
      status != InvoiceStatus.paid &&
      documentType != DocumentType.quotation &&
      documentType != DocumentType.deliveryNote &&
      documentType != DocumentType.creditNote &&
      documentType != DocumentType.receipt;

  /// True if this document represents a collectible Accounts Receivable balance.
  bool get isReceivable =>
      status != InvoiceStatus.cancelled &&
      status != InvoiceStatus.draft &&
      status != InvoiceStatus.proForma &&
      documentType == DocumentType.taxInvoice;

  bool get isEditable =>
      status != InvoiceStatus.paid &&
      status != InvoiceStatus.cancelled &&
      documentType != DocumentType.creditNote &&
      documentType != DocumentType.receipt;

  bool get canRegisterPayment =>
      balanceDue > 0 &&
      status != InvoiceStatus.cancelled &&
      status != InvoiceStatus.draft &&
      documentType == DocumentType.taxInvoice;

  String get formattedStatus {
    if (status == InvoiceStatus.cancelled) return 'CANCELLED';
    if (documentType == DocumentType.quotation) return 'QUOTATION';
    if (documentType == DocumentType.deliveryNote) return 'DISPATCHED';
    if (documentType == DocumentType.creditNote) return 'CREDIT NOTE';
    if (documentType == DocumentType.receipt) return 'RECEIPT';
    if (status == InvoiceStatus.proForma) return 'PRO-FORMA';
    if (status == InvoiceStatus.draft) return 'DRAFT';
    if (isOverdue || status == InvoiceStatus.overdue) return 'OVERDUE';
    if (status == InvoiceStatus.partiallyPaid) return 'PARTIAL';
    if (status == InvoiceStatus.paid) return 'PAID';
    if (status == InvoiceStatus.sent) return 'SENT';
    return status.name.toUpperCase();
  }

  Invoice copyWith({
    String? id,
    String? invoiceNumber,
    String? businessUnitId,
    String? businessUnitName,
    ClientProfile? registeredClient,
    String? walkInClientName,
    String? walkInClientTin,
    String? walkInClientAddress,
    DocumentType? documentType,
    InvoiceStatus? status,
    String? currencyCode,
    double? exchangeRate,
    String? clientPoNumber,
    DateTime? issueDate,
    DateTime? dueDate,
    List<InvoiceLineItem>? items,
    List<PaymentRecord>? payments,
    DateTime? validUntil,
    String? deliveredBy,
    String? receivedBy,
    String? vehicleReg,
    String? gatePassNumber,
    String? bankDetails,
    String? templateStyle,
    String? notes,
    String? parentInvoiceId,
  }) {
    return Invoice(
      id: id ?? this.id,
      invoiceNumber: invoiceNumber ?? this.invoiceNumber,
      businessUnitId: businessUnitId ?? this.businessUnitId,
      businessUnitName: businessUnitName ?? this.businessUnitName,
      registeredClient: registeredClient ?? this.registeredClient,
      walkInClientName: walkInClientName ?? this.walkInClientName,
      walkInClientTin: walkInClientTin ?? this.walkInClientTin,
      walkInClientAddress: walkInClientAddress ?? this.walkInClientAddress,
      documentType: documentType ?? this.documentType,
      status: status ?? this.status,
      currencyCode: currencyCode ?? this.currencyCode,
      exchangeRate: exchangeRate ?? this.exchangeRate,
      clientPoNumber: clientPoNumber ?? this.clientPoNumber,
      issueDate: issueDate ?? this.issueDate,
      dueDate: dueDate ?? this.dueDate,
      validUntil: validUntil ?? this.validUntil,
      deliveredBy: deliveredBy ?? this.deliveredBy,
      receivedBy: receivedBy ?? this.receivedBy,
      vehicleReg: vehicleReg ?? this.vehicleReg,
      gatePassNumber: gatePassNumber ?? this.gatePassNumber,
      bankDetails: bankDetails ?? this.bankDetails,
      templateStyle: templateStyle ?? this.templateStyle,
      items: items ?? this.items,
      payments: payments ?? this.payments,
      notes: notes ?? this.notes,
      parentInvoiceId: parentInvoiceId ?? this.parentInvoiceId,
    );
  }
}
