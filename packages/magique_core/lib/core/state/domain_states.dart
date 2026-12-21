import 'package:flutter/foundation.dart';
import '../localization/app_strings.dart';
import '../models/app_models.dart' hide InvoiceLineItem;
import '../models/invoice_models.dart';
import '../services/api_service.dart';
import 'app_state.dart';

/// App identity used by companion apps to enforce role allowlists at login.
enum MagiqueAppTarget {
  portal,
  pos,
  ops,
  client,
}

/// Focused authentication and role-guard slice shared by all companion apps.
class AuthSessionSlice extends ChangeNotifier {
  final AppState _root;

  AuthSessionSlice(this._root) {
    _root.addListener(notifyListeners);
  }

  bool get isLoggedIn => _root.isLoggedIn;
  RolePersona get currentPersona => _root.currentPersona;
  AppLanguage get currentLanguage => _root.currentLanguage;
  bool get isSwahili => _root.isSwahili;
  String? get selectedBusinessUnitId => _root.selectedBusinessUnitId;
  bool get requiresPinSetup => _root.requiresPinSetup;

  /// Verifies whether the signed-in role is permitted inside the given companion app.
  bool isRoleAllowedForApp(MagiqueAppTarget target) {
    final role = _root.currentPersona.role;
    switch (target) {
      case MagiqueAppTarget.portal:
        return true;
      case MagiqueAppTarget.pos:
        return _root.currentPersona.isGroupOwner || role == UserRole.waiterFloorStaff ||
            role == UserRole.frontBarBartender ||
            role == UserRole.barCashier ||
            role == UserRole.kitchenChef ||
            role == UserRole.barSupervisor ||
            role == UserRole.barOperationsManager ||
            role == UserRole.mainStoreManager ||
            role == UserRole.managingDirector ||
            role == UserRole.systemAdministrator;
      case MagiqueAppTarget.ops:
        return role == UserRole.assetStoreKeeper ||
            role == UserRole.departmentHead ||
            role == UserRole.employeeRequester ||
            role == UserRole.inventoryAuditor ||
            role == UserRole.managingDirector ||
            role == UserRole.systemAdministrator;
      case MagiqueAppTarget.client:
        return false; // External clients use dedicated ClientPortalSlice / ClientPortalController
    }
  }

  void setLanguage(AppLanguage lang) => _root.setLanguage(lang);
  void logout() => _root.logout();

  @override
  void dispose() {
    _root.removeListener(notifyListeners);
    super.dispose();
  }
}

/// Focused Bar & Hospitality POS slice for `apps/magique_pos`.
class BarPosSlice extends ChangeNotifier {
  final AppState _root;

  BarPosSlice(this._root) {
    _root.addListener(notifyListeners);
  }

  List<BarProduct> get products => _root.barProducts;
  bool get isSyncingLiveData => _root.isSyncingLiveData;
  String? get selectedBusinessUnitId => _root.selectedBusinessUnitId;

  Future<void> refresh() => _root.syncAllLiveDataFromApi();

  @override
  void dispose() {
    _root.removeListener(notifyListeners);
    super.dispose();
  }
}

/// Focused Field & Asset Operations slice for `apps/magique_ops`.
class AssetsOpsSlice extends ChangeNotifier {
  final AppState _root;

  AssetsOpsSlice(this._root) {
    _root.addListener(notifyListeners);
  }

  List<AssetItem> get visibleAssets => _root.visibleAssets;
  List<AssetRequest> get requests => _root.assetRequests;
  bool get isSyncingLiveData => _root.isSyncingLiveData;

  Future<void> refresh() => _root.syncAllLiveDataFromApi();

  @override
  void dispose() {
    _root.removeListener(notifyListeners);
    super.dispose();
  }
}

/// Bilingual-safe error keys for [ClientPortalSlice].
enum ClientPortalErrorKey {
  syncFailed,
  networkError,
}

/// Dedicated External Client Portal slice for `apps/magique_client`.
class ClientPortalSlice extends ChangeNotifier {
  ClientProfile? _profile;
  List<Invoice> _invoices = const [];
  Map<String, dynamic>? _statement;
  bool _isLoggedIn = false;
  bool _isExternalClientUser = false;
  bool _isLoading = false;
  String? _error;
  ClientPortalErrorKey? _errorKey;

  ClientProfile? get profile => _profile;
  List<Invoice> get invoices => List.unmodifiable(_invoices);
  Map<String, dynamic>? get statement => _statement;
  bool get isLoggedIn => _isLoggedIn;
  bool get isExternalClientUser => _isExternalClientUser;
  bool get isLoading => _isLoading;
  String? get error => _error;
  ClientPortalErrorKey? get errorKey => _errorKey;

  /// Returns a concise bilingual error message for the current [errorKey] or custom [error].
  String? localizedError(AppLanguage language) {
    if (_errorKey != null) {
      final s = AppStrings.of(language);
      switch (_errorKey!) {
        case ClientPortalErrorKey.syncFailed:
          return s.clientSyncError;
        case ClientPortalErrorKey.networkError:
          return s.clientNetworkError;
      }
    }
    return _error;
  }

  void setAuthenticatedUser(Map<String, dynamic> user) {
    final userType = (user['userType'] ?? '').toString().toLowerCase();
    _isExternalClientUser = userType == 'clientportal' || userType == '4';
    _isLoggedIn = true;
    notifyListeners();
  }

  void setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }

  void setData({
    ClientProfile? profile,
    List<Invoice>? invoices,
    Map<String, dynamic>? statement,
    String? error,
    ClientPortalErrorKey? errorKey,
  }) {
    if (profile != null) _profile = profile;
    if (invoices != null) _invoices = invoices;
    if (statement != null) _statement = statement;
    _error = error;
    _errorKey = errorKey;
    _isLoading = false;
    notifyListeners();
  }

  Future<void> refreshFromApi({AppLanguage language = AppLanguage.english}) async {
    setLoading(true);
    final s = AppStrings.of(language);
    try {
      final profileJson = await ApiService.fetchClientPortalProfile();
      final invoicesJson = await ApiService.fetchClientPortalInvoices();
      final statementJson = await ApiService.fetchClientPortalStatement();

      final parsedProfile = profileJson != null
          ? ClientProfile(
              id: (profileJson['id'] ?? '').toString(),
              name: (profileJson['name'] ?? 'Client').toString(),
              tinNumber: profileJson['tinNumber']?.toString(),
              vrnNumber: profileJson['vrnNumber']?.toString(),
              billingAddress: (profileJson['billingAddress'] ?? '').toString(),
              contactPerson: profileJson['contactPerson']?.toString(),
              email: profileJson['email']?.toString(),
              phone: profileJson['phone']?.toString(),
            )
          : _profile;

      final parsedInvoices = invoicesJson != null
          ? invoicesJson.map((m) => _parseInvoice(m, parsedProfile)).toList()
          : _invoices;

      final failed = profileJson == null && invoicesJson == null;
      setData(
        profile: parsedProfile,
        invoices: parsedInvoices,
        statement: statementJson,
        error: failed ? s.clientSyncError : null,
        errorKey: failed ? ClientPortalErrorKey.syncFailed : null,
      );
    } catch (_) {
      setData(
        error: s.clientNetworkError,
        errorKey: ClientPortalErrorKey.networkError,
      );
    }
  }

  void logout() {
    ApiService.clearAuthToken();
    _isLoggedIn = false;
    _isExternalClientUser = false;
    _profile = null;
    _invoices = const [];
    _statement = null;
    _error = null;
    _errorKey = null;
    _isLoading = false;
    notifyListeners();
  }

  static Invoice _parseInvoice(Map<String, dynamic> j, ClientProfile? profile) {
    final docStr = (j['documentType'] ?? 'TaxInvoice').toString().toLowerCase();
    final docType = DocumentType.values.firstWhere(
      (d) => d.name.toLowerCase() == docStr,
      orElse: () => DocumentType.taxInvoice,
    );
    final statusStr = (j['status'] ?? 'Sent').toString().toLowerCase();
    final status = InvoiceStatus.values.firstWhere(
      (s) => s.name.toLowerCase() == statusStr,
      orElse: () => InvoiceStatus.sent,
    );
    final rawItems = (j['items'] as List<dynamic>?) ?? const [];
    final items = rawItems.map((it) {
      final m = Map<String, dynamic>.from(it as Map);
      return InvoiceLineItem(
        id: (m['id'] ?? '').toString(),
        description: (m['description'] ?? '').toString(),
        quantity: (m['quantity'] as num?)?.toInt() ?? 1,
        unitPrice: (m['unitPrice'] as num?)?.toDouble() ?? 0.0,
        applyVat: m['applyVat'] != false,
        discount: (m['discount'] as num?)?.toDouble() ?? 0.0,
      );
    }).toList();

    final rawPayments = (j['payments'] as List<dynamic>?) ?? const [];
    final payments = rawPayments.map((p) {
      final m = Map<String, dynamic>.from(p as Map);
      return PaymentRecord(
        id: (m['id'] ?? '').toString(),
        invoiceId: (j['id'] ?? '').toString(),
        amount: (m['amount'] as num?)?.toDouble() ?? 0.0,
        date: DateTime.tryParse((m['paymentDate'] ?? '').toString()) ?? DateTime.now(),
        paymentMethod: (m['paymentMethod'] ?? 'Transfer').toString(),
        referenceNote: m['referenceNote']?.toString(),
      );
    }).toList();

    return Invoice(
      id: (j['id'] ?? '').toString(),
      invoiceNumber: (j['invoiceNumber'] ?? '').toString(),
      businessUnitId: (j['businessUnitId'] ?? '').toString(),
      businessUnitName: (j['businessUnitName'] ?? 'Magique Group').toString(),
      registeredClient: profile,
      walkInClientName: j['clientDisplayName']?.toString(),
      documentType: docType,
      status: status,
      currencyCode: (j['currencyCode'] ?? 'TZS').toString(),
      exchangeRate: (j['exchangeRate'] as num?)?.toDouble() ?? 1.0,
      clientPoNumber: j['clientPoNumber']?.toString(),
      issueDate: DateTime.tryParse((j['issueDate'] ?? '').toString()) ?? DateTime.now(),
      dueDate: DateTime.tryParse((j['dueDate'] ?? '').toString()) ?? DateTime.now(),
      items: items,
      payments: payments,
      notes: j['notes']?.toString(),
      parentInvoiceId: j['parentInvoiceId']?.toString(),
    );
  }
}
