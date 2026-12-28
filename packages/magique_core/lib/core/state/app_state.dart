import '../services/bar_offline_till.dart';
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import '../models/app_models.dart';
import '../services/api_service.dart';
import '../services/local_first_storage_service.dart';
import '../services/notification_stream_service.dart';
import '../services/offline_sync_queue.dart';
import '../services/workstation_storage_native.dart'
    if (dart.library.html) '../services/workstation_storage_stub.dart';

enum AppLanguage {
  english,
  swahili,
}

class AppState extends ChangeNotifier {
  /// Explicit build-time flag for demo/QA conveniences (`--dart-define=ENABLE_DEMO_MODE=true`).
  /// Always false in production builds.
  static const bool enableDemoMode = bool.fromEnvironment(
    'ENABLE_DEMO_MODE',
    defaultValue: false,
  );

  bool _posModeMutable;
  bool get posMode => _posModeMutable;
  bool get isPosMode => _posModeMutable;
  set isPosMode(bool v) => _posModeMutable = v;
  DateTime? _lastPosStaffSyncAt;
  bool _isSyncingPosStaff = false;

  AppState({bool initialLoggedIn = false, bool posMode = false})
      : _isLoggedIn = initialLoggedIn,
        _posModeMutable = posMode {
    ApiService.onSessionExpired = () {
      if (_isLoggedIn) {
        logout();
      }
    };
    if (!posMode) {
      unawaited(_loadPersistedRequisitionStatuses());
      unawaited(restoreFromLocalDiskCache());
    }
    unawaited(_loadPreferredLanguage());
  }

  Future<void> _loadPreferredLanguage() async {
    final code = await LocalFirstStorageService.loadPreferredLanguage();
    if (code == null || code.isEmpty) return;
    final loaded = code == 'en' ? AppLanguage.english : AppLanguage.swahili;
    if (_currentLanguage != loaded) {
      _currentLanguage = loaded;
      notifyListeners();
    }
  }

  final Set<String> _locallyApprovedRequestIds = {};
  final Set<String> _locallyRejectedRequestIds = {};
  final Set<String> _locallyCheckedOutRequestIds = {};
  final Set<String> _locallyReturnedRequestIds = {};

  Set<String> get locallyApprovedRequestIds => Set.unmodifiable(_locallyApprovedRequestIds);
  Set<String> get locallyRejectedRequestIds => Set.unmodifiable(_locallyRejectedRequestIds);
  Set<String> get locallyCheckedOutRequestIds => Set.unmodifiable(_locallyCheckedOutRequestIds);
  Set<String> get locallyReturnedRequestIds => Set.unmodifiable(_locallyReturnedRequestIds);

  Future<void> _loadPersistedRequisitionStatuses() async {
    try {
      final jsonStr = await platformReadRequisitionStatusJson();
      if (jsonStr == null || jsonStr.trim().isEmpty) return;
      final map = jsonDecode(jsonStr) as Map<String, dynamic>;
      bool changed = false;
      map.forEach((key, val) {
        final status = val.toString().toLowerCase();
        if (status == 'approved') {
          _locallyApprovedRequestIds.add(key);
        } else if (status == 'rejected') {
          _locallyRejectedRequestIds.add(key);
        } else if (status == 'checked out' || status == 'checkedout') {
          _locallyCheckedOutRequestIds.add(key);
        } else if (status == 'returned') {
          _locallyReturnedRequestIds.add(key);
        }
      });

      for (final req in assetRequests) {
        if (_locallyReturnedRequestIds.contains(req.id) || _locallyReturnedRequestIds.contains(req.requestCode)) {
          if (req.status != 'Returned') {
            req.status = 'Returned';
            changed = true;
          }
        } else if (_locallyCheckedOutRequestIds.contains(req.id) || _locallyCheckedOutRequestIds.contains(req.requestCode)) {
          if (req.status != 'Checked Out') {
            req.status = 'Checked Out';
            changed = true;
          }
        } else if (req.status == 'Pending') {
          if (_locallyApprovedRequestIds.contains(req.id) || _locallyApprovedRequestIds.contains(req.requestCode)) {
            req.status = 'Approved';
            changed = true;
          } else if (_locallyRejectedRequestIds.contains(req.id) || _locallyRejectedRequestIds.contains(req.requestCode)) {
            req.status = 'Rejected';
            changed = true;
          }
        }
      }
      if (changed) {
        notifyListeners();
      }
    } catch (_) {
      // Non-fatal
    }
  }

  Future<void> _persistRequisitionStatuses() async {
    try {
      final map = <String, String>{};
      for (final id in _locallyApprovedRequestIds) {
        map[id] = 'Approved';
      }
      for (final id in _locallyRejectedRequestIds) {
        map[id] = 'Rejected';
      }
      for (final id in _locallyCheckedOutRequestIds) {
        map[id] = 'Checked Out';
      }
      for (final id in _locallyReturnedRequestIds) {
        map[id] = 'Returned';
      }
      await platformWriteRequisitionStatusJson(jsonEncode(map));
    } catch (_) {
      // Non-fatal
    }
  }

  bool _isLoggedIn;
  bool get isLoggedIn => _isLoggedIn;

  String? _currentUserId;
  String? get currentUserId => _currentUserId;

  bool _hasPin = true;
  bool get hasPin => _hasPin;

  bool _requiresPinSetup = false;
  bool get requiresPinSetup => _requiresPinSetup;

  bool _requiresPasswordChange = false;
  bool get requiresPasswordChange => _requiresPasswordChange;

  // --- Shared Bar POS Terminal Config (Never-Blank Idle Timeout & Provisioning) ---
  bool _posTerminalProvisioned = false;
  bool get posTerminalProvisioned => _posTerminalProvisioned;

  String _posTerminalCode = 'POS-BAR-01';
  String get posTerminalCode => _posTerminalCode;

  String? _posBusinessUnitId;
  String? get posBusinessUnitId => _posBusinessUnitId;

  int _posIdleTimeoutSeconds = LocalFirstStorageService.defaultPosIdleTimeoutSeconds;
  int get posIdleTimeoutSeconds => _posIdleTimeoutSeconds;

  bool _posLockAfterOrder = false;
  bool get posLockAfterOrder => _posLockAfterOrder;

  bool _isPosDarkMode = true;
  bool get isPosDarkMode => _isPosDarkMode;
  bool get isDarkMode => _isPosDarkMode;

  Map<String, int> _posStaffUsageCounts = {};
  Map<String, int> get posStaffUsageCounts => Map.unmodifiable(_posStaffUsageCounts);

  bool _isSyncingLiveData = false;
  bool get isSyncingLiveData => _isSyncingLiveData;

  bool _hasSyncedLiveData = false;
  bool get hasSyncedLiveData => _hasSyncedLiveData;

  DateTime? _lastSyncedAt;
  DateTime? get lastSyncedAt => _lastSyncedAt;

  // Real-Time PostgreSQL Notifications (Phase 1 DB Feed + Phase 2 Live SSE Stream)
  final NotificationStreamService _notificationStream = NotificationStreamService();
  final List<AppNotification> _notifications = [];
  bool _isNotificationStreamConnected = false;
  bool _hasLoadedNotificationsFromApi = false;
  String? _pendingNavigationTab;
  void Function(AppNotification notification)? onRealtimeNotificationReceived;
  void Function(bool connected)? onRealtimeConnectionChanged;

  List<AppNotification> get notifications => List.unmodifiable(_notifications);
  int get unreadNotificationsCount => _notifications.where((n) => !n.isRead).length;
  bool get isNotificationStreamConnected => _isNotificationStreamConnected;
  bool get hasLoadedNotificationsFromApi => _hasLoadedNotificationsFromApi;

  String? consumePendingNavigationTab() {
    final tab = _pendingNavigationTab;
    _pendingNavigationTab = null;
    return tab;
  }

  void markPinSetupComplete() {
    _hasPin = true;
    _requiresPinSetup = false;
    notifyListeners();
  }

  void markPasswordChangeComplete() {
    _requiresPasswordChange = false;
    notifyListeners();
  }

  UserRole _currentRole = UserRole.managingDirector;
  UserRole get currentRole => _currentRole;

  AppLanguage _currentLanguage = AppLanguage.swahili;
  AppLanguage get currentLanguage => _currentLanguage;
  bool get isSwahili => _currentLanguage == AppLanguage.swahili;
  bool get isEnglish => _currentLanguage == AppLanguage.english;
  Locale get currentLocale => Locale(isSwahili ? 'sw' : 'en');

  void setLanguage(AppLanguage lang) {
    if (_currentLanguage != lang) {
      _currentLanguage = lang;
      unawaited(LocalFirstStorageService.savePreferredLanguage(
        lang == AppLanguage.swahili ? 'sw' : 'en',
      ));
      notifyListeners();
    }
  }

  void toggleLanguage() {
    setLanguage(
      _currentLanguage == AppLanguage.english
          ? AppLanguage.swahili
          : AppLanguage.english,
    );
  }

  AppModule _activeModule = AppModule.systemHub;
  AppModule get activeModule => _activeModule;

  int _subScreenIndex = 0;
  int get subScreenIndex => _subScreenIndex;

  // Multi-Business Scoping: Owner/Global can view All Businesses (null) or filter by subsidiary.
  // BusinessUnit-scoped staff are strictly restricted to their assigned Business Unit(s).
  String? _selectedBusinessUnitId;
  String? get selectedBusinessUnitId {
    if (!currentPersona.canViewAllBusinessUnits) {
      final allowed = currentPersona.allowedBusinessUnitIds;
      if (allowed.isNotEmpty) {
        if (_selectedBusinessUnitId != null && allowed.contains(_selectedBusinessUnitId)) {
          return _selectedBusinessUnitId;
        }
        return allowed.first;
      }
    }
    return _selectedBusinessUnitId;
  }

  List<BusinessUnit> get accessibleBusinessUnits {
    if (currentPersona.canViewAllBusinessUnits) {
      return businessUnits;
    }
    final allowed = currentPersona.allowedBusinessUnitIds;
    if (allowed.isEmpty) {
      return businessUnits;
    }
    final filtered = businessUnits.where((b) => allowed.contains(b.id)).toList();
    return filtered.isNotEmpty ? List.unmodifiable(filtered) : businessUnits;
  }

  void selectBusinessUnit(String? unitId) {
    if (!currentPersona.canViewAllBusinessUnits) {
      final allowed = currentPersona.allowedBusinessUnitIds;
      if (allowed.isNotEmpty) {
        if (unitId == null || !allowed.contains(unitId)) {
          _selectedBusinessUnitId = allowed.first;
          notifyListeners();
          return;
        }
      }
    }
    _selectedBusinessUnitId = unitId;
    notifyListeners();
  }

  BusinessUnit get currentBusinessUnit {
    final activeId = selectedBusinessUnitId;
    final pool = accessibleBusinessUnits;
    return pool.firstWhere(
      (b) => b.id == activeId,
      orElse: () => pool.first,
    );
  }

  // Registered Companies / Offices: EMPTY in production release builds (`dart.vm.product`),
  // hydrated directly from PostgreSQL. Non-production debug/test runs keep starter fixtures for unit tests.
  final List<BusinessUnit> _businessUnits = const bool.fromEnvironment('dart.vm.product')
      ? <BusinessUnit>[]
      : [
          const BusinessUnit(
            id: '11111111-1111-1111-1111-111111111111',
            code: 'MQ-MEDIA',
            name: 'Magique Media & Film Studios Ltd',
            category: 'MediaProduction',
            businessType: 'Production & Creative',
            officeLocation: 'Masaki Creative Hub, Dar es Salaam',
            tinNumber: '145-882-901',
            vrnNumber: '40-228193-X',
            departments: ['Production & Media', 'Equipment Store', 'Finance & Billing'],
          ),
          const BusinessUnit(
            id: '22222222-2222-2222-2222-222222222222',
            code: 'MQ-LOUNGE',
            name: 'Magique Luxury Lounge Ltd',
            category: 'HospitalityBar',
            businessType: 'Hospitality & Beverage',
            officeLocation: 'Oysterbay Promenade, Dar es Salaam',
            tinNumber: '145-882-902',
            vrnNumber: '40-228194-Y',
            enabledModules: [
              'FinanceAccounting',
              'AssetManagement',
              'InvoiceManagement',
              'BarInventory',
              'UsersAccess',
              'AuditLogs',
              'Settings',
            ],
            departments: ['Bar Dispensing', 'Floor Service', 'Kitchen & Catering', 'Main Store', 'Finance & Billing'],
          ),
          const BusinessUnit(
            id: '33333333-3333-3333-3333-333333333333',
            code: 'MQ-EVENTS',
            name: 'Magique Events & Sound Ltd',
            category: 'EventsSound',
            businessType: 'Stage, Sound & Lighting',
            officeLocation: 'Mikocheni Industrial Park, Dar es Salaam',
            tinNumber: '145-882-903',
            vrnNumber: '40-228195-Z',
            departments: ['Stage & Rigging', 'Sound & Acoustics', 'Equipment Store', 'Finance & Billing'],
          ),
        ];

  List<BusinessUnit> get managedCompanies => List.unmodifiable(_businessUnits);
  List<BusinessUnit> get businessUnits => List.unmodifiable(_businessUnits.where((b) => b.isActive));

  /// Generates a unique uppercase company code (e.g. `MQ-CATER`, `MQ-EVENTS-ARU`,
  /// or `MQ-EVENTS-2`) from [name] and optional [location], avoiding collisions
  /// with existing [_businessUnits] codes.
  String generateCompanyCode(String name, {String? location}) {
    const stopWords = {
      'magique',
      'ltd',
      'limited',
      'inc',
      'llc',
      'co',
      'company',
      'group',
      'holding',
      'holdings',
      'the',
      'and',
      'of',
      'for',
    };

    final existingCodes = _businessUnits
        .map((b) => b.code.trim().toUpperCase())
        .toSet();

    final words = name
        .toUpperCase()
        .replaceAll(RegExp(r'[^A-Z0-9\s]'), ' ')
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty && !stopWords.contains(w.toLowerCase()))
        .toList();

    final rawKeyword = words.isNotEmpty
        ? words.first
        : name.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');

    final keyword = rawKeyword.isEmpty
        ? 'UNIT'
        : (rawKeyword.length > 6 ? rawKeyword.substring(0, 6) : rawKeyword);

    final baseCode = 'MQ-$keyword';
    if (!existingCodes.contains(baseCode)) return baseCode;

    if (location != null && location.trim().isNotEmpty) {
      final locClean = location
          .toUpperCase()
          .replaceAll(RegExp(r'[^A-Z0-9]'), '');
      if (locClean.isNotEmpty) {
        final locTag = locClean.length > 3 ? locClean.substring(0, 3) : locClean;
        final locCode = '$baseCode-$locTag';
        if (!existingCodes.contains(locCode)) return locCode;
      }
    }

    var counter = 2;
    while (existingCodes.contains('$baseCode-$counter')) {
      counter++;
    }
    return '$baseCode-$counter';
  }

  Future<Map<String, dynamic>> registerBusinessUnit({
    required String name,
    required String code,
    required String businessType,
    required String officeLocation,
    String? tinNumber,
    String? vrnNumber,
    String currency = 'TZS',
    String category = 'Corporate',
    List<String>? enabledModules,
    List<String> departments = const [],
    bool autoCreateStarterBarSetup = true,
    String? managerFullName,
    String? managerEmail,
  }) async {
    final defaultDepts = departments.isNotEmpty
        ? departments
        : ['Operations', 'Finance & Billing', 'General Administration'];

    final normalizedCode = code.trim().isEmpty
        ? generateCompanyCode(name, location: officeLocation)
        : code.trim().toUpperCase();

    if (ApiService.hasActiveSession) {
      final res = await ApiService.createBusinessUnit(
        code: normalizedCode,
        name: name,
        businessType: businessType,
        officeLocation: officeLocation,
        taxIdentificationNumber: tinNumber,
        vrnNumber: vrnNumber,
        currency: currency,
        category: category,
        enabledModules: enabledModules,
        departments: departments,
        autoCreateStarterBarSetup: autoCreateStarterBarSetup,
        managerFullName: managerFullName,
        managerEmail: managerEmail,
      );
      if (res['success'] == true && res['data'] is Map<String, dynamic>) {
        final b = res['data'] as Map<String, dynamic>;
        final created = BusinessUnit(
          id: (b['id'] ?? '').toString(),
          code: (b['code'] ?? normalizedCode).toString(),
          name: (b['name'] ?? name).toString(),
          category: (b['category'] ?? category).toString(),
          businessType: (b['businessType'] ?? businessType).toString(),
          officeLocation: (b['officeLocation'] ?? officeLocation).toString(),
          tinNumber: b['taxIdentificationNumber']?.toString() ?? tinNumber?.trim(),
          vrnNumber: b['vrnNumber']?.toString() ?? vrnNumber?.trim(),
          currency: (b['currency'] ?? currency).toString(),
          isActive: b['isActive'] != false,
          enabledModules: (b['enabledModules'] as List<dynamic>?)?.map((e) => e.toString()).toList() ??
              enabledModules ??
              const ['FinanceAccounting', 'AssetManagement', 'InvoiceManagement', 'UsersAccess', 'AuditLogs', 'Settings'],
          departments: (b['departments'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? defaultDepts,
        );
        _businessUnits.add(created);
        notifyListeners();
        unawaited(syncAllLiveDataFromApi());
        return {'success': true, 'businessUnit': created};
      }
      return res;
    }

    final newUnit = BusinessUnit(
      id: 'bu-${DateTime.now().millisecondsSinceEpoch}',
      code: normalizedCode,
      name: name.trim(),
      category: category,
      businessType: businessType.trim(),
      officeLocation: officeLocation.trim(),
      tinNumber: tinNumber?.trim(),
      vrnNumber: vrnNumber?.trim(),
      currency: currency,
      totalAssetsCount: 0,
      totalAssetValueTzs: 0.0,
      enabledModules: enabledModules ??
          const ['FinanceAccounting', 'AssetManagement', 'InvoiceManagement', 'UsersAccess', 'AuditLogs', 'Settings'],
      departments: defaultDepts,
    );
    _businessUnits.add(newUnit);
    notifyListeners();
    return {'success': true, 'businessUnit': newUnit};
  }

  final Map<UserRole, RolePersona> personas = {
    // 1. Group Owner / Managing Director: Global Consolidated Scope
    UserRole.managingDirector: const RolePersona(
      role: UserRole.managingDirector,
      title: 'Managing Director / Owner',
      name: 'Joseph Mutayoba',
      initials: 'JM',
      email: 'josephmutayoba662@gmail.com',
      department: 'Executive Governance',
      scope: UserScope.global,
      businessUnitName: 'Magique Group Holding',
      officeLocation: 'Group HQ, Masaki',
      authorizedModules: [
        AppModule.systemHub,
        AppModule.executiveDashboard,
        AppModule.assetManagement,
        AppModule.barInventory,
        AppModule.invoiceManagement,
        AppModule.financeAccounting,
        AppModule.auditLogs,
      ],
    ),
    // 2. Magique Media: Employee Requester
    UserRole.employeeRequester: const RolePersona(
      role: UserRole.employeeRequester,
      title: 'Employee / Requester',
      name: 'Joel Mrema',
      initials: 'JM',
      email: 'joel@magicalnetwork.co.tz',
      department: 'Production & Media',
      scope: UserScope.businessUnit,
      businessUnitId: '11111111-1111-1111-1111-111111111111',
      businessUnitName: 'Magique Media & Film Studios Ltd',
      officeLocation: 'Masaki Creative Hub, Dar es Salaam',
      authorizedModules: [
        AppModule.systemHub,
        AppModule.assetManagement,
        AppModule.financeAccounting,
        AppModule.settings,
      ],
    ),
    // 3. Magique Media: Department Head
    UserRole.departmentHead: const RolePersona(
      role: UserRole.departmentHead,
      title: 'Department Head',
      name: 'Sarah Mwakyusa',
      initials: 'SM',
      email: 'sarah@magicalnetwork.co.tz',
      department: 'Production & Media',
      scope: UserScope.businessUnit,
      businessUnitId: '11111111-1111-1111-1111-111111111111',
      businessUnitName: 'Magique Media & Film Studios Ltd',
      officeLocation: 'Masaki Creative Hub, Dar es Salaam',
      authorizedModules: [
        AppModule.systemHub,
        AppModule.assetManagement,
        AppModule.financeAccounting,
        AppModule.settings,
      ],
    ),
    // 4. Magique Media: Asset Store Keeper
    UserRole.assetStoreKeeper: const RolePersona(
      role: UserRole.assetStoreKeeper,
      title: 'Asset Store Keeper',
      name: 'Kelvin Lema',
      initials: 'KL',
      email: 'kelvin@magicalnetwork.co.tz',
      department: 'Operations',
      scope: UserScope.businessUnit,
      businessUnitId: '11111111-1111-1111-1111-111111111111',
      businessUnitName: 'Magique Media & Film Studios Ltd',
      officeLocation: 'Masaki Creative Hub, Dar es Salaam',
      authorizedModules: [
        AppModule.systemHub,
        AppModule.assetManagement,
        AppModule.settings,
      ],
    ),
    // 5. Central Logistics Store Manager (Global)
    UserRole.mainStoreManager: const RolePersona(
      role: UserRole.mainStoreManager,
      title: 'Main Store Manager',
      name: 'David Kweka',
      initials: 'DK',
      email: 'david@magicalnetwork.co.tz',
      department: 'Logistics',
      scope: UserScope.global,
      businessUnitName: 'Central Logistics Hub',
      officeLocation: 'Mikocheni Central Store',
      authorizedModules: [
        AppModule.systemHub,
        AppModule.barInventory,
        AppModule.settings,
      ],
    ),
    // 6. Magique Lounge: Bar Operations Manager
    UserRole.barOperationsManager: const RolePersona(
      role: UserRole.barOperationsManager,
      title: 'Bar Operations Manager',
      name: 'Rehema Salum',
      initials: 'RS',
      email: 'rehema@magicalnetwork.co.tz',
      department: 'Hospitality',
      scope: UserScope.businessUnit,
      businessUnitId: '22222222-2222-2222-2222-222222222222',
      businessUnitName: 'Magique Luxury Lounge Ltd',
      officeLocation: 'Oysterbay Promenade, Dar es Salaam',
      authorizedModules: [
        AppModule.systemHub,
        AppModule.barInventory,
        AppModule.settings,
      ],
    ),
    // 7. Magique Lounge: Waiter / Floor Staff
    UserRole.waiterFloorStaff: const RolePersona(
      role: UserRole.waiterFloorStaff,
      title: 'Waiter / Floor Staff',
      name: 'Amina Bakari',
      initials: 'AB',
      email: 'amina@magicalnetwork.co.tz',
      department: 'Floor Service',
      scope: UserScope.businessUnit,
      businessUnitId: '22222222-2222-2222-2222-222222222222',
      businessUnitName: 'Magique Luxury Lounge Ltd',
      officeLocation: 'Oysterbay Promenade, Dar es Salaam',
      authorizedModules: [
        AppModule.systemHub,
        AppModule.barInventory,
        AppModule.settings,
      ],
    ),
    // 8. Magique Lounge: Front Bar Bartender
    UserRole.frontBarBartender: const RolePersona(
      role: UserRole.frontBarBartender,
      title: 'Front Bar Bartender',
      name: 'Joseph Mallya',
      initials: 'JM',
      email: 'joseph@magicalnetwork.co.tz',
      department: 'Bar Dispensing',
      scope: UserScope.businessUnit,
      businessUnitId: '22222222-2222-2222-2222-222222222222',
      businessUnitName: 'Magique Luxury Lounge Ltd',
      officeLocation: 'Oysterbay Promenade, Dar es Salaam',
      authorizedModules: [AppModule.systemHub],
    ),
    // 9. Group Finance: Accountant / Billing (Global)
    UserRole.accountantBilling: const RolePersona(
      role: UserRole.accountantBilling,
      title: 'Accountant / Billing',
      name: 'Neema Joseph',
      initials: 'NJ',
      email: 'neema@magicalnetwork.co.tz',
      department: 'Finance',
      scope: UserScope.global,
      businessUnitName: 'Magique Group Holding',
      officeLocation: 'Group HQ, Masaki',
      authorizedModules: [
        AppModule.systemHub,
        AppModule.invoiceManagement,
        AppModule.financeAccounting,
        AppModule.settings,
      ],
    ),
    // 10. Audit & Compliance: Inventory Auditor (Global)
    UserRole.inventoryAuditor: const RolePersona(
      role: UserRole.inventoryAuditor,
      title: 'Inventory Auditor',
      name: 'Emmanuel Kato',
      initials: 'EK',
      email: 'emmanuel@magicalnetwork.co.tz',
      department: 'Audit & Compliance',
      scope: UserScope.global,
      businessUnitName: 'Magique Group Holding',
      officeLocation: 'Group HQ, Masaki',
      authorizedModules: [
        AppModule.systemHub,
        AppModule.barInventory,
        AppModule.financeAccounting,
        AppModule.auditLogs,
        AppModule.settings,
      ],
    ),
    // 11. System Administrator (Global)
    UserRole.systemAdministrator: const RolePersona(
      role: UserRole.systemAdministrator,
      title: 'System Administrator',
      name: 'Linda Joseph',
      initials: 'LJ',
      email: 'linda@magicalnetwork.co.tz',
      department: 'IT & Security',
      scope: UserScope.global,
      businessUnitName: 'Magique Group Holding',
      officeLocation: 'Group HQ, Masaki',
      authorizedModules: [
        AppModule.systemHub,
        AppModule.financeAccounting,
        AppModule.auditLogs,
        AppModule.usersAccess,
        AppModule.settings,
      ],
    ),
    // 12. Magique Lounge: Bar Cashier
    UserRole.barCashier: const RolePersona(
      role: UserRole.barCashier,
      title: 'Bar Cashier',
      name: 'Grace Bar Cashier',
      initials: 'GC',
      email: 'cashier@magicalnetwork.co.tz',
      department: 'Cashier',
      scope: UserScope.businessUnit,
      businessUnitId: '22222222-2222-2222-2222-222222222222',
      businessUnitName: 'Magique Luxury Lounge Ltd',
      officeLocation: 'Oysterbay Promenade, Dar es Salaam',
      authorizedModules: [
        AppModule.systemHub,
        AppModule.barInventory,
        AppModule.settings,
      ],
    ),
    // 13. Magique Lounge: Kitchen Chef / Cooker
    UserRole.kitchenChef: const RolePersona(
      role: UserRole.kitchenChef,
      title: 'Kitchen Chef / Jikoni',
      name: 'Juma Jikoni',
      initials: 'JJ',
      email: 'kitchen@magicalnetwork.co.tz',
      department: 'Kitchen',
      scope: UserScope.businessUnit,
      businessUnitId: '22222222-2222-2222-2222-222222222222',
      businessUnitName: 'Magique Luxury Lounge Ltd',
      officeLocation: 'Oysterbay Promenade, Dar es Salaam',
      authorizedModules: [
        AppModule.systemHub,
        AppModule.barInventory,
        AppModule.settings,
      ],
    ),
    // 14. Magique Lounge: Bar Supervisor
    UserRole.barSupervisor: const RolePersona(
      role: UserRole.barSupervisor,
      title: 'Bar Supervisor',
      name: 'Hassan Supervisor',
      initials: 'HS',
      email: 'supervisor@magicalnetwork.co.tz',
      department: 'Bar Floor',
      scope: UserScope.businessUnit,
      businessUnitId: '22222222-2222-2222-2222-222222222222',
      businessUnitName: 'Magique Luxury Lounge Ltd',
      officeLocation: 'Oysterbay Promenade, Dar es Salaam',
      authorizedModules: [
        AppModule.systemHub,
        AppModule.barInventory,
        AppModule.settings,
      ],
    ),
    UserRole.executiveOwner: const RolePersona(
      role: UserRole.executiveOwner,
      title: 'Executive Owner',
      name: 'Executive Owner',
      initials: 'EO',
      email: '',
      department: 'Executive Governance',
      scope: UserScope.global,
      businessUnitName: 'Magique Group Holding',
      officeLocation: 'Group HQ',
      authorizedModules: [
        AppModule.systemHub,
        AppModule.executiveDashboard,
        AppModule.assetManagement,
        AppModule.barInventory,
        AppModule.invoiceManagement,
        AppModule.financeAccounting,
        AppModule.auditLogs,
      ],
    ),
    UserRole.directorOfOperations: const RolePersona(
      role: UserRole.directorOfOperations,
      title: 'Director of Operations',
      name: 'Operations Director',
      initials: 'OD',
      email: '',
      department: 'Operations Management',
      scope: UserScope.businessUnit,
      businessUnitId: '22222222-2222-2222-2222-222222222222',
      businessUnitName: 'Magique Luxury Lounge Ltd',
      officeLocation: 'Oysterbay Promenade, Dar es Salaam',
      authorizedModules: [
        AppModule.systemHub,
        AppModule.executiveDashboard,
        AppModule.assetManagement,
        AppModule.barInventory,
        AppModule.financeAccounting,
        AppModule.auditLogs,
        AppModule.usersAccess,
        AppModule.settings,
      ],
    ),
    UserRole.groupBarManager: const RolePersona(
      role: UserRole.groupBarManager,
      title: 'Group Bar Manager',
      name: 'Group Bar Manager',
      initials: 'GM',
      email: '',
      department: 'Bar Operations',
      scope: UserScope.businessUnit,
      businessUnitId: '22222222-2222-2222-2222-222222222222',
      businessUnitName: 'Magique Luxury Lounge Ltd',
      officeLocation: 'Oysterbay Promenade, Dar es Salaam',
      authorizedModules: [
        AppModule.systemHub,
        AppModule.executiveDashboard,
        AppModule.barInventory,
        AppModule.financeAccounting,
        AppModule.auditLogs,
        AppModule.settings,
      ],
    ),
  };

  RolePersona? _customPersona;
  RolePersona get currentPersona => _customPersona ?? personas[_currentRole]!;

  List<String> _assignedRoleNames = const [];
  List<String> get assignedRoles => List.unmodifiable(_assignedRoleNames);
  bool get hasMultipleRoles => _assignedRoleNames.length > 1;

  static String formatRoleLabel(String raw) => _formatRoleTitle(raw);

  void switchActiveRole(String roleName) {
    final normalized = roleName.trim();
    if (normalized.isEmpty) return;
    final lower = normalized.toLowerCase().replaceAll(RegExp(r'[\s_\-/]'), '');
    final mapped = UserRole.values.firstWhere(
      (r) => r.name.toLowerCase() == lower,
      orElse: () => lower == 'managingdirectorowner' ? UserRole.managingDirector : _currentRole,
    );
    _currentRole = mapped;
    final prev = currentPersona;
    final nextModules = personas[mapped]?.authorizedModules ?? prev.authorizedModules;
    _customPersona = RolePersona(
      role: mapped,
      title: _formatRoleTitle(normalized),
      name: prev.name,
      initials: prev.initials,
      email: prev.email,
      department: prev.department,
      authorizedModules: nextModules,
      accountStatus: prev.accountStatus,
      scope: prev.scope,
      businessUnitId: prev.businessUnitId,
      additionalBusinessUnitIds: prev.additionalBusinessUnitIds,
      businessUnitName: prev.businessUnitName,
      officeLocation: prev.officeLocation,
    );
    if (nextModules.contains(AppModule.barInventory) &&
        const [
          UserRole.mainStoreManager,
          UserRole.barCashier,
          UserRole.frontBarBartender,
          UserRole.kitchenChef,
          UserRole.waiterFloorStaff,
        ].contains(mapped)) {
      _activeModule = AppModule.barInventory;
      _subScreenIndex = mapped == UserRole.mainStoreManager
          ? 3
          : mapped == UserRole.barCashier
              ? 1
              : const [UserRole.frontBarBartender, UserRole.kitchenChef].contains(mapped)
                  ? 2
                  : 0;
    } else if (!nextModules.contains(_activeModule)) {
      _activeModule = nextModules.isNotEmpty ? nextModules.first : AppModule.systemHub;
    }
    notifyListeners();
  }

  bool hasCapability(UserCapability cap) => currentPersona.hasCapability(cap);

  void loginWithUserData(Map<String, dynamic> userData) {
    _isLoggedIn = true;
    _currentUserId = userData['id']?.toString();

    // Map backend UserRole enum (0 = ManagingDirector, 1 = EmployeeRequester, etc.)
    final rawRole = userData['role'];
    UserRole mappedRole = UserRole.employeeRequester;
    if (rawRole is int && rawRole >= 0 && rawRole < UserRole.values.length) {
      mappedRole = UserRole.values[rawRole];
    } else if (rawRole is String) {
      mappedRole = UserRole.values.firstWhere(
        (r) => r.name.toLowerCase() == rawRole.toLowerCase(),
        orElse: () => UserRole.employeeRequester,
      );
    }

    final backendRoleName = (userData['roleName'] ?? userData['roleTitle'] ?? userData['role'])
        .toString()
        .toLowerCase()
        .replaceAll(RegExp(r'[\s_\-/]'), '');
    final roleByName = UserRole.values.where((r) => r.name.toLowerCase() == backendRoleName).firstOrNull;
    if (roleByName != null) {
      mappedRole = roleByName;
    } else if (backendRoleName == 'managingdirectorowner') {
      mappedRole = UserRole.managingDirector;
    }

    // Map backend AccountStatus (0 = PendingActivation, 1 = Active, 2 = Locked, 3 = Rejected, 4 = Deactivated)
    final rawStatus = userData['accountStatus'];
    AccountStatus mappedStatus = AccountStatus.active;
    if (rawStatus is int && rawStatus >= 0 && rawStatus < AccountStatus.values.length) {
      mappedStatus = AccountStatus.values[rawStatus];
    } else if (rawStatus is String) {
      mappedStatus = AccountStatus.values.firstWhere(
        (s) => s.name.toLowerCase() == rawStatus.toLowerCase(),
        orElse: () => AccountStatus.active,
      );
    }

    // Map authorized modules
    final List<AppModule> authModules = [];
    if (userData['authorizedModules'] is List) {
      for (final m in userData['authorizedModules']) {
        if (m is int && m >= 0 && m < AppModule.values.length) {
          authModules.add(AppModule.values[m]);
        } else if (m is String) {
          final found = AppModule.values.firstWhere(
            (mod) => mod.name.toLowerCase() == m.toLowerCase(),
            orElse: () => AppModule.systemHub,
          );
          authModules.add(found);
        }
      }
    }

    // Set custom persona for this authenticated session
    _currentRole = mappedRole;
    final rawRoleTitle = (userData['roleTitle'] ?? userData['role'] ?? mappedRole.name).toString();
    final roleSet = <String>{};
    final primaryRoleStr = (userData['roleName'] ?? userData['role'] ?? mappedRole.name).toString().trim();
    if (primaryRoleStr.isNotEmpty && int.tryParse(primaryRoleStr) == null) {
      roleSet.add(primaryRoleStr);
    } else {
      roleSet.add(mappedRole.name);
    }
    for (final key in const ['allRoles', 'secondaryRoles']) {
      final list = userData[key];
      if (list is List) {
        for (final r in list) {
          final s = r.toString().trim();
          if (s.isNotEmpty) roleSet.add(s);
        }
      }
    }
    _assignedRoleNames = roleSet.toList();
    final extraBuIds = (userData['additionalBusinessUnitIds'] is List)
        ? (userData['additionalBusinessUnitIds'] as List)
            .map((e) => e.toString())
            .where((e) => e.trim().isNotEmpty)
            .toList()
        : const <String>[];
    final primaryBuId = userData['businessUnitId']?.toString();
    _customPersona = RolePersona(
      role: mappedRole,
      title: _formatRoleTitle(rawRoleTitle),
      name: userData['fullName'] ?? 'Enterprise User',
      initials: userData['initials'] ?? 'EU',
      email: userData['email'] ?? '',
      department: userData['department'] ?? 'General',
      authorizedModules: authModules.isNotEmpty ? authModules : (personas[mappedRole]?.authorizedModules ?? const [AppModule.systemHub]),
      accountStatus: mappedStatus,
      scope: (userData['scope'] == 0 || userData['scope'] == 'Global') ? UserScope.global : UserScope.businessUnit,
      businessUnitId: primaryBuId,
      additionalBusinessUnitIds: extraBuIds,
      businessUnitName: userData['businessUnitName'] ?? 'Magique Group Holding',
      officeLocation: userData['officeLocation'] ?? 'Masaki Creative Hub',
    );

    // Enforce company scope immediately upon login:
    // Global/Owner users default to All Companies (null); BusinessUnit staff lock to their primary company.
    if (_customPersona!.canViewAllBusinessUnits) {
      _selectedBusinessUnitId = null;
    } else if (_customPersona!.allowedBusinessUnitIds.isNotEmpty) {
      _selectedBusinessUnitId = _customPersona!.allowedBusinessUnitIds.first;
    }

    // Post-login PIN setup: prompt active staff who haven't set a PIN yet (or need PIN rotation)
    _hasPin = userData['hasPin'] != false;
    _requiresPinSetup = mappedStatus == AccountStatus.active &&
        (!_hasPin || userData['pinResetDue'] == true);
    _requiresPasswordChange = mappedStatus == AccountStatus.active &&
        (userData['mustChangePassword'] == true);

    // If active module is not in authorized list, select first available
    if (ApiService.hasActiveSession && _customPersona!.authorizedModules.contains(AppModule.barInventory) &&
        const [UserRole.mainStoreManager, UserRole.barCashier, UserRole.frontBarBartender,
          UserRole.kitchenChef, UserRole.waiterFloorStaff].contains(mappedRole)) {
      _activeModule = AppModule.barInventory;
      _subScreenIndex = mappedRole == UserRole.mainStoreManager ? 3 :
          mappedRole == UserRole.barCashier ? 1 :
          const [UserRole.frontBarBartender, UserRole.kitchenChef].contains(mappedRole) ? 2 : 0;
    }
    if (!_customPersona!.authorizedModules.contains(_activeModule)) {
      _activeModule = _customPersona!.authorizedModules.isNotEmpty
          ? _customPersona!.authorizedModules.first
          : AppModule.systemHub;
    }

    notifyListeners();

    // Hydrate live PostgreSQL records + open Phase 2 SSE live notification stream
    if (mappedStatus == AccountStatus.active && ApiService.hasActiveSession) {
      if (isPosMode) {
        unawaited(_syncPosStaffIfStale());
      } else {
        unawaited(syncAllLiveDataFromApi());
      }
      startRealtimeNotificationStream();
    }
  }

  Future<void> _syncPosStaffIfStale() async {
    if (!ApiService.hasActiveSession || _isSyncingPosStaff) return;
    final stale = _lastPosStaffSyncAt == null ||
        DateTime.now().difference(_lastPosStaffSyncAt!) >= const Duration(minutes: 10);
    if (!stale && employees.isNotEmpty) return;
    _isSyncingPosStaff = true;
    try {
      final liveUsers = await ApiService.fetchUsers();
      if (liveUsers != null) {
        _applyLiveUsers(liveUsers);
        unawaited(LocalFirstStorageService.saveList(LocalFirstStorageService.keyEmployees, liveUsers));
      }
      if (_businessUnits.isEmpty) {
        final liveBus = await ApiService.fetchBusinessUnits();
        if (liveBus != null) {
          _businessUnits
            ..clear()
            ..addAll(liveBus.map((b) => BusinessUnit(
                  id: (b['id'] ?? '').toString(),
                  code: (b['code'] ?? '').toString(),
                  name: (b['name'] ?? '').toString(),
                  category: (b['category'] ?? 'Corporate').toString(),
                  businessType: (b['businessType'] ?? 'Enterprise').toString(),
                  officeLocation: (b['officeLocation'] ?? '').toString(),
                  tinNumber: (b['taxIdentificationNumber'] ?? b['tinNumber'])?.toString(),
                  vrnNumber: b['vrnNumber']?.toString(),
                  currency: (b['currency'] ?? 'TZS').toString(),
                  isActive: b['isActive'] != false,
                  totalAssetsCount: (b['totalAssetsCount'] as num?)?.toInt() ?? 0,
                  totalAssetValueTzs: (b['totalAssetValueTzs'] as num?)?.toDouble() ?? 0.0,
                  enabledModules: (b['enabledModules'] as List<dynamic>?)?.map((e) => e.toString()).toList() ??
                      const ['BarInventory'],
                  departments: (b['departments'] as List<dynamic>?)?.map((e) => e.toString()).toList() ??
                      const [],
                )));
          unawaited(LocalFirstStorageService.saveList(LocalFirstStorageService.keyBusinessUnits, liveBus));
        }
      }
      _lastPosStaffSyncAt = DateTime.now();
      notifyListeners();
    } finally {
      _isSyncingPosStaff = false;
    }
  }

  static String _formatRoleTitle(String raw) {
    switch (raw.trim()) {
      case 'ManagingDirector':
        return 'Managing Director / Owner';
      case 'EmployeeRequester':
        return 'Employee / Requester';
      case 'DepartmentHead':
        return 'Department Head';
      case 'AssetStoreKeeper':
        return 'Asset Store Keeper';
      case 'MainStoreManager':
        return 'Main Store Manager';
      case 'BarOperationsManager':
        return 'Bar Operations Manager';
      case 'WaiterFloorStaff':
        return 'Waiter / Floor Staff';
      case 'FrontBarBartender':
        return 'Front Bar Bartender';
      case 'AccountantBilling':
        return 'Accountant / Billing';
      case 'InventoryAuditor':
        return 'Inventory Auditor';
      case 'SystemAdministrator':
        return 'System Administrator';
      case 'ExecutiveOwner':
        return 'Executive Owner';
      case 'DirectorOfOperations':
        return 'Director of Operations';
      case 'GroupBarManager':
        return 'Group Bar Manager';
      default:
        return raw.isEmpty ? 'Staff' : raw;
    }
  }

  static String _formatAssetStatus(String raw) {
    final normalized = raw.trim().toLowerCase();
    switch (normalized) {
      case '0':
      case 'available':
        return 'Available';
      case '1':
      case 'inuse':
      case 'in use':
        return 'In Use';
      case '2':
      case 'onlocation':
      case 'on location (gig)':
        return 'On Location (Gig)';
      case '3':
      case 'personalcustody':
      case 'personal custody':
        return 'Personal Custody';
      case '4':
      case 'damaged':
        return 'Damaged';
      case '5':
      case 'inrepair':
      case 'atworkshoprepair':
      case 'at_workshop_repair':
      case 'workshoprepair':
      case 'workshop repair':
        return 'Workshop Repair';
      case '6':
      case 'maintenance':
        return 'Maintenance';
      case '7':
      case 'retired':
        return 'Retired';
      default:
        return raw.isEmpty ? 'Available' : raw;
    }
  }

  String _formatRequestStatus(String raw) {
    switch (raw.toLowerCase()) {
      case '0':
      case 'pending':
        return 'Pending';
      case '1':
      case 'approved':
        return 'Approved';
      case '2':
      case 'rejected':
        return 'Rejected';
      case '3':
      case 'checkedout':
        return 'Checked Out';
      case '4':
      case 'returned':
        return 'Returned';
      default:
        return raw.isEmpty ? 'Pending' : raw;
    }
  }

  /// Hydrates Business Units, Staff/Holding Queue, Security Audit Trail, Assets, and Bar Products
  /// directly from the live backend API (PostgreSQL), replacing static fallback arrays.
  Future<void> syncAllLiveDataFromApi() async {
    if (!ApiService.hasActiveSession || _isSyncingLiveData) return;

    _isSyncingLiveData = true;
    notifyListeners();

    try {
      final results = posMode
          ? await Future.wait<List<Map<String, dynamic>>?>([
              ApiService.fetchBusinessUnits(),
              ApiService.fetchUsers(),
              Future.value(null),
              Future.value(null),
              ApiService.fetchBarProducts(),
              Future.value(null),
              Future.value(null),
            ])
          : await Future.wait<List<Map<String, dynamic>>?>([
              ApiService.fetchBusinessUnits(),
              ApiService.fetchUsers(),
              ApiService.fetchAuditLogs(limit: 100),
              ApiService.fetchAssets(),
              ApiService.fetchBarProducts(),
              ApiService.fetchAssetRequests(),
              ApiService.fetchInvoices(),
            ]);

      final liveBusinessUnits = results[0];
      final liveUsers = results[1];
      final liveAuditLogs = results[2];
      final liveAssets = results[3];
      final liveBarProducts = results[4];
      final liveAssetRequests = results[5];
      final liveInvoices = results[6];

      if (liveBusinessUnits != null) {
        final existingById = {for (final b in _businessUnits) b.id: b};
        _businessUnits
          ..clear()
          ..addAll(liveBusinessUnits.map((b) {
            final id = (b['id'] ?? '').toString();
            final prev = existingById[id];
            return BusinessUnit(
              id: id,
              code: (b['code'] ?? '').toString(),
              name: (b['name'] ?? '').toString(),
              category: (b['category'] ?? prev?.category ?? 'Corporate').toString(),
              businessType: (b['businessType'] ?? 'Enterprise').toString(),
              officeLocation: (b['officeLocation'] ?? '').toString(),
              tinNumber: (b['taxIdentificationNumber'] ?? b['tinNumber'] ?? prev?.tinNumber)?.toString(),
              vrnNumber: (b['vrnNumber'] ?? prev?.vrnNumber)?.toString(),
              currency: (b['currency'] ?? 'TZS').toString(),
              isActive: b['isActive'] != false,
              totalAssetsCount: (b['totalAssetsCount'] as num?)?.toInt() ?? 0,
              totalAssetValueTzs: (b['totalAssetValueTzs'] as num?)?.toDouble() ?? 0.0,
              enabledModules: (b['enabledModules'] as List<dynamic>?)?.map((e) => e.toString()).toList() ??
                  prev?.enabledModules ??
                  const ['FinanceAccounting', 'AssetManagement', 'InvoiceManagement', 'UsersAccess', 'AuditLogs', 'Settings'],
              departments: (b['departments'] as List<dynamic>?)?.map((e) => e.toString()).toList() ??
                  prev?.departments ??
                  const [],
            );
          }));
      }

      if (liveUsers != null) {
        _applyLiveUsers(liveUsers);
      }

      if (liveAuditLogs != null) {
        securityAuditLogs
          ..clear()
          ..addAll(liveAuditLogs.map((log) {
            return SecurityAuditEntry(
              id: (log['id'] ?? '').toString(),
              timestamp: DateTime.tryParse((log['timestamp'] ?? '').toString()) ?? DateTime.now(),
              actorName: (log['actorName'] ?? 'System').toString(),
              actorEmployeeCode: (log['actorEmployeeCode'] ?? 'SYS').toString(),
              action: (log['action'] ?? 'EVENT').toString(),
              category: (log['category'] ?? 'SECURITY').toString(),
              resource: (log['resource'] ?? '').toString(),
              resourceId: log['resourceId']?.toString(),
              businessUnitName: (log['businessUnitName'] ?? 'Group HQ').toString(),
              ipAddress: (log['ipAddress'] ?? '127.0.0.1').toString(),
              isSuccess: log['isSuccess'] != false,
              failureReason: log['failureReason']?.toString(),
            );
          }));
      }

      if (liveAssets != null) {
        assets
          ..clear()
          ..addAll(liveAssets.map(_assetFromJson));
      }

      if (liveBarProducts != null) {
        barProducts
          ..clear()
          ..addAll(liveBarProducts.map((p) {
            final unitType = (p['unitType'] ?? 'Bottle').toString();
            final volumeMl = (p['volumeMl'] as num?)?.toInt() ?? 0;
            final unitLabel = volumeMl > 0 ? '$unitType (${volumeMl}ml)' : unitType;
            return BarProduct(
              id: (p['id'] ?? '').toString(),
              name: (p['name'] ?? '').toString(),
              category: (p['category'] ?? 'Beverage').toString(),
              unit: unitLabel,
              priceTzs: (p['priceTzs'] as num?)?.toDouble() ?? 0.0,
              mainStoreUnits: (p['mainStoreUnits'] as num?)?.toInt() ?? 0,
              frontBarUnits: (p['frontBarUnits'] as num?)?.toInt() ?? 0,
              minReorderPoint: (p['minReorderPoint'] as num?)?.toInt() ?? 12,
            );
          }));
      }

      if (liveAssetRequests != null) {
        if (liveAssetRequests.isEmpty) {
          assetRequests.clear();
          _locallyApprovedRequestIds.clear();
          _locallyRejectedRequestIds.clear();
          _locallyCheckedOutRequestIds.clear();
          _locallyReturnedRequestIds.clear();
          unawaited(_persistRequisitionStatuses());
        } else {
          // Collect any local requests that were created locally and are not yet on the backend
          final remoteCodes = liveAssetRequests
              .map((r) => (r['requestCode'] ?? '').toString())
              .where((c) => c.isNotEmpty)
              .toSet();
          final remoteIds = liveAssetRequests
              .map((r) => (r['id'] ?? '').toString())
              .where((id) => id.isNotEmpty)
              .toSet();

          final preservedLocal = assetRequests.where((r) {
            return !remoteCodes.contains(r.requestCode) && !remoteIds.contains(r.id);
          }).toList();

          final mappedRemote = liveAssetRequests.map((r) {
            final id = (r['id'] ?? '').toString();
            final requestCode = (r['requestCode'] ?? 'AR-2026-000').toString();
            final rawStatus = (r['statusName'] ?? r['status'] ?? 'Pending').toString();
            final assetValue = (r['assetValueTzs'] as num?)?.toDouble() ?? 0.0;

            // Reconcile with local sticky statuses (Returned > Checked Out > Approved/Rejected)
            String resolvedStatus = _formatRequestStatus(rawStatus);
            if (_locallyReturnedRequestIds.contains(id) || _locallyReturnedRequestIds.contains(requestCode)) {
              resolvedStatus = 'Returned';
            } else if (_locallyCheckedOutRequestIds.contains(id) || _locallyCheckedOutRequestIds.contains(requestCode)) {
              resolvedStatus = 'Checked Out';
            } else if (resolvedStatus.toLowerCase() == 'pending') {
              if (_locallyApprovedRequestIds.contains(id) || _locallyApprovedRequestIds.contains(requestCode)) {
                resolvedStatus = 'Approved';
              } else if (_locallyRejectedRequestIds.contains(id) || _locallyRejectedRequestIds.contains(requestCode)) {
                resolvedStatus = 'Rejected';
              }
            }

            return AssetRequest(
              id: id,
              requestCode: requestCode,
              assetId: (r['assetId'] ?? '').toString(),
              businessUnitId: (r['businessUnitId'] ?? '').toString(),
              businessUnitName: (r['businessUnitName'] ?? '').toString(),
              officeLocation: (r['officeLocation'] ?? '').toString(),
              requesterName: (r['requesterName'] ?? '').toString(),
              requesterInitials: (r['requesterInitials'] ?? 'ST').toString(),
              department: (r['department'] ?? 'General').toString(),
              assetName: (r['assetName'] ?? '').toString(),
              dates: (r['dateRangeText'] ?? '').toString(),
              startDate: DateTime.tryParse((r['startDate'] ?? '').toString()),
              endDate: DateTime.tryParse((r['endDate'] ?? '').toString()),
              businessPurpose: (r['businessPurpose'] ?? '').toString(),
              assetValue: assetValue,
              valueTier: (r['valueTier'] ?? 'Medium value').toString(),
              status: resolvedStatus,
            );
          }).toList();

          assetRequests
            ..clear()
            ..addAll(preservedLocal)
            ..addAll(mappedRemote);
        }
      }

      if (liveInvoices != null) {
        invoices
          ..clear()
          ..addAll(liveInvoices.map((inv) {
            final rawStatus = (inv['status'] ?? 'Pending').toString();
            final grandTotal = (inv['grandTotal'] as num?)?.toDouble() ?? 0.0;
            final subtotal = (inv['subtotal'] as num?)?.toDouble() ?? grandTotal;
            final vat = (inv['vatAmount'] as num?)?.toDouble() ?? (grandTotal - subtotal);
            return InvoiceRecord(
              id: (inv['id'] ?? '').toString(),
              invoiceNumber: (inv['invoiceNumber'] ?? 'INV-000').toString(),
              clientName: (inv['clientDisplayName'] ?? inv['clientName'] ?? 'Client').toString(),
              issueDate: (inv['issueDate'] ?? '').toString().split('T').first,
              dueDate: (inv['dueDate'] ?? '').toString().split('T').first,
              subtotal: subtotal,
              vat: vat,
              totalAmount: grandTotal,
              status: rawStatus,
              items: const [],
            );
          }));
      }

      _hasSyncedLiveData = true;
      _lastSyncedAt = DateTime.now();

      // Persist to local disk cache for instant offline retrieval
      if (liveBusinessUnits != null) {
        unawaited(LocalFirstStorageService.saveList(LocalFirstStorageService.keyBusinessUnits, liveBusinessUnits));
      }
      if (liveUsers != null) {
        unawaited(LocalFirstStorageService.saveList(LocalFirstStorageService.keyEmployees, liveUsers));
      }
      if (liveAssets != null) {
        unawaited(LocalFirstStorageService.saveList(LocalFirstStorageService.keyAssets, liveAssets));
      }
      if (liveBarProducts != null) {
        unawaited(LocalFirstStorageService.saveList(LocalFirstStorageService.keyBarProducts, liveBarProducts));
      }
      if (liveAssetRequests != null) {
        unawaited(LocalFirstStorageService.saveList(LocalFirstStorageService.keyAssetRequests, liveAssetRequests));
      }
      if (liveInvoices != null) {
        unawaited(LocalFirstStorageService.saveList(LocalFirstStorageService.keyInvoices, liveInvoices));
      }
      unawaited(LocalFirstStorageService.saveLastSyncTime(_lastSyncedAt!));

      // Flush and sync any pending offline outbox mutations to backend PostgreSQL
      unawaited(OfflineSyncQueue().processSyncQueue());
    } finally {
      _isSyncingLiveData = false;
      notifyListeners();
    }

    await syncNotificationsFromApi();
  }

  void _applyLiveUsers(List<Map<String, dynamic>> liveUsers) {
    employees
      ..clear()
      ..addAll(liveUsers.map((u) {
        final rawStatus = (u['accountStatusName'] ?? u['accountStatus'] ?? 'Active').toString();
        final statusLower = rawStatus.toLowerCase();
        final isLocked = u['isLocked'] == true || statusLower == 'locked' || rawStatus == '2';

        final String statusStr;
        final AccountStatus acctStatus;
        if (isLocked) {
          statusStr = 'Locked';
          acctStatus = AccountStatus.locked;
        } else if (statusLower.contains('pending') || rawStatus == '0') {
          statusStr = 'PendingActivation';
          acctStatus = AccountStatus.pendingActivation;
        } else if (statusLower.contains('reject') || rawStatus == '3') {
          statusStr = 'Rejected';
          acctStatus = AccountStatus.rejected;
        } else if (statusLower.contains('deactivat') || rawStatus == '4') {
          statusStr = 'Deactivated';
          acctStatus = AccountStatus.deactivated;
        } else {
          statusStr = 'Active';
          acctStatus = AccountStatus.active;
        }

        final rawScope = (u['scopeName'] ?? u['scope'] ?? 'BusinessUnit').toString();
        final scope = (rawScope.toLowerCase() == 'global' || rawScope == '0')
            ? UserScope.global
            : UserScope.businessUnit;

        final rawRoleTitle = (u['roleTitle'] ?? u['role'] ?? 'Staff').toString();
        final displayRole = statusStr == 'PendingActivation'
            ? 'Staff Applicant'
            : _formatRoleTitle(rawRoleTitle);
        final rawSec = u['secondaryRoles'] is List
            ? (u['secondaryRoles'] as List).map((e) => e.toString()).toList()
            : const <String>[];

        return EmployeeAccount(
          id: (u['id'] ?? '').toString(),
          code: (u['employeeCode'] ?? 'REG-PENDING').toString(),
          name: (u['fullName'] ?? 'Staff').toString(),
          roleTitle: displayRole,
          secondaryRoles: rawSec,
          department: (u['department'] ?? 'Unassigned').toString(),
          lastLogin: u['lastLoginAt'] != null
              ? u['lastLoginAt'].toString().split('.').first.replaceFirst('T', ' ')
              : (statusStr == 'PendingActivation' ? 'Never (Provisional Registration)' : 'Never'),
          status: statusStr,
          pinResetDue: u['pinResetDue'] == true,
          hasPendingInitialCredentials: u['hasPendingInitialCredentials'] == true,
          scope: scope,
          accountStatus: acctStatus,
          businessUnitId: u['businessUnitId']?.toString(),
          businessUnitName: u['businessUnitName']?.toString(),
          officeLocation: u['officeLocation']?.toString(),
        );
      }));
  }

  /// Refresh the staff cache using the current authenticated session.
  Future<int?> downloadPosStaffConfiguration({String? managerPin, void Function(double progress)? onProgress}) async {
    if (!ApiService.hasActiveSession) return null;
    final unit = _posBusinessUnitId?.trim().isNotEmpty == true
        ? _posBusinessUnitId
        : (currentPersona.businessUnitId ?? selectedBusinessUnitId);
    if (unit == null || unit.trim().isEmpty) return null;
    if (!_posTerminalProvisioned || _posBusinessUnitId != unit) {
      final registration = await ApiService.registerPosTerminal(businessUnitId: unit);
      final data = registration['data'];
      if (registration['success'] != true || data is! Map ||
          data['terminalCode']?.toString().isNotEmpty != true) {
        return null;
      }
      await provisionPosTerminal(
        terminalCode: data['terminalCode'].toString(),
        businessUnitId: unit,
      );
    }
    onProgress?.call(0.15);
    if (managerPin != null && managerPin.isNotEmpty) {
      final till = BarOfflineTill.instance;
      till.floorCode = _posTerminalCode;
      till.floorUnit = unit;
      onProgress?.call(0.35);
      final prepared = await till.prepareOffline(unit, managerPin);
      onProgress?.call(0.9);
      final roster = (prepared['roster'] as List).cast<Map<String, dynamic>>();
      await cachePreparedPosStaff(roster);
      onProgress?.call(1);
      return roster.length;
    }
    final users = await ApiService.fetchUsers();
    if (users == null) return null;
    onProgress?.call(0.35);
    _applyLiveUsers(users);
    await LocalFirstStorageService.saveList(LocalFirstStorageService.keyEmployees, users);
    notifyListeners();
    onProgress?.call(1);
    return users.length;
  }

  int _posBackgroundOperations = 0;
  bool get posHasBackgroundOperation => _posBackgroundOperations > 0;
  void beginPosBackgroundOperation() => _posBackgroundOperations++;
  void endPosBackgroundOperation() {
    if (_posBackgroundOperations > 0) _posBackgroundOperations--;
  }

  bool _isRefreshingAssets = false;
  bool get isRefreshingAssets => _isRefreshingAssets;

  /// Lightweight on-demand asset catalog hydration for Sticker Studio / Dispatch
  /// when `/api/v1/assets` hasn't finished or timed out during bulk startup sync.
  Future<void> refreshAssetsFromApi() async {
    if (!ApiService.hasActiveSession || _isRefreshingAssets || _isSyncingLiveData) return;
    _isRefreshingAssets = true;
    notifyListeners();
    try {
      final liveAssets = await ApiService.fetchAssets();
      if (liveAssets != null) {
        assets
          ..clear()
          ..addAll(liveAssets.map(_assetFromJson));
      }
    } catch (_) {
      // Preserve existing state gracefully on network failure
    } finally {
      _isRefreshingAssets = false;
      notifyListeners();
    }
  }

  /// Local-First Restoration: Loads persisted disk cache from SharedPreferences
  /// so that the user immediately has full data access in 0ms, even when completely offline.
  Future<void> restoreFromLocalDiskCache() async {
    try {
      final cachedBu = await LocalFirstStorageService.loadList(LocalFirstStorageService.keyBusinessUnits);
      if (cachedBu != null && cachedBu.isNotEmpty) {
        final existingById = {for (final b in _businessUnits) b.id: b};
        _businessUnits
          ..clear()
          ..addAll(cachedBu.map((b) {
            final id = (b['id'] ?? '').toString();
            final prev = existingById[id];
            return BusinessUnit(
              id: id,
              code: (b['code'] ?? '').toString(),
              name: (b['name'] ?? '').toString(),
              businessType: (b['businessType'] ?? 'Enterprise').toString(),
              officeLocation: (b['officeLocation'] ?? '').toString(),
              tinNumber: (b['taxIdentificationNumber'] ?? b['tinNumber'] ?? prev?.tinNumber)?.toString(),
              vrnNumber: (b['vrnNumber'] ?? prev?.vrnNumber)?.toString(),
              currency: (b['currency'] ?? 'TZS').toString(),
              isActive: b['isActive'] != false,
              totalAssetsCount: (b['totalAssetsCount'] as num?)?.toInt() ?? 0,
              totalAssetValueTzs: (b['totalAssetValueTzs'] as num?)?.toDouble() ?? 0.0,
            );
          }));
      }

      final cachedUsers = await LocalFirstStorageService.loadList(LocalFirstStorageService.keyEmployees);
      if (cachedUsers != null && cachedUsers.isNotEmpty) {
        employees
          ..clear()
          ..addAll(cachedUsers.map((u) {
            final rawStatus = (u['accountStatusName'] ?? u['accountStatus'] ?? 'Active').toString();
            final statusLower = rawStatus.toLowerCase();
            final isLocked = u['isLocked'] == true || statusLower == 'locked' || rawStatus == '2';
            final AccountStatus acctStatus = isLocked ? AccountStatus.locked : AccountStatus.active;
            final rawScope = (u['scopeName'] ?? u['scope'] ?? 'BusinessUnit').toString();
            final scope = (rawScope.toLowerCase() == 'global' || rawScope == '0')
                ? UserScope.global
                : UserScope.businessUnit;

            final rawSec = u['secondaryRoles'] is List
                ? (u['secondaryRoles'] as List).map((e) => e.toString()).toList()
                : const <String>[];

            return EmployeeAccount(
              id: (u['id'] ?? '').toString(),
              code: (u['employeeCode'] ?? u['code'] ?? 'EMP-000').toString(),
              name: (u['fullName'] ?? u['name'] ?? 'Staff Member').toString(),
              email: (u['email'] ?? '').toString(),
              roleTitle: (u['roleName'] ?? u['roleTitle'] ?? 'Staff').toString(),
              secondaryRoles: rawSec,
              department: (u['department'] ?? 'Operations').toString(),
              lastLogin: (u['lastLogin'] ?? 'Offline cached').toString(),
              status: isLocked ? 'Locked' : 'Active',
              accountStatus: acctStatus,
              scope: scope,
              businessUnitId: u['businessUnitId']?.toString(),
              businessUnitName: u['businessUnitName']?.toString(),
              officeLocation: u['officeLocation']?.toString(),
            );
          }));
      }

      final cachedAssets = await LocalFirstStorageService.loadList(LocalFirstStorageService.keyAssets);
      if (cachedAssets != null && cachedAssets.isNotEmpty) {
        assets
          ..clear()
          ..addAll(cachedAssets.map(_assetFromJson));
      }

      final cachedBar = await LocalFirstStorageService.loadList(LocalFirstStorageService.keyBarProducts);
      if (cachedBar != null && cachedBar.isNotEmpty) {
        barProducts
          ..clear()
          ..addAll(cachedBar.map((p) {
            final unitType = (p['unitType'] ?? 'Bottle').toString();
            final volumeMl = (p['volumeMl'] as num?)?.toInt() ?? 0;
            final unitLabel = volumeMl > 0 ? '$unitType (${volumeMl}ml)' : unitType;
            return BarProduct(
              id: (p['id'] ?? '').toString(),
              name: (p['name'] ?? '').toString(),
              category: (p['category'] ?? 'Beverage').toString(),
              unit: unitLabel,
              priceTzs: (p['priceTzs'] as num?)?.toDouble() ?? 0.0,
              mainStoreUnits: (p['mainStoreUnits'] as num?)?.toInt() ?? 0,
              frontBarUnits: (p['frontBarUnits'] as num?)?.toInt() ?? 0,
              minReorderPoint: (p['minReorderPoint'] as num?)?.toInt() ?? 12,
            );
          }));
      }

      final cachedRequests = await LocalFirstStorageService.loadList(LocalFirstStorageService.keyAssetRequests);
      if (cachedRequests != null && cachedRequests.isNotEmpty) {
        assetRequests
          ..clear()
          ..addAll(cachedRequests.map((r) {
            final id = (r['id'] ?? '').toString();
            final requestCode = (r['requestCode'] ?? 'AR-2026-000').toString();
            final rawStatus = (r['statusName'] ?? r['status'] ?? 'Pending').toString();
            final assetValue = (r['assetValueTzs'] as num?)?.toDouble() ?? 0.0;
            final resolvedStatus = _formatRequestStatus(rawStatus);

            return AssetRequest(
              id: id,
              requestCode: requestCode,
              assetId: (r['assetId'] ?? '').toString(),
              businessUnitId: (r['businessUnitId'] ?? '').toString(),
              businessUnitName: (r['businessUnitName'] ?? '').toString(),
              officeLocation: (r['officeLocation'] ?? '').toString(),
              requesterName: (r['requesterName'] ?? '').toString(),
              requesterInitials: (r['requesterInitials'] ?? 'ST').toString(),
              department: (r['department'] ?? 'General').toString(),
              assetName: (r['assetName'] ?? '').toString(),
              dates: (r['dateRangeText'] ?? '').toString(),
              startDate: DateTime.tryParse((r['startDate'] ?? '').toString()),
              endDate: DateTime.tryParse((r['endDate'] ?? '').toString()),
              businessPurpose: (r['businessPurpose'] ?? '').toString(),
              assetValue: assetValue,
              valueTier: (r['valueTier'] ?? 'Medium value').toString(),
              status: resolvedStatus,
            );
          }));
      }

      final cachedInvoices = await LocalFirstStorageService.loadList(LocalFirstStorageService.keyInvoices);
      if (cachedInvoices != null && cachedInvoices.isNotEmpty) {
        invoices
          ..clear()
          ..addAll(cachedInvoices.map((inv) {
            final rawStatus = (inv['status'] ?? 'Pending').toString();
            final grandTotal = (inv['grandTotal'] as num?)?.toDouble() ?? 0.0;
            final subtotal = (inv['subtotal'] as num?)?.toDouble() ?? grandTotal;
            final vat = (inv['vatAmount'] as num?)?.toDouble() ?? (grandTotal - subtotal);
            return InvoiceRecord(
              id: (inv['id'] ?? '').toString(),
              invoiceNumber: (inv['invoiceNumber'] ?? 'INV-000').toString(),
              clientName: (inv['clientDisplayName'] ?? inv['clientName'] ?? 'Client').toString(),
              issueDate: (inv['issueDate'] ?? '').toString().split('T').first,
              dueDate: (inv['dueDate'] ?? '').toString().split('T').first,
              subtotal: subtotal,
              vat: vat,
              totalAmount: grandTotal,
              status: rawStatus,
              items: const [],
            );
          }));
      }

      notifyListeners();
    } catch (_) {}
  }

  Future<void> syncNotificationsFromApi({int limit = 30}) async {
    if (!ApiService.hasActiveSession) return;
    final feed = await ApiService.fetchNotifications(limit: limit);
    if (feed == null) return;

    final rawItems = (feed['items'] as List<dynamic>? ?? const []);
    _notifications
      ..clear()
      ..addAll(rawItems
          .whereType<Map<String, dynamic>>()
          .map(AppNotification.fromJson));
    _hasLoadedNotificationsFromApi = true;
    notifyListeners();
  }

  void startRealtimeNotificationStream() {
    if (!ApiService.hasActiveSession) return;
    _notificationStream.start(
      onNotification: _handleIncomingRealtimeNotification,
      onConnectionChanged: (connected) {
        if (_isNotificationStreamConnected != connected) {
          _isNotificationStreamConnected = connected;
          notifyListeners();
          onRealtimeConnectionChanged?.call(connected);
        }
      },
    );
  }

  void stopRealtimeNotificationStream() {
    _notificationStream.stop();
    _isNotificationStreamConnected = false;
  }

  void _handleIncomingRealtimeNotification(AppNotification item) {
    final exists = _notifications.any((n) => n.id == item.id);
    if (!exists) {
      _notifications.insert(0, item);
      if (_notifications.length > 100) {
        _notifications.removeRange(100, _notifications.length);
      }
      _hasLoadedNotificationsFromApi = true;
      notifyListeners();
      onRealtimeNotificationReceived?.call(item);

      // Automatically refresh underlying tables when key operational triggers arrive
      if (item.type == 'STAFF_REGISTERED' ||
          item.type == 'ACCOUNT_LOCKED' ||
          item.type == 'ASSET_DAMAGED' ||
          item.type == 'BAR_LOW_STOCK') {
        unawaited(syncAllLiveDataFromApi());
      }
    }
  }

  Future<void> markNotificationRead(String notificationId) async {
    final idx = _notifications.indexWhere((n) => n.id == notificationId);
    if (idx != -1 && !_notifications[idx].isRead) {
      _notifications[idx] = _notifications[idx].copyWith(isRead: true, readAt: DateTime.now());
      notifyListeners();
    }
    if (ApiService.hasActiveSession) {
      await ApiService.markNotificationRead(notificationId);
    }
  }

  Future<void> markAllNotificationsRead() async {
    final now = DateTime.now();
    bool changed = false;
    for (int i = 0; i < _notifications.length; i++) {
      if (!_notifications[i].isRead) {
        _notifications[i] = _notifications[i].copyWith(isRead: true, readAt: now);
        changed = true;
      }
    }
    if (changed) notifyListeners();
    if (ApiService.hasActiveSession) {
      await ApiService.markAllNotificationsRead();
    }
  }

  Future<void> openNotification(AppNotification item) async {
    unawaited(markNotificationRead(item.id));
    if (item.targetTab != null && item.targetTab!.isNotEmpty) {
      _pendingNavigationTab = item.targetTab;
    }
    int subIndex = 0;
    if (item.targetTab == 'requisitions' || item.type == 'ASSET_REQUEST') {
      subIndex = 1;
    } else if (item.targetTab == 'holding_queue' || item.type == 'STAFF_REGISTERED') {
      subIndex = 1;
    } else if (item.targetTab == 'locked_accounts' || item.type == 'ACCOUNT_LOCKED') {
      subIndex = 2;
    }
    if (currentPersona.authorizedModules.contains(item.targetModule)) {
      navigateToModule(item.targetModule, subScreenIndex: subIndex);
    } else {
      notifyListeners();
    }
  }

  void login() {
    _isLoggedIn = true;
    _customPersona = null; // Logs in as current active persona
    notifyListeners();
  }

  void loginAsPendingApplicant() {
    _isLoggedIn = true;
    _customPersona = const RolePersona(
      role: UserRole.employeeRequester,
      title: 'Staff Applicant',
      name: 'Rashid Ally',
      initials: 'RA',
      email: 'rashid.ally@magicalnetwork.co.tz',
      department: 'Production & Media',
      scope: UserScope.businessUnit,
      accountStatus: AccountStatus.pendingActivation,
      businessUnitName: 'Magique Media & Film Studios Ltd',
      officeLocation: 'Masaki Creative Hub, Dar es Salaam',
      authorizedModules: [], // Zero-Trust: 0 modules
    );
    notifyListeners();
  }

  void registerStaff({
    required String fullName,
    required String email,
    required String department,
    required String businessUnitId,
    required String businessUnitName,
    required String officeLocation,
  }) {
    final parts = fullName.trim().split(' ');
    final initials = parts.map((e) => e.isNotEmpty ? e[0] : '').take(2).join().toUpperCase();
    _customPersona = RolePersona(
      role: UserRole.employeeRequester,
      title: 'Staff Applicant',
      name: fullName,
      initials: initials.isEmpty ? 'ST' : initials,
      email: email,
      department: department,
      scope: UserScope.businessUnit,
      accountStatus: AccountStatus.pendingActivation,
      businessUnitId: businessUnitId,
      businessUnitName: businessUnitName,
      officeLocation: officeLocation,
      authorizedModules: const [], // Zero-Trust: 0 modules
    );
    _isLoggedIn = true;

    // Add to holding queue list
    final newCode = 'REG-2026-${(employees.length + 1).toString().padLeft(3, '0')}';
    employees.add(
      EmployeeAccount(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        code: newCode,
        name: fullName,
        roleTitle: 'Staff Applicant',
        department: department,
        lastLogin: 'Never (Provisional Registration)',
        status: 'PendingActivation',
        accountStatus: AccountStatus.pendingActivation,
        scope: UserScope.businessUnit,
        businessUnitId: businessUnitId,
        businessUnitName: businessUnitName,
        officeLocation: officeLocation,
      ),
    );

    // Write tamper-evident security audit log
    securityAuditLogs.insert(
      0,
      SecurityAuditEntry(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        timestamp: DateTime.now(),
        actorName: fullName,
        actorEmployeeCode: newCode,
        action: 'STAFF_SELF_REGISTERED',
        category: 'AUTH',
        resource: 'User',
        resourceId: email,
        businessUnitName: businessUnitName,
        ipAddress: '192.168.1.104',
        isSuccess: true,
      ),
    );

    notifyListeners();
  }

  void lockToTerminalGrid() {
    logout();
  }

  Future<void> loadPosTerminalConfig() async {
    final cfg = await LocalFirstStorageService.loadPosTerminalConfig();
    _posTerminalProvisioned = cfg['provisioned'] == true;
    _posTerminalCode = (cfg['terminalCode']?.toString().trim().isNotEmpty ?? false)
        ? cfg['terminalCode'].toString().trim()
        : 'POS-BAR-01';
    _posBusinessUnitId = cfg['businessUnitId']?.toString();
    final till = BarOfflineTill.instance;
    till.floorCode = _posTerminalProvisioned ? _posTerminalCode : null;
    till.floorUnit = _posBusinessUnitId;
    if (_posBusinessUnitId != null) await till.cachedWorkspace(_posBusinessUnitId!);
    _posIdleTimeoutSeconds = LocalFirstStorageService.sanitizePosIdleTimeout(
      cfg['idleTimeoutSeconds'] is int ? cfg['idleTimeoutSeconds'] as int : null,
    );
    _posLockAfterOrder = cfg['lockAfterOrder'] == true;
    _isPosDarkMode = await LocalFirstStorageService.loadAppDarkMode();
    _posStaffUsageCounts = await LocalFirstStorageService.loadPosStaffUsageCounts();

    if (employees.isEmpty) {
      final cachedUsers = await LocalFirstStorageService.loadList(LocalFirstStorageService.keyEmployees);
      if (cachedUsers != null && cachedUsers.isNotEmpty) {
        employees.addAll(cachedUsers.map((u) {
          final rawStatus = (u['accountStatusName'] ?? u['accountStatus'] ?? 'Active').toString();
          final rawSec = u['secondaryRoles'] is List
              ? (u['secondaryRoles'] as List).map((e) => e.toString()).toList()
              : const <String>[];
          return EmployeeAccount(
            id: u['id']?.toString() ?? '',
            code: u['employeeCode']?.toString() ?? 'EMP-000',
            name: u['fullName']?.toString() ?? 'Staff',
            roleTitle: u['roleName']?.toString() ?? 'Staff',
            secondaryRoles: rawSec,
            department: u['department']?.toString() ?? 'Operations',
            email: u['email']?.toString() ?? '',
            businessUnitId: u['businessUnitId']?.toString(),
            businessUnitName: u['businessUnitName']?.toString(),
            status: rawStatus == '1' ? 'Active' : (rawStatus == '2' ? 'Locked' : rawStatus),
            lastLogin: u['lastLoginAt']?.toString() ?? 'Cached',
          );
        }));
      }
    }
    notifyListeners();
  }

  /// Ensure newly prepared staff are visible on the shared login grid offline.
  Future<void> cachePreparedPosStaff(List<Map<String, dynamic>> roster) async {
    final cached = (await LocalFirstStorageService.loadList(
      LocalFirstStorageService.keyEmployees)) ?? <Map<String, dynamic>>[];
    for (final row in roster) {
      final id = row['id']?.toString();
      if (id == null || id.isEmpty) continue;
      if (!cached.any((e) => e['id']?.toString() == id)) cached.add(row);
      if (employees.any((e) => e.id == id)) continue;
      employees.add(EmployeeAccount(
        id: id, code: row['employeeCode']?.toString() ?? '',
        name: row['fullName']?.toString() ?? 'Staff',
        roleTitle: _formatRoleTitle(row['roleName']?.toString() ?? 'Staff'),
        department: row['department']?.toString() ?? 'Operations',
        email: row['email']?.toString(), lastLogin: 'Cached',
        businessUnitId: row['businessUnitId']?.toString(),
      ));
    }
    await LocalFirstStorageService.saveList(LocalFirstStorageService.keyEmployees, cached);
    notifyListeners();
  }

  Future<void> loadAppAppearance() async {
    _isPosDarkMode = await LocalFirstStorageService.loadAppDarkMode();
    notifyListeners();
  }

  Future<void> provisionPosTerminal({
    String? terminalCode,
    String? businessUnitId,
  }) async {
    _posTerminalProvisioned = true;
    if (terminalCode != null && terminalCode.trim().isNotEmpty) {
      _posTerminalCode = terminalCode.trim();
    }
    if (businessUnitId != null && businessUnitId.trim().isNotEmpty) {
      _posBusinessUnitId = businessUnitId.trim();
    } else if (_posBusinessUnitId == null && selectedBusinessUnitId != null) {
      _posBusinessUnitId = selectedBusinessUnitId;
    }
    BarOfflineTill.instance.floorCode = _posTerminalCode;
    BarOfflineTill.instance.floorUnit = _posBusinessUnitId;
    await LocalFirstStorageService.savePosTerminalConfig(
      provisioned: true,
      terminalCode: _posTerminalCode,
      businessUnitId: _posBusinessUnitId,
      idleTimeoutSeconds: _posIdleTimeoutSeconds,
      lockAfterOrder: _posLockAfterOrder,
      darkMode: _isPosDarkMode,
    );
    notifyListeners();
  }

  Future<void> setPosIdleTimeoutSeconds(int seconds) async {
    _posIdleTimeoutSeconds = LocalFirstStorageService.sanitizePosIdleTimeout(seconds);
    await LocalFirstStorageService.savePosTerminalConfig(
      provisioned: _posTerminalProvisioned,
      terminalCode: _posTerminalCode,
      businessUnitId: _posBusinessUnitId,
      idleTimeoutSeconds: _posIdleTimeoutSeconds,
      lockAfterOrder: _posLockAfterOrder,
      darkMode: _isPosDarkMode,
    );
    notifyListeners();
  }

  Future<void> setPosLockAfterOrder(bool value) async {
    _posLockAfterOrder = value;
    await LocalFirstStorageService.savePosTerminalConfig(
      provisioned: _posTerminalProvisioned,
      terminalCode: _posTerminalCode,
      businessUnitId: _posBusinessUnitId,
      idleTimeoutSeconds: _posIdleTimeoutSeconds,
      lockAfterOrder: _posLockAfterOrder,
      darkMode: _isPosDarkMode,
    );
    notifyListeners();
  }

  Future<void> setPosDarkMode(bool isDark) async {
    _isPosDarkMode = isDark;
    notifyListeners();
    await LocalFirstStorageService.saveAppDarkMode(isDark);
    await LocalFirstStorageService.savePosTerminalConfig(
      provisioned: _posTerminalProvisioned,
      terminalCode: _posTerminalCode,
      businessUnitId: _posBusinessUnitId,
      idleTimeoutSeconds: _posIdleTimeoutSeconds,
      lockAfterOrder: _posLockAfterOrder,
      darkMode: _isPosDarkMode,
    );
  }

  Future<void> togglePosDarkMode() => setPosDarkMode(!_isPosDarkMode);
  Future<void> toggleDarkMode() => togglePosDarkMode();

  Future<void> unlinkPosTerminal() async {
    _posTerminalProvisioned = false;
    await LocalFirstStorageService.clearPosTerminalConfig();
    logout();
  }

  Future<void> recordPosStaffUsage(String staffKey) async {
    if (staffKey.trim().isEmpty) return;
    _posStaffUsageCounts[staffKey] = (_posStaffUsageCounts[staffKey] ?? 0) + 1;
    await LocalFirstStorageService.incrementPosStaffUsage(staffKey);
    notifyListeners();
  }

  void addQuickRegisteredEmployee(Map<String, dynamic> u) {
    final id = u['id']?.toString() ?? DateTime.now().millisecondsSinceEpoch.toString();
    final code = u['employeeCode']?.toString() ?? 'BAR-${(employees.length + 1).toString().padLeft(3, '0')}';
    final name = u['fullName']?.toString() ?? 'Staff';
    final roleTitle = u['roleName']?.toString() ?? u['role']?.toString() ?? 'WaiterFloorStaff';
    final dept = u['department']?.toString() ?? 'Bar';
    final email = u['email']?.toString() ?? '';
    final buId = u['businessUnitId']?.toString();
    final buName = u['businessUnitName']?.toString();
    final rawSec = u['secondaryRoles'] is List
        ? (u['secondaryRoles'] as List).map((e) => e.toString()).toList()
        : const <String>[];

    employees.removeWhere((e) => e.id == id || (code.isNotEmpty && e.code == code));
    employees.add(
      EmployeeAccount(
        id: id,
        code: code,
        name: name,
        roleTitle: roleTitle,
        secondaryRoles: rawSec,
        department: dept,
        email: email,
        businessUnitId: buId,
        businessUnitName: buName,
        status: 'Active',
        lastLogin: 'Just now',
      ),
    );
    unawaited(
      LocalFirstStorageService.saveList(
        LocalFirstStorageService.keyEmployees,
        employees
            .map((e) => {
                  'id': e.id,
                  'employeeCode': e.code,
                  'fullName': e.name,
                  'roleName': e.roleTitle,
                  'secondaryRoles': e.secondaryRoles,
                  'department': e.department,
                  'email': e.email,
                  'businessUnitId': e.businessUnitId,
                  'businessUnitName': e.businessUnitName,
                  'accountStatusName': e.status,
                })
            .toList(),
      ),
    );
    notifyListeners();
  }

  void logout() {
    stopRealtimeNotificationStream();
    _notifications.clear();
    _hasLoadedNotificationsFromApi = false;
    _pendingNavigationTab = null;
    _isLoggedIn = false;
    _customPersona = null;
    _currentUserId = null;
    _hasPin = true;
    _requiresPinSetup = false;
    _requiresPasswordChange = false;
    _hasSyncedLiveData = false;
    _lastSyncedAt = null;
    ApiService.logoutAndRevoke();
    notifyListeners();
  }

  void switchRole(UserRole role) {
    _currentRole = role;
    _customPersona = null;
    if (!currentPersona.authorizedModules.contains(_activeModule)) {
      _activeModule = currentPersona.authorizedModules.contains(AppModule.systemHub)
          ? AppModule.systemHub
          : (currentPersona.authorizedModules.isNotEmpty ? currentPersona.authorizedModules.first : AppModule.systemHub);
    }
    _subScreenIndex = 0;
    notifyListeners();
  }

  void switchPersonaByName(String name) {
    final clean = name.trim().toLowerCase();
    for (final entry in personas.entries) {
      if (entry.value.name.toLowerCase() == clean ||
          entry.value.title.toLowerCase() == clean ||
          entry.key.name.toLowerCase() == clean.replaceAll(' ', '')) {
        switchRole(entry.key);
        return;
      }
    }
    final matchedRole = UserRole.values.where(
      (r) => r.name.toLowerCase() == clean.replaceAll(' ', ''),
    ).firstOrNull ?? UserRole.managingDirector;
    switchRole(matchedRole);
  }

  void navigateToModule(AppModule module, {int subScreenIndex = 0}) {
    if (currentPersona.authorizedModules.contains(module)) {
      _activeModule = module;
      _subScreenIndex = subScreenIndex;
      notifyListeners();
    }
  }

  void setActiveModule(AppModule module, {int subScreenIndex = 0}) =>
      navigateToModule(module, subScreenIndex: subScreenIndex);

  void setSubScreen(int index) {
    _subScreenIndex = index;
    notifyListeners();
  }

  // --- State for Modules (Clean Real State) ---

  // Preventive Maintenance & Service Ledger
  final List<PreventiveMaintenanceLog> _preventiveMaintenanceLogs = [];

  List<PreventiveMaintenanceLog> get preventiveMaintenanceLogs => List.unmodifiable(_preventiveMaintenanceLogs);

  // Assets across Multiple Businesses (Serialized & Bulk Quantity with Compact Short Tags)
  final List<AssetItem> assets = [];

  /// Seeds high-quality realistic enterprise equipment across business units when database is empty
  void seedDemoAssets() {
    if (assets.isNotEmpty) return;
    assets.addAll([
      const AssetItem(
        id: 'ast-demo-001',
        businessUnitId: '11111111-1111-1111-1111-111111111111',
        businessUnitName: 'Magique Media & Film Studios Ltd',
        officeLocation: 'Masaki Creative Hub, Dar es Salaam',
        code: 'AST-MQ-001',
        shortTag: 'MQ-CAM-01',
        assetClass: AssetClass.mediaAndProduction,
        name: 'Sony FX3 Cinema Line Full-Frame Camera',
        serialNumber: 'SN-FX3-88214',
        category: 'Cameras',
        status: 'Available',
        valueTzs: 11500000,
        storageLocationNote: 'Rack A-01 (Cinema Vault)',
      ),
      const AssetItem(
        id: 'ast-demo-002',
        businessUnitId: '11111111-1111-1111-1111-111111111111',
        businessUnitName: 'Magique Media & Film Studios Ltd',
        officeLocation: 'Masaki Creative Hub, Dar es Salaam',
        code: 'AST-MQ-002',
        shortTag: 'MQ-LNS-01',
        assetClass: AssetClass.mediaAndProduction,
        name: 'Sony FE 24-70mm f/2.8 GM II Lens',
        serialNumber: 'SN-GM2-99042',
        category: 'Cameras',
        status: 'Available',
        valueTzs: 5400000,
        storageLocationNote: 'Rack A-02 (Optics Cabinet)',
      ),
      const AssetItem(
        id: 'ast-demo-003',
        businessUnitId: '11111111-1111-1111-1111-111111111111',
        businessUnitName: 'Magique Media & Film Studios Ltd',
        officeLocation: 'Masaki Creative Hub, Dar es Salaam',
        code: 'AST-MQ-003',
        shortTag: 'MQ-LGT-01',
        assetClass: AssetClass.mediaAndProduction,
        name: 'Aputure LS 600d Pro LED Daylight Light Kit',
        serialNumber: 'SN-AP600-43110',
        category: 'Lighting',
        status: 'Available',
        valueTzs: 7200000,
        storageLocationNote: 'Zone B (Lighting Bay)',
      ),
      const AssetItem(
        id: 'ast-demo-004',
        businessUnitId: '11111111-1111-1111-1111-111111111111',
        businessUnitName: 'Magique Media & Film Studios Ltd',
        officeLocation: 'Masaki Creative Hub, Dar es Salaam',
        code: 'AST-MQ-004',
        shortTag: 'MQ-MIC-01',
        assetClass: AssetClass.mediaAndProduction,
        name: 'Shure Axient Digital Dual Receiver + 2x Handheld',
        serialNumber: 'SN-AD4D-77123',
        category: 'Audio Equipment',
        status: 'In Use',
        valueTzs: 14800000,
        assignedTo: 'Juma Mgaza (Sound Engineer)',
        currentProjectName: 'Kilimanjaro Live Tour 2026',
        storageLocationNote: 'Flight Case #4',
      ),
      const AssetItem(
        id: 'ast-demo-005',
        businessUnitId: '11111111-1111-1111-1111-111111111111',
        businessUnitName: 'Magique Media & Film Studios Ltd',
        officeLocation: 'Masaki Creative Hub, Dar es Salaam',
        code: 'AST-MQ-005',
        shortTag: 'MQ-MAC-01',
        assetClass: AssetClass.itAndOffice,
        name: 'Apple MacBook Pro 16" M3 Max (64GB RAM, 2TB SSD)',
        serialNumber: 'SN-MBP16-10294',
        category: 'IT Equipment',
        status: 'In Use',
        valueTzs: 9500000,
        assignedTo: 'Amina Selemani (Lead Video Editor)',
        currentProjectName: 'Post-Production Suite A',
        storageLocationNote: 'Editing Suite A',
      ),
      const AssetItem(
        id: 'ast-demo-006',
        businessUnitId: '33333333-3333-3333-3333-333333333333',
        businessUnitName: 'Magique Events & Sound Ltd',
        officeLocation: 'Mikocheni Industrial Park, Dar es Salaam',
        code: 'AST-MQ-006',
        shortTag: 'MQ-MIX-01',
        assetClass: AssetClass.mediaAndProduction,
        name: 'Yamaha CL5 72-Channel Digital Mixing Console',
        serialNumber: 'SN-CL5-55018',
        category: 'Audio Equipment',
        status: 'Workshop Repair',
        valueTzs: 28500000,
        damagePendingAssessment: true,
        pendingRepairNotes: 'Fader bank 3 motor calibration & power supply maintenance',
        storageLocationNote: 'Workshop Bench #2',
      ),
      const AssetItem(
        id: 'ast-demo-007',
        businessUnitId: '33333333-3333-3333-3333-333333333333',
        businessUnitName: 'Magique Events & Sound Ltd',
        officeLocation: 'Mikocheni Industrial Park, Dar es Salaam',
        code: 'AST-MQ-007',
        shortTag: 'MQ-GEN-01',
        assetClass: AssetClass.hospitalityAndMachinery,
        name: 'Honda EU7000is Super Quiet Inverter Generator (7kVA)',
        serialNumber: 'SN-HONDA-99410',
        category: 'Machinery & Power',
        status: 'Available',
        valueTzs: 12000000,
        storageLocationNote: 'Generator Bay G-1',
      ),
    ]);
    notifyListeners();
  }

  // Dispatch & Custody Checkout Logs
  final List<AssetCheckoutRecord> assetCheckoutHistory = [];

  /// Returns the active approved booking for an asset (if approved but not yet dispatched/checked out)
  AssetRequest? getApprovedBookingForAsset(String assetIdOrCode) {
    return assetRequests.where((r) {
      final isApproved = r.status.toLowerCase() == 'approved';
      if (!isApproved) return false;
      if (r.assetId != null && r.assetId == assetIdOrCode) return true;
      final matchedAsset = assets.where((a) => a.id == assetIdOrCode || a.code == assetIdOrCode || a.shortTag == assetIdOrCode).firstOrNull;
      if (matchedAsset != null) {
        return r.assetName.toLowerCase().contains(matchedAsset.name.toLowerCase()) ||
            matchedAsset.name.toLowerCase().contains(r.assetName.toLowerCase());
      }
      return false;
    }).firstOrNull;
  }

  // Filtered Assets based on Owner selection or employee company
  List<AssetItem> get visibleAssets {
    final rawList = (currentPersona.isGroupOwner || currentPersona.scope == UserScope.global)
        ? (_selectedBusinessUnitId == null
            ? assets
            : assets.where((a) => a.businessUnitId == _selectedBusinessUnitId).toList())
        : assets.where((a) => a.businessUnitId == currentPersona.businessUnitId).toList();

    return rawList.map((a) {
      if (a.status == 'Available' && !a.isAssigned && !a.isUnderRepair) {
        final booking = getApprovedBookingForAsset(a.id);
        if (booking != null) {
          return a.copyWith(status: 'Reserved');
        }
      }
      return a;
    }).toList();
  }

  // Universal Asset Class Filter (Cheqroom / Snipe-IT / UpKeep / SAP EAM)
  List<AssetItem> visibleAssetsByClass(AssetClass? filterClass) {
    final list = visibleAssets;
    if (filterClass == null || filterClass == AssetClass.all) return list;
    return list.where((a) => a.assetClass == filterClass).toList();
  }

  final List<AssetRequest> assetRequests = [];

  void approveAssetRequest(String id, {String? pin, String? notes}) {
    final reqIndex = assetRequests.indexWhere((r) => r.id == id || r.requestCode == id);
    if (reqIndex != -1) {
      final req = assetRequests[reqIndex];
      req.status = 'Approved';
      _locallyApprovedRequestIds.add(req.id);
      _locallyApprovedRequestIds.add(req.requestCode);
      _locallyRejectedRequestIds.remove(req.id);
      _locallyRejectedRequestIds.remove(req.requestCode);
      unawaited(_persistRequisitionStatuses());

      securityAuditLogs.insert(
        0,
        SecurityAuditEntry(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          timestamp: DateTime.now(),
          actorName: currentPersona.name,
          actorEmployeeCode: currentPersona.initials,
          action: 'APPROVE_ASSET_REQUEST',
          category: 'ASSETS',
          resource: 'AssetRequest',
          resourceId: req.requestCode,
          businessUnitName: currentBusinessUnit.name,
          ipAddress: '127.0.0.1',
          isSuccess: true,
        ),
      );

      if (ApiService.hasActiveSession) {
        unawaited(ApiService.approveAssetRequest(
          requestId: req.id,
          pin: pin ?? '1234',
          notes: notes ?? 'Approved by storekeeper/manager',
        ));
      }

      notifyListeners();
    }
  }

  void rejectAssetRequest(String id, {String? pin, String? reason}) {
    final reqIndex = assetRequests.indexWhere((r) => r.id == id || r.requestCode == id);
    if (reqIndex != -1) {
      final req = assetRequests[reqIndex];
      req.status = 'Rejected';
      _locallyRejectedRequestIds.add(req.id);
      _locallyRejectedRequestIds.add(req.requestCode);
      _locallyApprovedRequestIds.remove(req.id);
      _locallyApprovedRequestIds.remove(req.requestCode);
      unawaited(_persistRequisitionStatuses());

      securityAuditLogs.insert(
        0,
        SecurityAuditEntry(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          timestamp: DateTime.now(),
          actorName: currentPersona.name,
          actorEmployeeCode: currentPersona.initials,
          action: 'REJECT_ASSET_REQUEST',
          category: 'ASSETS',
          resource: 'AssetRequest',
          resourceId: req.requestCode,
          businessUnitName: currentBusinessUnit.name,
          ipAddress: '127.0.0.1',
          isSuccess: true,
        ),
      );

      if (ApiService.hasActiveSession) {
        unawaited(ApiService.rejectAssetRequest(
          requestId: req.id,
          pin: pin ?? '1234',
          reason: reason ?? 'Decline requested by storekeeper',
        ));
      }

      notifyListeners();
    }
  }

  void checkoutAssetRequest(String id, {String? waybillNumber, String? notes}) {
    final reqIndex = assetRequests.indexWhere((r) => r.id == id || r.requestCode == id);
    if (reqIndex != -1) {
      final req = assetRequests[reqIndex];
      req.status = 'Checked Out';
      if (waybillNumber != null && waybillNumber.isNotEmpty) {
        req.waybillNumber = waybillNumber;
      }
      _locallyCheckedOutRequestIds.add(req.id);
      _locallyCheckedOutRequestIds.add(req.requestCode);
      _locallyApprovedRequestIds.remove(req.id);
      _locallyApprovedRequestIds.remove(req.requestCode);
      _locallyRejectedRequestIds.remove(req.id);
      _locallyRejectedRequestIds.remove(req.requestCode);
      unawaited(_persistRequisitionStatuses());

      if (ApiService.hasActiveSession) {
        unawaited(ApiService.checkoutAssetRequest(
          requestId: req.id,
          waybillNumber: waybillNumber,
          notes: notes,
        ));
      }

      notifyListeners();
    }
  }

  Future<AssetRequest> submitAssetRequest({
    String? assetId,
    required String assetName,
    required String businessPurpose,
    required String department,
    required String dates,
    required double assetValue,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    final newId = '${assetRequests.length + 1}';
    final bu = businessUnits.firstWhere(
      (b) => b.id == selectedBusinessUnitId,
      orElse: () => businessUnits.first,
    );
    final req = AssetRequest(
      id: newId,
      assetId: assetId,
      businessUnitId: bu.id,
      businessUnitName: bu.name,
      officeLocation: bu.officeLocation,
      requestCode: 'AR-2026-0${assetRequests.length + 50}',
      requesterName: currentPersona.name,
      requesterInitials: currentPersona.initials,
      department: department,
      assetName: assetName,
      dates: dates,
      startDate: startDate ?? DateTime.now(),
      endDate: endDate ?? DateTime.now().add(const Duration(days: 3)),
      businessPurpose: businessPurpose,
      assetValue: assetValue,
      valueTier: assetValue >= 5000000 ? 'High value' : 'Medium value',
    );
    assetRequests.insert(0, req);
    notifyListeners();

    // Call live backend API (POST /api/v1/assets/requests) to persist to PostgreSQL / SQLite database table AssetRequests
    if (ApiService.hasActiveSession && assetId != null && assetId.isNotEmpty) {
      try {
        final start = startDate ?? DateTime.now();
        final end = endDate ?? DateTime.now().add(const Duration(days: 3));
        final created = await ApiService.createAssetRequest(
          assetId: assetId,
          startDate: start,
          endDate: end,
          businessPurpose: businessPurpose,
        );
        if (created != null && created['id'] != null) {
          final index = assetRequests.indexOf(req);
          if (index != -1) {
            assetRequests[index] = AssetRequest(
              id: created['id'].toString(),
              requestCode: (created['requestCode'] ?? req.requestCode).toString(),
              businessUnitId: req.businessUnitId,
              businessUnitName: req.businessUnitName,
              officeLocation: req.officeLocation,
              requesterName: req.requesterName,
              requesterInitials: req.requesterInitials,
              department: req.department,
              assetName: req.assetName,
              dates: req.dates,
              businessPurpose: req.businessPurpose,
              assetValue: req.assetValue,
              valueTier: req.valueTier,
              status: (created['statusName'] ?? 'Pending').toString(),
            );
          }
          unawaited(syncAllLiveDataFromApi());
        }
      } catch (_) {
        // Fallback gracefully to offline mode
      }
    }

    return req;
  }

  // --- Pragmatic Asset Management Operations ---

  AssetItem assetFromApiJson(Map<String, dynamic> a) => _assetFromJson(a);

  AssetItem _assetFromJson(Map<String, dynamic> a) {
    final rawTracking = (a['trackingTypeName'] ?? a['trackingType'] ?? 'Serialized').toString().toLowerCase();
    final trackingType = (rawTracking.contains('bulk') || rawTracking == '1')
        ? AssetTrackingType.bulkQuantity
        : AssetTrackingType.serialized;
    final rawStatus = (a['statusName'] ?? a['status'] ?? 'Available').toString();
    final formattedStatus = _formatAssetStatus(rawStatus);
    final valueTzs = (a['valueTzs'] as num?)?.toDouble() ?? 0.0;
    final assignedUser = a['currentAssignedUserName']?.toString();
    final isDamaged = a['damagePendingAssessment'] == true;
    int parsedAvail = (a['availableQuantity'] as num?)?.toInt() ?? 1;

    if (trackingType == AssetTrackingType.serialized) {
      final isUnderRepairOrAssigned = (assignedUser != null && assignedUser.trim().isNotEmpty) ||
          formattedStatus == 'Workshop Repair' ||
          formattedStatus == 'Maintenance' ||
          formattedStatus == 'Personal Custody' ||
          formattedStatus == 'In Use' ||
          formattedStatus == 'On Location (Gig)' ||
          formattedStatus == 'Damaged' ||
          isDamaged;
      if (isUnderRepairOrAssigned) {
        parsedAvail = 0;
      }
    }

    final rawClassVal = a['assetClass'];
    AssetClass assetClass = trackingType == AssetTrackingType.bulkQuantity
        ? AssetClass.bulkAndConsumables
        : AssetClass.mediaAndProduction;
    if (rawClassVal is num) {
      final idx = rawClassVal.toInt();
      if (idx >= 1 && idx < AssetClass.values.length) {
        assetClass = AssetClass.values[idx];
      }
    } else if (rawClassVal is String && rawClassVal.trim().isNotEmpty) {
      final norm = rawClassVal.trim().toLowerCase();
      final matched = AssetClass.values.where((v) => v.name.toLowerCase() == norm).firstOrNull;
      if (matched != null) assetClass = matched;
    }

    final rawDepVal = a['depreciationMethod'];
    DepreciationMethod depreciationMethod = DepreciationMethod.straightLine;
    if (rawDepVal is num) {
      final idx = rawDepVal.toInt();
      if (idx >= 0 && idx < DepreciationMethod.values.length) {
        depreciationMethod = DepreciationMethod.values[idx];
      }
    } else if (rawDepVal is String && rawDepVal.trim().isNotEmpty) {
      final norm = rawDepVal.trim().toLowerCase();
      final matched = DepreciationMethod.values.where((v) => v.name.toLowerCase() == norm).firstOrNull;
      if (matched != null) depreciationMethod = matched;
    }

    Map<String, dynamic> parsedAttrs = const {};
    final rawAttrs = a['classAttributesJson'] ?? a['classAttributes'];
    if (rawAttrs is Map) {
      parsedAttrs = Map<String, dynamic>.from(rawAttrs);
    } else if (rawAttrs is String && rawAttrs.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(rawAttrs);
        if (decoded is Map) {
          parsedAttrs = Map<String, dynamic>.from(decoded);
        }
      } catch (_) {}
    }

    final rawBookVal = (a['currentBookValueTzs'] as num?)?.toDouble();

    return AssetItem(
      id: (a['id'] ?? '').toString(),
      businessUnitId: (a['businessUnitId'] ?? '').toString(),
      businessUnitName: (a['businessUnitName'] ?? '').toString(),
      officeLocation: (a['officeLocation'] ?? '').toString(),
      code: (a['code'] ?? '').toString(),
      shortTag: (a['shortTag'] ?? a['code'] ?? '').toString(),
      assetClass: assetClass,
      trackingType: trackingType,
      name: (a['name'] ?? '').toString(),
      serialNumber: (a['serialNumber'] ?? '').toString(),
      category: (a['category'] ?? 'General').toString(),
      status: formattedStatus,
      valueTzs: valueTzs,
      currentBookValueTzs: (rawBookVal != null && rawBookVal > 0) ? rawBookVal : valueTzs,
      salvageValueTzs: (a['salvageValueTzs'] as num?)?.toDouble() ?? 0.0,
      usefulLifeMonths: (a['usefulLifeMonths'] as num?)?.toInt() ?? 36,
      depreciationMethod: depreciationMethod,
      classAttributes: parsedAttrs,
      totalQuantity: (a['totalQuantity'] as num?)?.toInt() ?? 1,
      availableQuantity: parsedAvail,
      storageLocationNote: a['storageLocationNote']?.toString(),
      assignedTo: assignedUser,
      currentPurpose: a['currentPurpose']?.toString(),
      currentProjectName: a['currentProjectName']?.toString(),
      currentDueReturnAtUtc: a['currentDueReturnAtUtc'] != null
          ? DateTime.tryParse(a['currentDueReturnAtUtc'].toString())
          : null,
      isLongTermCustody: a['isLongTermCustody'] == true,
      conditionNotes: a['conditionNotes']?.toString(),
      damagePendingAssessment: isDamaged,
      pendingRepairNotes: a['pendingRepairNotes']?.toString(),
      lastRepairCostTzs: (a['lastRepairCostTzs'] as num?)?.toDouble(),
      lastRepairInvoiceRef: a['lastRepairInvoiceRef']?.toString(),
    );
  }

  /// Numbers 1..100 are reserved; auto-generated system tags start at 101 (e.g. MQ-0101, MQ-FUR-101).
  static const int reservedTagFloor = 100;

  /// Generates a collision-free system barcode tag starting past [reservedTagFloor].
  String nextSuggestedTag({
    required AssetTrackingType trackingType,
    required String category,
  }) {
    final existing = assets.map((a) => a.shortTag.toUpperCase()).toSet();
    int maxSeq = reservedTagFloor;
    for (final t in existing) {
      final lastDash = t.lastIndexOf('-');
      if (lastDash >= 0 && lastDash + 1 < t.length) {
        final parsed = int.tryParse(t.substring(lastDash + 1));
        if (parsed != null && parsed > maxSeq) {
          maxSeq = parsed;
        }
      }
    }

    int seq = maxSeq + 1;
    final cleanPrefix = category.replaceAll(RegExp(r'[^A-Za-z]'), '').toUpperCase();
    final prefix = cleanPrefix.length >= 3 ? cleanPrefix.substring(0, 3) : 'BLK';

    while (true) {
      final candidate = trackingType == AssetTrackingType.bulkQuantity
          ? 'MQ-$prefix-${seq.toString().padLeft(3, '0')}'
          : 'MQ-${seq.toString().padLeft(4, '0')}';
      if (!existing.contains(candidate)) {
        return candidate;
      }
      seq++;
    }
  }

  Future<AssetItem> quickRegisterAsset({
    required String name,
    String? serialNumber,
    required String category,
    required double valueTzs,
    required String officeLocation,
    required AssetTrackingType trackingType,
    AssetClass assetClass = AssetClass.mediaAndProduction,
    double? salvageValueTzs,
    int usefulLifeMonths = 36,
    DepreciationMethod depreciationMethod = DepreciationMethod.straightLine,
    Map<String, dynamic> classAttributes = const {},
    int totalQuantity = 1,
    String? storageLocationNote,
    String? customShortTag,
    String? conditionNotes,
    String? businessUnitId,
    String? businessUnitName,
  }) async {
    final buId = businessUnitId ?? currentPersona.businessUnitId ?? '11111111-1111-1111-1111-111111111111';
    final matchedBu = _businessUnits.where((b) => b.id == buId).firstOrNull;
    final buName = businessUnitName ?? matchedBu?.name ?? currentPersona.businessUnitName ?? 'Magique Media & Film Studios Ltd';
    final resolvedOffice = officeLocation.trim().isNotEmpty
        ? officeLocation.trim()
        : (matchedBu?.officeLocation ?? currentPersona.officeLocation ?? 'Dar es Salaam');

    final tag = nextSuggestedTag(trackingType: trackingType, category: category);

    final code = 'AST-$tag';
    final qty = totalQuantity < 1 ? 1 : totalQuantity;
    final cleanLocationNote = (storageLocationNote != null && storageLocationNote.trim().isNotEmpty)
        ? storageLocationNote.trim()
        : null;
    final cleanCondition = (conditionNotes != null && conditionNotes.trim().isNotEmpty)
        ? conditionNotes.trim()
        : null;

    var newAsset = AssetItem(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      businessUnitId: buId,
      businessUnitName: buName,
      officeLocation: resolvedOffice,
      code: code,
      shortTag: tag,
      assetClass: assetClass,
      trackingType: trackingType,
      name: name.trim(),
      serialNumber: (serialNumber == null || serialNumber.trim().isEmpty) ? 'N/A' : serialNumber.trim(),
      category: category,
      status: 'Available',
      valueTzs: valueTzs,
      currentBookValueTzs: valueTzs,
      salvageValueTzs: salvageValueTzs ?? 0.0,
      usefulLifeMonths: usefulLifeMonths,
      depreciationMethod: depreciationMethod,
      classAttributes: classAttributes,
      totalQuantity: trackingType == AssetTrackingType.bulkQuantity ? qty : 1,
      availableQuantity: trackingType == AssetTrackingType.bulkQuantity ? qty : 1,
      storageLocationNote: cleanLocationNote,
      conditionNotes: cleanCondition,
    );

    assets.add(newAsset);
    notifyListeners();

    if (ApiService.hasActiveSession) {
      final res = await ApiService.quickRegisterAsset(
        businessUnitId: buId,
        name: newAsset.name,
        serialNumber: serialNumber,
        category: category,
        valueTzs: valueTzs,
        officeLocation: resolvedOffice,
        trackingType: trackingType == AssetTrackingType.bulkQuantity ? 'bulkQuantity' : 'serialized',
        assetClass: assetClass.index,
        salvageValueTzs: salvageValueTzs ?? 0.0,
        usefulLifeMonths: usefulLifeMonths,
        depreciationMethod: depreciationMethod.index,
        classAttributes: classAttributes,
        totalQuantity: trackingType == AssetTrackingType.bulkQuantity ? qty : 1,
        storageLocationNote: cleanLocationNote,
        conditionNotes: cleanCondition,
      );

      if (res != null) {
        final idx = assets.indexWhere((a) => a.id == newAsset.id);
        if (idx != -1 && res['id'] != null) {
          newAsset = _assetFromJson(res);
          assets[idx] = newAsset;
          notifyListeners();
        }
        unawaited(syncAllLiveDataFromApi());
      } else if (ApiService.lastAssetError != null) {
        assets.removeWhere((a) => a.id == newAsset.id);
        notifyListeners();
        throw Exception(ApiService.lastAssetError);
      } else {
        OfflineSyncQueue().enqueue(OfflineActionType.quickRegister, {
          'businessUnitId': buId,
          'name': newAsset.name,
          'serialNumber': serialNumber,
          'category': category,
          'valueTzs': valueTzs,
          'officeLocation': resolvedOffice,
          'trackingType': trackingType == AssetTrackingType.bulkQuantity ? 'bulkQuantity' : 'serialized',
          'location': cleanLocationNote,
        });
      }
    }

    return newAsset;
  }

  Future<bool> updateAsset({
    required String assetId,
    required String name,
    String? serialNumber,
    required String category,
    required double valueTzs,
    String? storageLocationNote,
    AssetTrackingType? trackingType,
    AssetClass? assetClass,
    Map<String, dynamic>? classAttributes,
    int? totalQuantity,
    double? salvageValueTzs,
    int? usefulLifeMonths,
  }) async {
    final idx = assets.indexWhere((a) =>
        a.id == assetId ||
        a.shortTag.toUpperCase() == assetId.toUpperCase() ||
        a.code.toUpperCase() == assetId.toUpperCase());
    if (idx == -1) return false;

    final old = assets[idx];
    final qty = (totalQuantity != null && totalQuantity >= 1) ? totalQuantity : old.totalQuantity;
    final sNum = (serialNumber == null || serialNumber.trim().isEmpty) ? 'N/A' : serialNumber.trim();

    final updated = old.copyWith(
      name: name.trim(),
      serialNumber: sNum,
      category: category,
      valueTzs: valueTzs,
      currentBookValueTzs: (valueTzs - old.accumulatedDepreciationTzs).clamp(0.0, valueTzs),
      storageLocationNote: storageLocationNote?.trim(),
      trackingType: trackingType ?? old.trackingType,
      assetClass: assetClass ?? old.assetClass,
      classAttributes: classAttributes ?? old.classAttributes,
      totalQuantity: (trackingType ?? old.trackingType) == AssetTrackingType.bulkQuantity ? qty : 1,
      availableQuantity: (trackingType ?? old.trackingType) == AssetTrackingType.bulkQuantity
          ? (old.availableQuantity + (qty - old.totalQuantity)).clamp(0, qty)
          : old.availableQuantity,
      salvageValueTzs: salvageValueTzs ?? old.salvageValueTzs,
      usefulLifeMonths: usefulLifeMonths ?? old.usefulLifeMonths,
    );

    assets[idx] = updated;
    notifyListeners();

    // Call live backend API to persist update
    if (ApiService.hasActiveSession) {
      try {
        await ApiService.updateAsset(
          assetId: old.id,
          name: name.trim(),
          serialNumber: sNum,
          category: category,
          valueTzs: valueTzs,
          storageLocationNote: storageLocationNote?.trim(),
          trackingType: (trackingType ?? old.trackingType) == AssetTrackingType.bulkQuantity
              ? 'bulkQuantity'
              : 'serialized',
          assetClass: (assetClass ?? old.assetClass).index,
          classAttributes: classAttributes ?? old.classAttributes,
          totalQuantity: (trackingType ?? old.trackingType) == AssetTrackingType.bulkQuantity ? qty : 1,
          salvageValueTzs: salvageValueTzs ?? old.salvageValueTzs,
          usefulLifeMonths: usefulLifeMonths ?? old.usefulLifeMonths,
        );
      } catch (_) {}
    }

    return true;
  }

  bool dispatchAsset({
    required String assetId,
    required String custodianName,
    required String purpose, // 'GigOrProject', 'PersonalWorkTool', 'FacilityArea', 'InterCompanyLending'
    String? projectName,
    int quantity = 1,
    String? notes,
    String? borrowingBusinessUnitId,
    String? borrowingBusinessUnitName,
    DateTime? expectedReturnDate,
    String? waybillNumber,
    String? durationLabel,
  }) {
    final idx = assets.indexWhere((a) => a.id == assetId || a.shortTag.toUpperCase() == assetId.toUpperCase() || a.code.toUpperCase() == assetId.toUpperCase());
    if (idx == -1) return false;

    final asset = assets[idx];
    final qty = quantity < 1 ? 1 : quantity;
    final isLoan = purpose == 'InterCompanyLending';
    final isLongTerm = purpose == 'PersonalWorkTool' || purpose == 'FacilityArea';
    final dueUtc = isLongTerm ? null : expectedReturnDate;

    if (asset.trackingType == AssetTrackingType.serialized) {
      if (asset.availableQuantity < 1) return false;
      final newStatus = isLoan
          ? 'Inter-Company Loan'
          : (purpose == 'PersonalWorkTool' ? 'Personal Custody' : 'On Location (Gig)');
      assets[idx] = asset.copyWith(
        status: newStatus,
        availableQuantity: 0,
        assignedTo: custodianName,
        currentPurpose: purpose,
        currentProjectName: projectName,
        currentDueReturnAtUtc: dueUtc,
        isLongTermCustody: isLongTerm,
        loanedToBusinessUnitId: isLoan ? borrowingBusinessUnitId : null,
        loanedToBusinessUnitName: isLoan ? borrowingBusinessUnitName : null,
      );
    } else {
      if (asset.availableQuantity < qty) return false;
      final rem = asset.availableQuantity - qty;
      assets[idx] = asset.copyWith(
        availableQuantity: rem,
        status: rem == 0 ? (isLoan ? 'Inter-Company Loan' : 'In Use') : 'Available',
        assignedTo: custodianName,
        currentPurpose: purpose,
        currentProjectName: projectName,
        currentDueReturnAtUtc: dueUtc,
        isLongTermCustody: isLongTerm,
        loanedToBusinessUnitId: isLoan ? borrowingBusinessUnitId : null,
        loanedToBusinessUnitName: isLoan ? borrowingBusinessUnitName : null,
      );
    }

    final passNum = waybillNumber ?? 'WB-${DateTime.now().year}-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';

    assetCheckoutHistory.insert(
      0,
      AssetCheckoutRecord(
        id: 'LOG-${DateTime.now().millisecondsSinceEpoch}',
        assetCode: asset.code,
        shortTag: asset.displayTag,
        assetName: asset.name,
        quantity: qty,
        purpose: purpose,
        projectName: projectName,
        custodianName: custodianName,
        dispatchedAt: DateTime.now(),
        borrowingBusinessUnitId: borrowingBusinessUnitId,
        borrowingBusinessUnitName: borrowingBusinessUnitName,
        expectedReturnDate: dueUtc,
        waybillNumber: passNum,
        isLongTermCustody: isLongTerm,
        durationLabel: isLongTerm ? 'Long-Term' : durationLabel,
      ),
    );

    // Reconcile and link matching approved asset request for this custodian and asset
    final reqIdx = assetRequests.indexWhere((r) =>
        (r.assetId == asset.id || r.assetName.toLowerCase() == asset.name.toLowerCase()) &&
        r.status.toLowerCase() == 'approved');
    if (reqIdx != -1) {
      final oldReq = assetRequests[reqIdx];
      assetRequests[reqIdx] = AssetRequest(
        id: oldReq.id,
        requestCode: oldReq.requestCode,
        assetId: oldReq.assetId,
        businessUnitId: oldReq.businessUnitId,
        businessUnitName: oldReq.businessUnitName,
        officeLocation: oldReq.officeLocation,
        requesterName: oldReq.requesterName,
        requesterInitials: oldReq.requesterInitials,
        department: oldReq.department,
        assetName: oldReq.assetName,
        dates: oldReq.dates,
        startDate: oldReq.startDate,
        endDate: oldReq.endDate,
        businessPurpose: oldReq.businessPurpose,
        assetValue: oldReq.assetValue,
        valueTier: oldReq.valueTier,
        status: 'Checked Out',
        waybillNumber: passNum,
      );
    }

    notifyListeners();

    // Local-First: Persist to PostgreSQL if online, or queue into disk outbox if offline/failing
    int purposeCode = 0;
    if (purpose == 'PersonalWorkTool') purposeCode = 1;
    if (purpose == 'FacilityArea') purposeCode = 2;
    if (purpose == 'InterCompanyLending') purposeCode = 3;

    final custodian = employees.firstWhere(
      (e) => e.name.toLowerCase().contains(custodianName.toLowerCase().split(' ').first),
      orElse: () => employees.isNotEmpty
          ? employees.first
          : EmployeeAccount(
              id: '11111111-1111-1111-1111-111111111111',
              code: 'EMP-GEN',
              name: 'Staff',
              roleTitle: 'Staff',
              department: 'General',
              lastLogin: 'Never',
              status: 'Active',
            ),
    );

    final dispatchPayload = {
      'assetTagOrCode': asset.displayTag,
      'custodianUserId': custodian.id,
      'purpose': purposeCode,
      'projectName': projectName,
      'quantity': qty,
      'dispatchNotes': notes,
      if (dueUtc != null) 'expectedReturnAtUtc': dueUtc.toUtc().toIso8601String(),
      if (isLongTerm || durationLabel != null)
        'durationLabel': isLongTerm ? 'Long-Term' : durationLabel,
    };

    if (ApiService.hasActiveSession) {
      unawaited(ApiService.dispatchAsset(
        assetTagOrCode: asset.displayTag,
        custodianUserId: custodian.id,
        purpose: purposeCode,
        projectName: projectName,
        quantity: qty,
        dispatchNotes: notes,
        expectedReturnAtUtc: dueUtc,
        durationLabel: isLongTerm ? 'Long-Term' : durationLabel,
      ).then((res) {
        if (res != null) {
          syncAllLiveDataFromApi();
        } else {
          OfflineSyncQueue().enqueue(OfflineActionType.dispatch, dispatchPayload);
        }
      }).catchError((_) {
        OfflineSyncQueue().enqueue(OfflineActionType.dispatch, dispatchPayload);
      }));
    } else {
      OfflineSyncQueue().enqueue(OfflineActionType.dispatch, dispatchPayload);
    }

    return true;
  }

  /// Batch dispatches an entire manifest of assets staged for a concert/gig/lending
  int dispatchManifestBatch({
    required List<ManifestStagedItem> items,
    required String custodianName,
    required String purpose,
    String? projectName,
    String? borrowingBusinessUnitId,
    String? borrowingBusinessUnitName,
    DateTime? expectedReturnDate,
    String? waybillNumber,
    String? durationLabel,
  }) {
    int dispatchedCount = 0;
    final passNum = waybillNumber ?? 'WB-${DateTime.now().year}-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';
    for (final staged in items) {
      final success = dispatchAsset(
        assetId: staged.asset.id,
        custodianName: custodianName,
        purpose: purpose,
        projectName: projectName,
        quantity: staged.quantity,
        notes: staged.notes,
        borrowingBusinessUnitId: borrowingBusinessUnitId,
        borrowingBusinessUnitName: borrowingBusinessUnitName,
        expectedReturnDate: expectedReturnDate,
        waybillNumber: passNum,
        durationLabel: durationLabel,
      );
      if (success) dispatchedCount++;
    }
    return dispatchedCount;
  }

  bool checkInAsset({
    required String assetId,
    int quantityReturned = 1,
    bool isDamaged = false,
    String? damageNotes,
    double? estimatedRepairCostTzs,
  }) {
    final idx = assets.indexWhere((a) => a.id == assetId || a.shortTag.toUpperCase() == assetId.toUpperCase() || a.code.toUpperCase() == assetId.toUpperCase());
    if (idx == -1) return false;

    final asset = assets[idx];
    final qty = quantityReturned < 1 ? 1 : quantityReturned;

    if (asset.trackingType == AssetTrackingType.serialized) {
      if (isDamaged) {
        assets[idx] = asset.copyWith(
          status: 'Workshop Repair',
          availableQuantity: 0,
          assignedTo: null,
          currentPurpose: null,
          currentProjectName: null,
          loanedToBusinessUnitId: null,
          loanedToBusinessUnitName: null,
          damagePendingAssessment: true,
          pendingRepairNotes: damageNotes ?? 'Front inspection flagged damage',
          conditionNotes: damageNotes,
        );
      } else {
        assets[idx] = asset.copyWith(
          status: 'Available',
          availableQuantity: 1,
          assignedTo: null,
          currentPurpose: null,
          currentProjectName: null,
          loanedToBusinessUnitId: null,
          loanedToBusinessUnitName: null,
          damagePendingAssessment: false,
          pendingRepairNotes: null,
        );
      }
    } else {
      final newAvail = (asset.availableQuantity + qty).clamp(0, asset.totalQuantity);
      assets[idx] = asset.copyWith(
        availableQuantity: newAvail,
        status: isDamaged ? 'Workshop Repair' : 'Available',
        loanedToBusinessUnitId: null,
        loanedToBusinessUnitName: null,
        damagePendingAssessment: isDamaged,
        pendingRepairNotes: isDamaged ? damageNotes : null,
      );
    }

    // Update log
    final logIdx = assetCheckoutHistory.indexWhere((l) => (l.assetCode == asset.code || l.shortTag == asset.displayTag) && l.returnedAt == null);
    if (logIdx != -1) {
      final old = assetCheckoutHistory[logIdx];
      assetCheckoutHistory[logIdx] = AssetCheckoutRecord(
        id: old.id,
        assetCode: old.assetCode,
        shortTag: old.shortTag,
        assetName: old.assetName,
        quantity: old.quantity,
        purpose: old.purpose,
        projectName: old.projectName,
        custodianName: old.custodianName,
        dispatchedAt: old.dispatchedAt,
        returnedAt: DateTime.now(),
        isDamaged: isDamaged,
        damageNotes: damageNotes,
        repairCostTzs: estimatedRepairCostTzs,
      );
    }

    // Reconcile and mark matching checked-out asset request as Returned
    final reqIdx = assetRequests.indexWhere((r) =>
        (r.assetId == asset.id || r.assetName.toLowerCase() == asset.name.toLowerCase()) &&
        r.status.toLowerCase() == 'checked out');
    if (reqIdx != -1) {
      final oldReq = assetRequests[reqIdx];
      assetRequests[reqIdx] = AssetRequest(
        id: oldReq.id,
        requestCode: oldReq.requestCode,
        assetId: oldReq.assetId,
        businessUnitId: oldReq.businessUnitId,
        businessUnitName: oldReq.businessUnitName,
        officeLocation: oldReq.officeLocation,
        requesterName: oldReq.requesterName,
        requesterInitials: oldReq.requesterInitials,
        department: oldReq.department,
        assetName: oldReq.assetName,
        dates: oldReq.dates,
        startDate: oldReq.startDate,
        endDate: oldReq.endDate,
        businessPurpose: oldReq.businessPurpose,
        assetValue: oldReq.assetValue,
        valueTier: oldReq.valueTier,
        status: 'Returned',
        waybillNumber: oldReq.waybillNumber,
      );
    }

    notifyListeners();

    // Local-First: Persist to PostgreSQL if online, or queue into disk outbox if offline/failing
    final checkinPayload = {
      'assetTagOrCode': asset.displayTag,
      'storeKeeperUserId': ApiService.currentUserId ?? '00000000-0000-0000-0000-000000000000',
      'quantityReturned': qty,
      'isDamaged': isDamaged,
      'damageNotes': damageNotes,
      'estimatedCostTzs': estimatedRepairCostTzs ?? 0.0,
    };

    if (ApiService.hasActiveSession) {
      unawaited(ApiService.checkInAsset(
        assetTagOrCode: asset.displayTag,
        storeKeeperUserId: ApiService.currentUserId ?? '00000000-0000-0000-0000-000000000000',
        quantityReturned: qty,
        isDamaged: isDamaged,
        damageNotes: damageNotes,
        estimatedCostTzs: estimatedRepairCostTzs,
      ).then((res) {
        if (res != null) {
          syncAllLiveDataFromApi();
        } else {
          OfflineSyncQueue().enqueue(OfflineActionType.checkin, checkinPayload);
        }
      }).catchError((_) {
        OfflineSyncQueue().enqueue(OfflineActionType.checkin, checkinPayload);
      }));
    } else {
      OfflineSyncQueue().enqueue(OfflineActionType.checkin, checkinPayload);
    }

    return true;
  }

  /// Directly checks in an individual AssetRequest and updates inventory
  bool checkInAssetRequest(String requestId, {bool isDamaged = false, String? damageNotes, double? repairCost}) {
    final idx = assetRequests.indexWhere((r) => r.id == requestId);
    if (idx == -1) return false;
    final req = assetRequests[idx];

    final matchedAsset = assets.where((a) =>
        (req.assetId != null && a.id == req.assetId) ||
        a.name.toLowerCase().contains(req.assetName.toLowerCase()) ||
        req.assetName.toLowerCase().contains(a.name.toLowerCase())).firstOrNull;

    if (matchedAsset != null) {
      checkInAsset(
        assetId: matchedAsset.id,
        quantityReturned: 1,
        isDamaged: isDamaged,
        damageNotes: damageNotes,
        estimatedRepairCostTzs: repairCost,
      );
    }

    req.status = 'Returned';
    _locallyReturnedRequestIds.add(req.id);
    _locallyReturnedRequestIds.add(req.requestCode);
    _locallyCheckedOutRequestIds.remove(req.id);
    _locallyCheckedOutRequestIds.remove(req.requestCode);
    _locallyApprovedRequestIds.remove(req.id);
    _locallyApprovedRequestIds.remove(req.requestCode);
    unawaited(_persistRequisitionStatuses());

    if (ApiService.hasActiveSession) {
      unawaited(ApiService.checkinAssetRequest(requestId: req.id));
    }

    notifyListeners();
    return true;
  }

  /// Bulk returns all active dispatches for a specific gig or project
  int bulkCheckInGig(String projectName, {bool markAllIntact = true, List<String>? damagedAssetIds, String? damageNotes}) {
    final activeForGig = assetCheckoutHistory
        .where((h) => h.projectName == projectName && h.returnedAt == null)
        .toList();

    int returnedCount = 0;
    for (final record in activeForGig) {
      final isDamaged = !markAllIntact && (damagedAssetIds?.contains(record.shortTag) == true || damagedAssetIds?.contains(record.assetCode) == true);
      final success = checkInAsset(
        assetId: record.shortTag,
        quantityReturned: record.quantity,
        isDamaged: isDamaged,
        damageNotes: isDamaged ? (damageNotes ?? 'Damaged during $projectName') : null,
      );
      if (success) returnedCount++;
    }
    return returnedCount;
  }

  bool settleRepairInvoice({
    required String assetId,
    required double repairCostTzs,
    required String invoiceRef,
    String? notes,
  }) {
    final idx = assets.indexWhere((a) => a.id == assetId || a.shortTag.toUpperCase() == assetId.toUpperCase() || a.code.toUpperCase() == assetId.toUpperCase());
    if (idx == -1) return false;

    final asset = assets[idx];
    final cumulative = (asset.totalLifetimeRepairCostTzs ?? 0.0) + repairCostTzs;
    assets[idx] = asset.copyWith(
      status: 'Available',
      availableQuantity: asset.trackingType == AssetTrackingType.serialized ? 1 : asset.availableQuantity,
      damagePendingAssessment: false,
      pendingRepairNotes: null,
      lastRepairCostTzs: repairCostTzs,
      lastRepairInvoiceRef: invoiceRef,
      totalLifetimeRepairCostTzs: cumulative,
      conditionNotes: notes ?? 'Repaired & verified: Invoice #$invoiceRef',
    );

    notifyListeners();

    // Call live backend API (POST /api/v1/assets/{tag}/settle-repair) to persist to PostgreSQL database
    if (ApiService.hasActiveSession) {
      try {
        unawaited(ApiService.settleRepairInvoice(
          tagOrCode: asset.displayTag,
          actualRepairCostTzs: repairCostTzs,
          invoiceRef: invoiceRef,
          notes: notes,
        ).then((res) {
          if (res != null) {
            syncAllLiveDataFromApi();
          }
        }));
      } catch (_) {}
    }

    return true;
  }

  /// Logs completion of a preventive maintenance procedure
  void logPreventiveMaintenance({
    required String assetId,
    required String taskDescription,
    required String technicianName,
    required double costTzs,
    DateTime? nextServiceDueDate,
    String? invoiceRef,
  }) {
    final idx = assets.indexWhere((a) => a.id == assetId || a.shortTag.toUpperCase() == assetId.toUpperCase() || a.code.toUpperCase() == assetId.toUpperCase());
    if (idx != -1) {
      final a = assets[idx];
      final currentDrag = (a.totalLifetimeRepairCostTzs ?? 0.0) + costTzs;
      assets[idx] = a.copyWith(
        lastServiceDate: DateTime.now(),
        nextServiceDueDate: nextServiceDueDate ?? DateTime.now().add(Duration(days: a.serviceIntervalDays ?? 90)),
        totalLifetimeRepairCostTzs: currentDrag,
      );

      _preventiveMaintenanceLogs.insert(
        0,
        PreventiveMaintenanceLog(
          id: 'PM-${DateTime.now().millisecondsSinceEpoch}',
          assetId: a.id,
          assetName: a.name,
          assetTag: a.displayTag,
          scheduledDate: DateTime.now(),
          completedDate: DateTime.now(),
          taskDescription: taskDescription,
          technicianName: technicianName,
          costTzs: costTzs,
          status: 'Completed',
          invoiceRef: invoiceRef,
        ),
      );
      notifyListeners();

      if (ApiService.hasActiveSession) {
        try {
          unawaited(ApiService.logAssetMaintenance(
            assetId: a.id,
            taskDescription: taskDescription,
            technicianName: technicianName,
            costTzs: costTzs,
            nextServiceDueDate: nextServiceDueDate,
            invoiceRef: invoiceRef,
          ).then((res) {
            if (res != null) {
              syncAllLiveDataFromApi();
            }
          }));
        } catch (_) {}
      }
    }
  }

  /// Retires or decommissions an asset from active fleet
  Future<bool> retireAsset(String assetId, {String? reason}) async {
    final idx = assets.indexWhere((a) => a.id == assetId || a.shortTag.toUpperCase() == assetId.toUpperCase() || a.code.toUpperCase() == assetId.toUpperCase());
    if (idx == -1) return false;
    final a = assets[idx];
    assets[idx] = a.copyWith(
      status: 'Retired',
      availableQuantity: 0,
      conditionNotes: reason != null ? 'Retired/Decommissioned: $reason' : 'Retired from service',
    );
    notifyListeners();

    if (ApiService.hasActiveSession) {
      try {
        final res = await ApiService.retireAsset(assetId: a.id, reason: reason);
        if (res) {
          syncAllLiveDataFromApi();
        }
      } catch (_) {}
    }
    return true;
  }

  /// Schedules a future preventive maintenance task
  void schedulePreventiveMaintenance({
    required String assetId,
    required String taskDescription,
    required DateTime scheduledDate,
    required String technicianName,
  }) {
    final idx = assets.indexWhere((a) => a.id == assetId || a.shortTag.toUpperCase() == assetId.toUpperCase() || a.code.toUpperCase() == assetId.toUpperCase());
    if (idx != -1) {
      final a = assets[idx];
      assets[idx] = a.copyWith(nextServiceDueDate: scheduledDate);
      _preventiveMaintenanceLogs.insert(
        0,
        PreventiveMaintenanceLog(
          id: 'PM-${DateTime.now().millisecondsSinceEpoch}',
          assetId: a.id,
          assetName: a.name,
          assetTag: a.displayTag,
          scheduledDate: scheduledDate,
          taskDescription: taskDescription,
          technicianName: technicianName,
          status: 'Scheduled',
        ),
      );
      notifyListeners();
    }
  }

  AssetItem? lookupAssetByScan(String query) {
    final q = query.trim().toUpperCase();
    if (q.isEmpty) return null;
    try {
      return assets.firstWhere((a) =>
        a.shortTag.toUpperCase() == q ||
        a.code.toUpperCase() == q ||
        a.serialNumber.toUpperCase() == q);
    } catch (_) {
      return null;
    }
  }

  // Bar Stock & Dispensing
  final List<BarProduct> barProducts = [];

  final List<BarOrderTicket> orderTickets = [];

  void addOrderTicket(String table, List<String> items) {
    orderTickets.insert(
      0,
      BarOrderTicket(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        orderCode: 'ORD-${1885 + orderTickets.length}',
        tableNumber: table,
        waiterName: currentPersona.name,
        timeAgo: 'Just now',
        items: items,
      ),
    );
    notifyListeners();
  }

  void completeOrderTicket(String id) {
    final ticket = orderTickets.firstWhere((t) => t.id == id);
    ticket.isCompleted = true;
    notifyListeners();
  }

  bool isBlindAuditRevealed = false;
  void revealBlindAudit() {
    isBlindAuditRevealed = true;
    notifyListeners();
  }

  // GRN Approvals
  final List<GrnRecord> grns = [];

  void approveGrn(String id) {
    grns.firstWhere((g) => g.id == id).status = 'Approved';
    notifyListeners();
  }

  void rejectGrn(String id) {
    grns.firstWhere((g) => g.id == id).status = 'Rejected';
    notifyListeners();
  }

  // Invoicing (Clean Real State)
  final List<InvoiceRecord> invoices = [];

  // Users & Access with Multi-Business & Holding Queue (empty in production release builds; hydrated from PostgreSQL)
  final List<EmployeeAccount> employees = const bool.fromEnvironment('dart.vm.product')
      ? <EmployeeAccount>[]
      : [
          EmployeeAccount(
            id: '0b5f3394-3c11-447c-87d5-940555df472f',
            code: 'EMP-000',
            name: 'Joseph Mutayoba',
            email: 'josephmutayoba662@gmail.com',
            roleTitle: 'Managing Director / Owner',
            department: 'Executive Governance',
            lastLogin: 'Active now',
            status: 'Active',
            accountStatus: AccountStatus.active,
            scope: UserScope.global,
            businessUnitName: 'Magique Group Holding',
            officeLocation: 'Group HQ, Masaki',
          ),
        ];

  void toggleEmployeeStatus(String id) {
    final emp = employees.firstWhere((e) => e.id == id);
    emp.status = emp.status == 'Active' ? 'Locked' : 'Active';

    securityAuditLogs.insert(
      0,
      SecurityAuditEntry(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        timestamp: DateTime.now(),
        actorName: currentPersona.name,
        actorEmployeeCode: currentPersona.initials,
        action: emp.status == 'Locked' ? 'ADMIN_LOCK_USER' : 'ADMIN_UNLOCK_USER',
        category: 'IAM_ACCESS',
        resource: 'EmployeeAccount',
        resourceId: emp.code,
        businessUnitName: currentBusinessUnit.name,
        ipAddress: '127.0.0.1',
        isSuccess: true,
      ),
    );

    notifyListeners();
  }

  void activateEmployee(String id, String officialCode, String assignedRoleTitle, String businessUnitId) {
    final emp = employees.firstWhere((e) => e.id == id);
    final bu = businessUnits.firstWhere((b) => b.id == businessUnitId);
    final index = employees.indexOf(emp);
    employees[index] = EmployeeAccount(
      id: emp.id,
      code: officialCode,
      name: emp.name,
      roleTitle: assignedRoleTitle,
      department: emp.department,
      lastLogin: 'Activated just now',
      status: 'Active',
      accountStatus: AccountStatus.active,
      scope: UserScope.businessUnit,
      businessUnitId: bu.id,
      businessUnitName: bu.name,
      officeLocation: bu.officeLocation,
    );

    securityAuditLogs.insert(
      0,
      SecurityAuditEntry(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        timestamp: DateTime.now(),
        actorName: currentPersona.name,
        actorEmployeeCode: currentPersona.initials,
        action: 'ACTIVATE_ACCOUNT',
        category: 'IAM_ACCESS',
        resource: 'EmployeeAccount',
        resourceId: officialCode,
        businessUnitName: bu.name,
        ipAddress: '127.0.0.1',
        isSuccess: true,
      ),
    );

    notifyListeners();
  }

  void unlockEmployee(String id) {
    final emp = employees.firstWhere((e) => e.id == id);
    final index = employees.indexOf(emp);
    employees[index] = EmployeeAccount(
      id: emp.id,
      code: emp.code,
      name: emp.name,
      roleTitle: emp.roleTitle,
      department: emp.department,
      lastLogin: emp.lastLogin,
      status: 'Active',
      accountStatus: AccountStatus.active,
      pinResetDue: false,
      scope: emp.scope,
      businessUnitId: emp.businessUnitId,
      businessUnitName: emp.businessUnitName,
      officeLocation: emp.officeLocation,
    );

    securityAuditLogs.insert(
      0,
      SecurityAuditEntry(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        timestamp: DateTime.now(),
        actorName: currentPersona.name,
        actorEmployeeCode: currentPersona.initials,
        action: 'ADMIN_UNLOCK_USER',
        category: 'IAM_ACCESS',
        resource: 'EmployeeAccount',
        resourceId: emp.code,
        businessUnitName: currentBusinessUnit.name,
        ipAddress: '127.0.0.1',
        isSuccess: true,
      ),
    );

    notifyListeners();
  }

  // Live Forensic Security Audit Trail
  final List<SecurityAuditEntry> securityAuditLogs = [];

  void updateEmployeeCapabilities(String id, Set<UserCapability> capabilities) {
    final emp = employees.firstWhere((e) => e.id == id);
    emp.customCapabilities = Set.from(capabilities);

    securityAuditLogs.insert(
      0,
      SecurityAuditEntry(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        timestamp: DateTime.now(),
        actorName: currentPersona.name,
        actorEmployeeCode: currentPersona.initials,
        action: 'PERMISSIONS_MODIFIED',
        category: 'IAM',
        resource: 'User',
        resourceId: emp.id,
        businessUnitName: emp.businessUnitName ?? 'Holding',
        ipAddress: '192.168.1.1',
        isSuccess: true,
      ),
    );

    notifyListeners();
  }

  Future<void> updateEmployeeStaff({
    required String id,
    String? roleTitle,
    UserScope? scope,
    String? department,
    String? officeLocation,
    String? businessUnitId,
    List<String>? authorizedModules,
  }) async {
    final idx = employees.indexWhere((e) => e.id == id);
    if (idx != -1) {
      final emp = employees[idx];
      String? bName = emp.businessUnitName;
      if (businessUnitId != null) {
        final bMatch = businessUnits.where((b) => b.id == businessUnitId);
        if (bMatch.isNotEmpty) bName = bMatch.first.name;
      }
      employees[idx] = EmployeeAccount(
        id: emp.id,
        code: emp.code,
        name: emp.name,
        email: emp.email,
        roleTitle: roleTitle ?? emp.roleTitle,
        department: department ?? emp.department,
        lastLogin: emp.lastLogin,
        status: emp.status,
        accountStatus: emp.accountStatus,
        pinResetDue: emp.pinResetDue,
        scope: scope ?? emp.scope,
        businessUnitId: businessUnitId ?? emp.businessUnitId,
        businessUnitName: bName,
        officeLocation: officeLocation ?? emp.officeLocation,
        customCapabilities: emp.customCapabilities,
      );
      notifyListeners();
    }

    if (ApiService.hasActiveSession) {
      try {
        final res = await ApiService.updateStaff(
          userId: id,
          role: roleTitle,
          scope: scope?.name,
          department: department,
          officeLocation: officeLocation,
          businessUnitId: businessUnitId,
        );
        if (res['success'] == true) {
          syncAllLiveDataFromApi();
        }
      } catch (_) {}
    }
  }

  void refresh() => notifyListeners();
}
