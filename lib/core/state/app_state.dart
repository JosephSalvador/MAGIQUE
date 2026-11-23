import 'package:flutter/material.dart';
import '../models/app_models.dart';

enum AppLanguage {
  english,
  swahili,
}

class AppState extends ChangeNotifier {
  bool _isLoggedIn = true;
  bool get isLoggedIn => _isLoggedIn;

  UserRole _currentRole = UserRole.managingDirector;
  UserRole get currentRole => _currentRole;

  AppLanguage _currentLanguage = AppLanguage.english;
  AppLanguage get currentLanguage => _currentLanguage;
  bool get isSwahili => _currentLanguage == AppLanguage.swahili;
  bool get isEnglish => _currentLanguage == AppLanguage.english;

  void setLanguage(AppLanguage lang) {
    if (_currentLanguage != lang) {
      _currentLanguage = lang;
      notifyListeners();
    }
  }

  void toggleLanguage() {
    _currentLanguage = _currentLanguage == AppLanguage.english ? AppLanguage.swahili : AppLanguage.english;
    notifyListeners();
  }

  AppModule _activeModule = AppModule.systemHub;
  AppModule get activeModule => _activeModule;

  int _subScreenIndex = 0;
  int get subScreenIndex => _subScreenIndex;

  // Multi-Business Scoping: Owner can view All Businesses (null) or filter by subsidiary
  String? _selectedBusinessUnitId;
  String? get selectedBusinessUnitId => _selectedBusinessUnitId;

  void selectBusinessUnit(String? unitId) {
    _selectedBusinessUnitId = unitId;
    notifyListeners();
  }

  // Registered Companies / Offices (Mutable to allow registering new companies)
  final List<BusinessUnit> _businessUnits = [
    const BusinessUnit(
      id: '11111111-1111-1111-1111-111111111111',
      code: 'MQ-MEDIA',
      name: 'Magique Media & Film Studios Ltd',
      businessType: 'Production & Creative',
      officeLocation: 'Masaki Creative Hub, Dar es Salaam',
      tinNumber: '145-882-901',
      vrnNumber: '40-228193-X',
      totalAssetsCount: 5,
      totalAssetValueTzs: 90400000,
    ),
    const BusinessUnit(
      id: '22222222-2222-2222-2222-222222222222',
      code: 'MQ-LOUNGE',
      name: 'Magique Luxury Lounge Ltd',
      businessType: 'Hospitality & Beverage',
      officeLocation: 'Oysterbay Promenade, Dar es Salaam',
      tinNumber: '145-882-902',
      vrnNumber: '40-228194-Y',
      totalAssetsCount: 3,
      totalAssetValueTzs: 56600000,
    ),
    const BusinessUnit(
      id: '33333333-3333-3333-3333-333333333333',
      code: 'MQ-EVENTS',
      name: 'Magique Events & Sound Ltd',
      businessType: 'Stage, Sound & Lighting',
      officeLocation: 'Mikocheni Industrial Park, Dar es Salaam',
      tinNumber: '145-882-903',
      vrnNumber: '40-228195-Z',
      totalAssetsCount: 2,
      totalAssetValueTzs: 45200000,
    ),
  ];

  List<BusinessUnit> get businessUnits => List.unmodifiable(_businessUnits);

  void registerBusinessUnit({
    required String name,
    required String code,
    required String businessType,
    required String officeLocation,
    String? tinNumber,
    String? vrnNumber,
  }) {
    final newUnit = BusinessUnit(
      id: 'bu-${DateTime.now().millisecondsSinceEpoch}',
      code: code.trim().toUpperCase(),
      name: name.trim(),
      businessType: businessType.trim(),
      officeLocation: officeLocation.trim(),
      tinNumber: tinNumber?.trim(),
      vrnNumber: vrnNumber?.trim(),
      totalAssetsCount: 0,
      totalAssetValueTzs: 0.0,
    );
    _businessUnits.add(newUnit);

    // Audit log entry
    securityAuditLogs.insert(
      0,
      SecurityAuditEntry(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        timestamp: DateTime.now(),
        actorName: currentPersona.name,
        actorEmployeeCode: currentPersona.initials,
        action: 'COMPANY_REGISTERED',
        category: 'GOVERNANCE',
        resource: 'BusinessUnit',
        resourceId: newUnit.id,
        businessUnitName: newUnit.name,
        ipAddress: '192.168.1.1',
        isSuccess: true,
      ),
    );

    notifyListeners();
  }

  final Map<UserRole, RolePersona> personas = {
    // 1. Group Owner / Managing Director: Global Consolidated Scope
    UserRole.managingDirector: const RolePersona(
      role: UserRole.managingDirector,
      title: 'Managing Director / Owner',
      name: 'Amara Mushi',
      initials: 'AM',
      email: 'amara@magicalnetwork.co.tz',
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
        AppModule.usersAccess,
        AppModule.settings,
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
      authorizedModules: [
        AppModule.systemHub,
        AppModule.barInventory,
        AppModule.settings,
      ],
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
        AppModule.usersAccess,
        AppModule.settings,
      ],
    ),
  };

  RolePersona? _customPersona;
  RolePersona get currentPersona => _customPersona ?? personas[_currentRole]!;

  void loginWithUserData(Map<String, dynamic> userData) {
    _isLoggedIn = true;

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
    _customPersona = RolePersona(
      role: mappedRole,
      title: userData['roleTitle'] ?? 'Enterprise Staff',
      name: userData['fullName'] ?? 'Enterprise User',
      initials: userData['initials'] ?? 'EU',
      email: userData['email'] ?? '',
      department: userData['department'] ?? 'General',
      authorizedModules: authModules.isNotEmpty ? authModules : (personas[mappedRole]?.authorizedModules ?? const [AppModule.systemHub]),
      accountStatus: mappedStatus,
      scope: (userData['scope'] == 0 || userData['scope'] == 'Global') ? UserScope.global : UserScope.businessUnit,
      businessUnitId: userData['businessUnitId']?.toString(),
      businessUnitName: userData['businessUnitName'] ?? 'Magique Group Holding',
      officeLocation: userData['officeLocation'] ?? 'Masaki Creative Hub',
    );

    // If active module is not in authorized list, select first available
    if (!_customPersona!.authorizedModules.contains(_activeModule)) {
      _activeModule = _customPersona!.authorizedModules.isNotEmpty
          ? _customPersona!.authorizedModules.first
          : AppModule.systemHub;
    }

    notifyListeners();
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

  void logout() {
    _isLoggedIn = false;
    _customPersona = null;
    notifyListeners();
  }

  void switchRole(UserRole role) {
    _currentRole = role;
    if (!currentPersona.authorizedModules.contains(_activeModule)) {
      _activeModule = currentPersona.authorizedModules.contains(AppModule.systemHub)
          ? AppModule.systemHub
          : (currentPersona.authorizedModules.isNotEmpty ? currentPersona.authorizedModules.first : AppModule.systemHub);
    }
    _subScreenIndex = 0;
    notifyListeners();
  }

  void navigateToModule(AppModule module) {
    if (currentPersona.authorizedModules.contains(module)) {
      _activeModule = module;
      _subScreenIndex = 0;
      notifyListeners();
    }
  }

  void setActiveModule(AppModule module) => navigateToModule(module);

  void setSubScreen(int index) {
    _subScreenIndex = index;
    notifyListeners();
  }

  // --- Seed Data & State for Modules ---

  // Preventive Maintenance & Service Ledger
  final List<PreventiveMaintenanceLog> _preventiveMaintenanceLogs = [
    PreventiveMaintenanceLog(
      id: 'PM-2026-001',
      assetId: '1',
      assetName: 'Sony Alpha A7 IV Camera',
      assetTag: 'MQ-0001',
      scheduledDate: DateTime.now().add(const Duration(days: 12)),
      taskDescription: 'Quarterly Sensor Clean & Firmware 3.01 Update',
      technicianName: 'Juma Fundi Tech',
      status: 'Scheduled',
    ),
    PreventiveMaintenanceLog(
      id: 'PM-2026-002',
      assetId: '4',
      assetName: 'Aputure LS 600d Pro LED Light',
      assetTag: 'MQ-0004',
      scheduledDate: DateTime.now().subtract(const Duration(days: 3)),
      taskDescription: 'Cooling Fan Bearing Lubrication & Lumen Benchmark',
      technicianName: 'ElectroSound Ltd',
      status: 'Overdue',
    ),
    PreventiveMaintenanceLog(
      id: 'PM-2026-003',
      assetId: '7',
      assetName: 'Shure Axient Digital Quad Receiver',
      assetTag: 'MQ-0007',
      scheduledDate: DateTime.now().subtract(const Duration(days: 45)),
      completedDate: DateTime.now().subtract(const Duration(days: 45)),
      taskDescription: 'RF Spectrum Frequency Recalibration',
      technicianName: 'Tanzania Audio Labs',
      costTzs: 350000,
      status: 'Completed',
      invoiceRef: 'INV-TAL-9912',
    ),
  ];

  List<PreventiveMaintenanceLog> get preventiveMaintenanceLogs => List.unmodifiable(_preventiveMaintenanceLogs);

  // Assets across Multiple Businesses (Serialized & Bulk Quantity with Compact Short Tags)
  final List<AssetItem> assets = [
    // --- 1. MEDIA & PRODUCTION ASSETS (Cheqroom / Rentman Model) ---
    AssetItem(
      id: '1',
      businessUnitId: '11111111-1111-1111-1111-111111111111',
      businessUnitName: 'Magique Media & Film Studios Ltd',
      officeLocation: 'Masaki Creative Hub, Dar es Salaam',
      code: 'AST-CAM-0048',
      shortTag: 'MQ-0001',
      assetClass: AssetClass.mediaAndProduction,
      trackingType: AssetTrackingType.serialized,
      name: 'Sony Alpha A7 IV Camera',
      serialNumber: 'S01-7483926-KT',
      category: 'Cameras',
      status: 'Available',
      valueTzs: 9800000,
      currentBookValueTzs: 7840000,
      salvageValueTzs: 1000000,
      usefulLifeMonths: 48,
      depreciationMethod: DepreciationMethod.straightLine,
      classAttributes: {'lensMount': 'Sony E-Mount', 'flightCase': 'Vault-A1'},
      totalQuantity: 1,
      availableQuantity: 1,
      storageLocationNote: 'Cabinet A-1 (Camera Vault)',
      conditionNotes: 'Sensor clean, includes 2x battery & cage',
      serviceIntervalDays: 90,
      nextServiceDueDate: DateTime.now().add(const Duration(days: 12)),
    ),
    AssetItem(
      id: '3',
      businessUnitId: '11111111-1111-1111-1111-111111111111',
      businessUnitName: 'Magique Media & Film Studios Ltd',
      officeLocation: 'Masaki Creative Hub, Dar es Salaam',
      code: 'AST-LNS-0031',
      shortTag: 'MQ-0003',
      assetClass: AssetClass.mediaAndProduction,
      trackingType: AssetTrackingType.serialized,
      name: 'Sony FE 24–70mm f/2.8 GM II',
      serialNumber: 'SEL-774930-L',
      category: 'Cameras',
      status: 'Workshop Repair',
      valueTzs: 5400000,
      currentBookValueTzs: 4320000,
      salvageValueTzs: 600000,
      usefulLifeMonths: 48,
      depreciationMethod: DepreciationMethod.straightLine,
      classAttributes: const {'lensMount': 'Sony E-Mount', 'flightCase': 'Lens-Kit-B'},
      totalQuantity: 1,
      availableQuantity: 0,
      damagePendingAssessment: true,
      pendingRepairNotes: 'Front element scratched on location - awaiting fundi assessment',
      conditionNotes: 'Front element scratched on location',
      totalLifetimeRepairCostTzs: 1850000,
    ),
    AssetItem(
      id: '4',
      businessUnitId: '11111111-1111-1111-1111-111111111111',
      businessUnitName: 'Magique Media & Film Studios Ltd',
      officeLocation: 'Masaki Creative Hub, Dar es Salaam',
      code: 'AST-GMB-0007',
      shortTag: 'MQ-0004',
      assetClass: AssetClass.mediaAndProduction,
      trackingType: AssetTrackingType.serialized,
      name: 'DJI Ronin RS 3 Pro Gimbal',
      serialNumber: 'DJI-204845-RS',
      category: 'Cameras',
      status: 'Maintenance',
      valueTzs: 2800000,
      currentBookValueTzs: 1960000,
      salvageValueTzs: 300000,
      usefulLifeMonths: 36,
      depreciationMethod: DepreciationMethod.straightLine,
      classAttributes: const {'flightCase': 'Gimbal-Box-1'},
      totalQuantity: 1,
      availableQuantity: 0,
      conditionNotes: 'Axis motor recalibration scheduled',
      serviceIntervalDays: 60,
      nextServiceDueDate: DateTime.now().subtract(const Duration(days: 3)),
    ),
    const AssetItem(
      id: '8',
      businessUnitId: '22222222-2222-2222-2222-222222222222',
      businessUnitName: 'Magique Luxury Lounge Ltd',
      officeLocation: 'Oysterbay Promenade, Dar es Salaam',
      code: 'AST-LNG-0003',
      shortTag: 'MQ-0008',
      assetClass: AssetClass.mediaAndProduction,
      trackingType: AssetTrackingType.serialized,
      name: 'Pioneer DJ DJM-A9 Club Mixer & CDJ Rig',
      serialNumber: 'PIO-7731-DJ',
      category: 'Instruments',
      status: 'Available',
      valueTzs: 18900000,
      currentBookValueTzs: 15120000,
      salvageValueTzs: 2500000,
      usefulLifeMonths: 48,
      depreciationMethod: DepreciationMethod.straightLine,
      classAttributes: {'flightCase': 'DJ-Roadcase-01'},
      totalQuantity: 1,
      availableQuantity: 1,
      storageLocationNote: 'DJ Booth Flight Case Rig',
      conditionNotes: 'Touring flight case, firmware v1.12',
    ),
    const AssetItem(
      id: '9',
      businessUnitId: '33333333-3333-3333-3333-333333333333',
      businessUnitName: 'Magique Events & Sound Ltd',
      officeLocation: 'Mikocheni Industrial Park, Dar es Salaam',
      code: 'AST-EVT-0001',
      shortTag: 'MQ-0009',
      assetClass: AssetClass.mediaAndProduction,
      trackingType: AssetTrackingType.serialized,
      name: 'JBL VTX A8 Dual 8-inch Line Array System',
      serialNumber: 'JBL-88019-VTX',
      category: 'Instruments',
      status: 'Available',
      valueTzs: 42000000,
      currentBookValueTzs: 33600000,
      salvageValueTzs: 6000000,
      usefulLifeMonths: 60,
      depreciationMethod: DepreciationMethod.straightLine,
      classAttributes: {'flightCase': 'Array-Cradle-A'},
      totalQuantity: 1,
      availableQuantity: 1,
      storageLocationNote: 'Sound Bay Staging Area',
      conditionNotes: 'Crown I-Tech amplification rack included',
    ),
    const AssetItem(
      id: '10',
      businessUnitId: '33333333-3333-3333-3333-333333333333',
      businessUnitName: 'Magique Events & Sound Ltd',
      officeLocation: 'Mikocheni Industrial Park, Dar es Salaam',
      code: 'AST-GTR-0012',
      shortTag: 'MQ-0010',
      assetClass: AssetClass.mediaAndProduction,
      trackingType: AssetTrackingType.serialized,
      name: 'Fender Player Stratocaster',
      serialNumber: 'FMX-881240-A',
      category: 'Instruments',
      status: 'Available',
      valueTzs: 3200000,
      currentBookValueTzs: 2560000,
      salvageValueTzs: 400000,
      usefulLifeMonths: 48,
      depreciationMethod: DepreciationMethod.straightLine,
      classAttributes: {'flightCase': 'Guitar-Hardcase-F1'},
      totalQuantity: 1,
      availableQuantity: 1,
      conditionNotes: 'Hard case included, fresh strings',
    ),

    // --- 2. IT & HARDWARE ASSETS (Snipe-IT / EZOfficeInventory Model) ---
    const AssetItem(
      id: '2',
      businessUnitId: '11111111-1111-1111-1111-111111111111',
      businessUnitName: 'Magique Media & Film Studios Ltd',
      officeLocation: 'Masaki Creative Hub, Dar es Salaam',
      code: 'AST-CPU-0019',
      shortTag: 'MQ-0002',
      assetClass: AssetClass.itAndOffice,
      trackingType: AssetTrackingType.serialized,
      name: 'MacBook Pro 16-inch M3 Max',
      serialNumber: 'C02-2291848-MP',
      category: 'Computers',
      status: 'Personal Custody',
      valueTzs: 7400000,
      currentBookValueTzs: 5920000,
      salvageValueTzs: 800000,
      usefulLifeMonths: 36,
      depreciationMethod: DepreciationMethod.straightLine,
      classAttributes: {
        'processor': 'Apple M3 Max (16-core)',
        'ram': '64 GB Unified',
        'storage': '1 TB SSD',
      },
      totalQuantity: 1,
      availableQuantity: 0,
      assignedTo: 'Baraka Peter',
      currentPurpose: 'PersonalWorkTool',
      conditionNotes: 'Assigned as primary editor workstation',
    ),
    const AssetItem(
      id: '7',
      businessUnitId: '22222222-2222-2222-2222-222222222222',
      businessUnitName: 'Magique Luxury Lounge Ltd',
      officeLocation: 'Oysterbay Promenade, Dar es Salaam',
      code: 'AST-LNG-0002',
      shortTag: 'MQ-0007',
      assetClass: AssetClass.itAndOffice,
      trackingType: AssetTrackingType.serialized,
      name: 'Dual-Screen Touch POS Terminal',
      serialNumber: 'POS-44021-TZ',
      category: 'Computers',
      status: 'In Use',
      valueTzs: 3200000,
      currentBookValueTzs: 2400000,
      salvageValueTzs: 300000,
      usefulLifeMonths: 36,
      depreciationMethod: DepreciationMethod.straightLine,
      classAttributes: {
        'processor': 'Intel Celeron J1900',
        'ram': '8 GB DDR3',
        'storage': '128 GB SSD',
      },
      totalQuantity: 1,
      availableQuantity: 0,
      assignedTo: 'Front Bar',
      currentPurpose: 'FacilityArea',
    ),

    // --- 3. MACHINERY, HOSPITALITY & CMMS ASSETS (UpKeep / Hexagon EAM Model) ---
    const AssetItem(
      id: '6',
      businessUnitId: '22222222-2222-2222-2222-222222222222',
      businessUnitName: 'Magique Luxury Lounge Ltd',
      officeLocation: 'Oysterbay Promenade, Dar es Salaam',
      code: 'AST-LNG-0001',
      shortTag: 'MQ-0006',
      assetClass: AssetClass.hospitalityAndMachinery,
      trackingType: AssetTrackingType.serialized,
      name: 'La Marzocco Linea PB Espresso Machine',
      serialNumber: 'LM-99201-IT',
      category: 'Hospitality Equipment',
      status: 'Available',
      valueTzs: 34500000,
      currentBookValueTzs: 27600000,
      salvageValueTzs: 5000000,
      usefulLifeMonths: 72,
      depreciationMethod: DepreciationMethod.straightLine,
      classAttributes: {
        'voltage': '240V / 50Hz',
        'powerWatts': '4600W',
        'boilerCapacity': '11 Liters',
      },
      totalQuantity: 1,
      availableQuantity: 1,
      storageLocationNote: 'Main Bar Counter Bay 1',
      conditionNotes: 'Calibrated boiler pressure, fully descaled',
    ),
    const AssetItem(
      id: '13',
      businessUnitId: '22222222-2222-2222-2222-222222222222',
      businessUnitName: 'Magique Luxury Lounge Ltd',
      officeLocation: 'Oysterbay Promenade, Dar es Salaam',
      code: 'AST-LNG-0004',
      shortTag: 'MQ-0011',
      assetClass: AssetClass.hospitalityAndMachinery,
      trackingType: AssetTrackingType.serialized,
      name: 'Scotsman Prodigy Plus Commercial Ice Maker',
      serialNumber: 'SCT-991204-TZ',
      category: 'Hospitality Equipment',
      status: 'Available',
      valueTzs: 14500000,
      currentBookValueTzs: 11600000,
      salvageValueTzs: 2000000,
      usefulLifeMonths: 60,
      depreciationMethod: DepreciationMethod.straightLine,
      classAttributes: {
        'voltage': '230V / 50Hz',
        'refrigerant': 'R404A',
        'dailyCapacityKg': 180,
      },
      totalQuantity: 1,
      availableQuantity: 1,
      storageLocationNote: 'Beverage Prep Vault',
      conditionNotes: 'Water filtration cartridge replaced Jan 2026',
    ),

    // --- 4. VEHICLES & FLEET ASSETS (Fleetio / EAM Model) ---
    const AssetItem(
      id: '5',
      businessUnitId: '11111111-1111-1111-1111-111111111111',
      businessUnitName: 'Magique Media & Film Studios Ltd',
      officeLocation: 'Masaki Creative Hub, Dar es Salaam',
      code: 'AST-VEH-0002',
      shortTag: 'MQ-0005',
      assetClass: AssetClass.vehiclesAndFleet,
      trackingType: AssetTrackingType.serialized,
      name: 'Toyota Hilux Production Vehicle',
      serialNumber: 'AHT-88321-CH',
      category: 'Vehicles',
      status: 'On Location (Gig)',
      valueTzs: 65000000,
      currentBookValueTzs: 52000000,
      salvageValueTzs: 15000000,
      usefulLifeMonths: 60,
      depreciationMethod: DepreciationMethod.straightLine,
      classAttributes: {
        'plateNumber': 'T 482 DXC',
        'mileageKm': 84200,
        'serviceIntervalKm': 5000,
        'fuelType': 'Diesel',
      },
      totalQuantity: 1,
      availableQuantity: 0,
      assignedTo: 'Peter John',
      currentPurpose: 'GigOrProject',
      currentProjectName: 'Mlimani City Concert',
    ),

    // --- 5. BULK, CABLES & STAGING ASSETS (Rentman / Cheqroom Model) ---
    const AssetItem(
      id: '11',
      businessUnitId: '33333333-3333-3333-3333-333333333333',
      businessUnitName: 'Magique Events & Sound Ltd',
      officeLocation: 'Mikocheni Industrial Park, Dar es Salaam',
      code: 'AST-CBL-0001',
      shortTag: 'MQ-CBL-01',
      assetClass: AssetClass.bulkAndConsumables,
      trackingType: AssetTrackingType.bulkQuantity,
      name: '10m Heavy-Duty Neutrik XLR Cables (Batch of 50)',
      serialNumber: 'BULK-NEU-XLR10',
      category: 'Cables & Staging',
      status: 'Available',
      valueTzs: 2500000,
      currentBookValueTzs: 2000000,
      salvageValueTzs: 200000,
      usefulLifeMonths: 24,
      depreciationMethod: DepreciationMethod.straightLine,
      classAttributes: {
        'batchNumber': 'BATCH-2025-Q4',
        'connectorType': 'Neutrik NC3MXX / NC3FXX',
      },
      totalQuantity: 50,
      availableQuantity: 40,
      storageLocationNote: 'Flight Case Cable Trunk #1',
      conditionNotes: '10x checked out to Mlimani City Concert truck',
    ),
    const AssetItem(
      id: '12',
      businessUnitId: '33333333-3333-3333-3333-333333333333',
      businessUnitName: 'Magique Events & Sound Ltd',
      officeLocation: 'Mikocheni Industrial Park, Dar es Salaam',
      code: 'AST-STD-0001',
      shortTag: 'MQ-STD-01',
      assetClass: AssetClass.bulkAndConsumables,
      trackingType: AssetTrackingType.bulkQuantity,
      name: 'K&M Heavy Duty Boom Microphone Stands',
      serialNumber: 'BULK-KM-21020',
      category: 'Cables & Staging',
      status: 'Available',
      valueTzs: 1800000,
      currentBookValueTzs: 1440000,
      salvageValueTzs: 150000,
      usefulLifeMonths: 36,
      depreciationMethod: DepreciationMethod.straightLine,
      classAttributes: {
        'batchNumber': 'BATCH-KM-01',
      },
      totalQuantity: 20,
      availableQuantity: 16,
      storageLocationNote: 'Stand Bag Rack Mikocheni',
      conditionNotes: '4x loaded onto production van',
    ),
  ];

  // Dispatch & Custody Checkout Logs
  final List<AssetCheckoutRecord> assetCheckoutHistory = [
    AssetCheckoutRecord(
      id: 'LOG-001',
      assetCode: 'AST-VEH-0002',
      shortTag: 'MQ-0005',
      assetName: 'Toyota Hilux Production Vehicle',
      quantity: 1,
      purpose: 'GigOrProject',
      projectName: 'Mlimani City Concert',
      custodianName: 'Peter John',
      dispatchedAt: DateTime.now().subtract(const Duration(days: 1)),
    ),
    AssetCheckoutRecord(
      id: 'LOG-002',
      assetCode: 'AST-CBL-0001',
      shortTag: 'MQ-CBL-01',
      assetName: '10m Heavy-Duty Neutrik XLR Cables (Batch of 50)',
      quantity: 10,
      purpose: 'GigOrProject',
      projectName: 'Mlimani City Concert',
      custodianName: 'Asha Daniel',
      dispatchedAt: DateTime.now().subtract(const Duration(hours: 14)),
    ),
    AssetCheckoutRecord(
      id: 'LOG-003',
      assetCode: 'AST-CPU-0019',
      shortTag: 'MQ-0002',
      assetName: 'MacBook Pro 16-inch M3 Max',
      quantity: 1,
      purpose: 'PersonalWorkTool',
      custodianName: 'Baraka Peter',
      dispatchedAt: DateTime.now().subtract(const Duration(days: 4)),
    ),
    AssetCheckoutRecord(
      id: 'LOG-004',
      assetCode: 'AST-LNS-0031',
      shortTag: 'MQ-0003',
      assetName: 'Sony FE 24–70mm f/2.8 GM II',
      quantity: 1,
      purpose: 'GigOrProject',
      projectName: 'Vodacom 5G Shoot',
      custodianName: 'Joel Mrema',
      dispatchedAt: DateTime.now().subtract(const Duration(days: 6)),
      returnedAt: DateTime.now().subtract(const Duration(days: 2)),
      isDamaged: true,
      damageNotes: 'Front element scratched on location during beach shoot',
    ),
  ];

  // Filtered Assets based on Owner selection or employee company
  List<AssetItem> get visibleAssets {
    if (currentPersona.isGroupOwner) {
      if (_selectedBusinessUnitId == null) {
        return assets;
      }
      return assets.where((a) => a.businessUnitId == _selectedBusinessUnitId).toList();
    }
    // Staff view: strictly their own business unit
    return assets.where((a) => a.businessUnitId == currentPersona.businessUnitId).toList();
  }

  // Universal Asset Class Filter (Cheqroom / Snipe-IT / UpKeep / SAP EAM)
  List<AssetItem> visibleAssetsByClass(AssetClass? filterClass) {
    final list = visibleAssets;
    if (filterClass == null || filterClass == AssetClass.all) return list;
    return list.where((a) => a.assetClass == filterClass).toList();
  }

  final List<AssetRequest> assetRequests = [
    AssetRequest(
      id: '1',
      businessUnitId: '11111111-1111-1111-1111-111111111111',
      businessUnitName: 'Magique Media & Film Studios Ltd',
      officeLocation: 'Masaki Creative Hub, Dar es Salaam',
      requestCode: 'AR-2026-041',
      requesterName: 'Joel Mrema',
      requesterInitials: 'JM',
      department: 'Production & Media',
      assetName: 'Sony Alpha A7 IV Camera',
      dates: '20–23 Mar 2026',
      businessPurpose: 'Kibo Financial corporate film shoot',
      assetValue: 9800000,
      valueTier: 'High value',
    ),
    AssetRequest(
      id: '2',
      businessUnitId: '33333333-3333-3333-3333-333333333333',
      businessUnitName: 'Magique Events & Sound Ltd',
      officeLocation: 'Mikocheni Industrial Park, Dar es Salaam',
      requestCode: 'AR-2026-044',
      requesterName: 'Asha Daniel',
      requesterInitials: 'AD',
      department: 'Production & Media',
      assetName: 'Fender Player Stratocaster',
      dates: '21 Mar 2026',
      businessPurpose: 'Live studio session recording',
      assetValue: 3200000,
      valueTier: 'Medium value',
    ),
    AssetRequest(
      id: '3',
      businessUnitId: '11111111-1111-1111-1111-111111111111',
      businessUnitName: 'Magique Media & Film Studios Ltd',
      officeLocation: 'Masaki Creative Hub, Dar es Salaam',
      requestCode: 'AR-2026-045',
      requesterName: 'Baraka Peter',
      requesterInitials: 'BP',
      department: 'Production & Media',
      assetName: 'MacBook Pro 16-inch M3 Max',
      dates: '22–26 Mar 2026',
      businessPurpose: 'On-location editing & grading',
      assetValue: 7400000,
      valueTier: 'High value',
    ),
  ];

  void approveAssetRequest(String id) {
    final req = assetRequests.firstWhere((r) => r.id == id);
    req.status = 'Approved';
    notifyListeners();
  }

  void rejectAssetRequest(String id) {
    final req = assetRequests.firstWhere((r) => r.id == id);
    req.status = 'Rejected';
    notifyListeners();
  }

  void submitAssetRequest({
    required String assetName,
    required String businessPurpose,
    required String department,
    required String dates,
    required double assetValue,
  }) {
    final newId = '${assetRequests.length + 1}';
    final bu = businessUnits.firstWhere(
      (b) => b.id == selectedBusinessUnitId,
      orElse: () => businessUnits.first,
    );
    final req = AssetRequest(
      id: newId,
      businessUnitId: bu.id,
      businessUnitName: bu.name,
      officeLocation: bu.officeLocation,
      requestCode: 'AR-2026-0${assetRequests.length + 50}',
      requesterName: currentPersona.name,
      requesterInitials: currentPersona.initials,
      department: department,
      assetName: assetName,
      dates: dates,
      businessPurpose: businessPurpose,
      assetValue: assetValue,
      valueTier: assetValue >= 5000000 ? 'High value' : 'Medium value',
    );
    assetRequests.insert(0, req);
    notifyListeners();
  }

  // --- Pragmatic Asset Management Operations ---

  void quickRegisterAsset({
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
  }) {
    final buId = businessUnitId ?? currentPersona.businessUnitId ?? '11111111-1111-1111-1111-111111111111';
    final buName = businessUnitName ?? currentPersona.businessUnitName ?? 'Magique Media & Film Studios Ltd';

    String tag;
    if (customShortTag != null && customShortTag.trim().isNotEmpty) {
      tag = customShortTag.trim().toUpperCase();
    } else {
      final nextNum = assets.length + 1;
      if (trackingType == AssetTrackingType.bulkQuantity) {
        final prefix = category.length >= 3 ? category.substring(0, 3).toUpperCase() : 'BLK';
        tag = 'MQ-$prefix-${nextNum.toString().padLeft(2, '0')}';
      } else {
        tag = 'MQ-${nextNum.toString().padLeft(4, '0')}';
      }
    }

    final code = 'AST-$tag';
    final qty = totalQuantity < 1 ? 1 : totalQuantity;

    final newAsset = AssetItem(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      businessUnitId: buId,
      businessUnitName: buName,
      officeLocation: officeLocation,
      code: code,
      shortTag: tag,
      assetClass: assetClass,
      trackingType: trackingType,
      name: name,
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
      storageLocationNote: storageLocationNote,
      conditionNotes: conditionNotes,
    );

    assets.add(newAsset);
    notifyListeners();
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
  }) {
    final idx = assets.indexWhere((a) => a.id == assetId || a.shortTag.toUpperCase() == assetId.toUpperCase() || a.code.toUpperCase() == assetId.toUpperCase());
    if (idx == -1) return false;

    final asset = assets[idx];
    final qty = quantity < 1 ? 1 : quantity;
    final isLoan = purpose == 'InterCompanyLending';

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
        loanedToBusinessUnitId: isLoan ? borrowingBusinessUnitId : null,
        loanedToBusinessUnitName: isLoan ? borrowingBusinessUnitName : null,
      );
    }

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
        expectedReturnDate: expectedReturnDate,
      ),
    );

    notifyListeners();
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
  }) {
    int dispatchedCount = 0;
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
    }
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
  final List<BarProduct> barProducts = [
    BarProduct(
      id: '1',
      name: 'Johnnie Walker Black Label 750ml',
      category: 'Whisky',
      unit: 'BTL',
      priceTzs: 12000,
      mainStoreUnits: 148,
      frontBarUnits: 24,
      minReorderPoint: 20,
    ),
    BarProduct(
      id: '2',
      name: 'Hennessy VS 700ml',
      category: 'Cognac',
      unit: 'BTL',
      priceTzs: 18000,
      mainStoreUnits: 11,
      frontBarUnits: 6,
      minReorderPoint: 12,
    ),
    BarProduct(
      id: '3',
      name: 'Kilimanjaro Premium Lager 500ml',
      category: 'Beer',
      unit: 'BTL',
      priceTzs: 4000,
      mainStoreUnits: 580,
      frontBarUnits: 72,
      minReorderPoint: 100,
    ),
    BarProduct(
      id: '4',
      name: 'Serengeti Lite 330ml',
      category: 'Beer',
      unit: 'BTL',
      priceTzs: 4000,
      mainStoreUnits: 420,
      frontBarUnits: 48,
      minReorderPoint: 80,
    ),
    BarProduct(
      id: '5',
      name: 'Castle Lite 330ml',
      category: 'Beer',
      unit: 'BTL',
      priceTzs: 5000,
      mainStoreUnits: 310,
      frontBarUnits: 36,
      minReorderPoint: 60,
    ),
    BarProduct(
      id: '6',
      name: 'K-Vant Premium Spirit 750ml',
      category: 'Spirit',
      unit: 'BTL',
      priceTzs: 8000,
      mainStoreUnits: 95,
      frontBarUnits: 18,
      minReorderPoint: 15,
    ),
  ];

  final List<BarOrderTicket> orderTickets = [
    BarOrderTicket(
      id: '1',
      orderCode: 'ORD-1884',
      tableNumber: 'Table 4',
      waiterName: 'Amina Bakari',
      timeAgo: '1 min',
      items: ['2x Kilimanjaro Lager', '1x Hennessy VS (Tot)'],
    ),
    BarOrderTicket(
      id: '2',
      orderCode: 'ORD-1883',
      tableNumber: 'Table 9 (VIP)',
      waiterName: 'Peter John',
      timeAgo: '6 min',
      items: ['1x Johnnie Walker Black Bottle', '4x Tonic Water'],
    ),
  ];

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
  final List<GrnRecord> grns = [
    GrnRecord(
      id: '1',
      grnCode: 'GRN-2026-034',
      supplier: 'Premium Beverages Tanzania',
      units: 48,
      totalValueTzs: 4800000,
      submissionTime: 'Submitted today',
    ),
    GrnRecord(
      id: '2',
      grnCode: 'GRN-2026-033',
      supplier: 'TBL Distribution',
      units: 240,
      totalValueTzs: 3900000,
      submissionTime: 'Submitted today',
    ),
  ];

  void approveGrn(String id) {
    grns.firstWhere((g) => g.id == id).status = 'Approved';
    notifyListeners();
  }

  void rejectGrn(String id) {
    grns.firstWhere((g) => g.id == id).status = 'Rejected';
    notifyListeners();
  }

  // Invoicing
  final List<InvoiceRecord> invoices = [
    InvoiceRecord(
      id: '1',
      invoiceNumber: 'INV-2026-088',
      clientName: 'Kibo Financial Services Ltd.',
      issueDate: '18 March 2026',
      dueDate: '31 March 2026',
      subtotal: 13250000,
      vat: 2034000,
      totalAmount: 15284000,
      status: 'Draft',
      items: [
        InvoiceLineItem(
          description: 'Corporate brand film production',
          quantity: 1,
          unitPriceTzs: 8500000,
          applyVat: true,
        ),
        InvoiceLineItem(
          description: 'Post-production & color grading',
          quantity: 1,
          unitPriceTzs: 2800000,
          applyVat: true,
        ),
        InvoiceLineItem(
          description: 'Studio equipment rental — 3 days',
          quantity: 3,
          unitPriceTzs: 650000,
          applyVat: false,
        ),
      ],
    ),
    InvoiceRecord(
      id: '2',
      invoiceNumber: 'INV-2026-087',
      clientName: 'Mlimani Holdings',
      issueDate: '12 Mar 2026',
      dueDate: '12 Apr 2026',
      subtotal: 9000000,
      vat: 1620000,
      totalAmount: 10620000,
      status: 'Partially Paid',
      items: [],
    ),
    InvoiceRecord(
      id: '3',
      invoiceNumber: 'INV-2026-086',
      clientName: 'Serengeti Creative',
      issueDate: '08 Mar 2026',
      dueDate: '23 Mar 2026',
      subtotal: 4915000,
      vat: 884700,
      totalAmount: 5800000,
      status: 'Sent',
      items: [],
    ),
    InvoiceRecord(
      id: '4',
      invoiceNumber: 'INV-2026-085',
      clientName: 'Bahari Logistics Ltd.',
      issueDate: '04 Feb 2026',
      dueDate: '04 Mar 2026',
      subtotal: 5423000,
      vat: 976000,
      totalAmount: 6400000,
      status: 'Overdue',
      items: [],
    ),
    InvoiceRecord(
      id: '5',
      invoiceNumber: 'INV-2026-084',
      clientName: 'Kibo Financial Services Ltd.',
      issueDate: '01 Mar 2026',
      dueDate: '15 Mar 2026',
      subtotal: 7118000,
      vat: 1281000,
      totalAmount: 8400000,
      status: 'Overdue',
      items: [],
    ),
  ];

  // Users & Access with Multi-Business & Holding Queue
  final List<EmployeeAccount> employees = [
    EmployeeAccount(
      id: '1',
      code: 'EMP-001',
      name: 'Amara Mushi',
      roleTitle: 'Managing Director / Owner',
      department: 'Executive Governance',
      lastLogin: 'Today, 08:30',
      status: 'Active',
      scope: UserScope.global,
      businessUnitName: 'Magique Group Holding',
      officeLocation: 'Group HQ, Masaki',
    ),
    EmployeeAccount(
      id: '2',
      code: 'EMP-017',
      name: 'Joel Mrema',
      roleTitle: 'Employee / Requester',
      department: 'Production & Media',
      lastLogin: 'Today, 08:44',
      status: 'Active',
      scope: UserScope.businessUnit,
      businessUnitId: '11111111-1111-1111-1111-111111111111',
      businessUnitName: 'Magique Media & Film Studios Ltd',
      officeLocation: 'Masaki Creative Hub, Dar es Salaam',
    ),
    EmployeeAccount(
      id: '3',
      code: 'EMP-008',
      name: 'Kelvin Lema',
      roleTitle: 'Asset Store Keeper',
      department: 'Operations',
      lastLogin: 'Today, 09:12',
      status: 'Active',
      scope: UserScope.businessUnit,
      businessUnitId: '11111111-1111-1111-1111-111111111111',
      businessUnitName: 'Magique Media & Film Studios Ltd',
      officeLocation: 'Masaki Creative Hub, Dar es Salaam',
    ),
    EmployeeAccount(
      id: '4',
      code: 'EMP-010',
      name: 'Rehema Salum',
      roleTitle: 'Bar Operations Manager',
      department: 'Hospitality',
      lastLogin: 'Today, 11:20',
      status: 'Active',
      scope: UserScope.businessUnit,
      businessUnitId: '22222222-2222-2222-2222-222222222222',
      businessUnitName: 'Magique Luxury Lounge Ltd',
      officeLocation: 'Oysterbay Promenade, Dar es Salaam',
    ),
    EmployeeAccount(
      id: '5',
      code: 'EMP-024',
      name: 'Joseph Mallya',
      roleTitle: 'Front Bar Bartender',
      department: 'Bar Dispensing',
      lastLogin: 'Today, 14:01',
      status: 'Active',
      scope: UserScope.businessUnit,
      businessUnitId: '22222222-2222-2222-2222-222222222222',
      businessUnitName: 'Magique Luxury Lounge Ltd',
      officeLocation: 'Oysterbay Promenade, Dar es Salaam',
    ),
    EmployeeAccount(
      id: '6',
      code: 'EMP-005',
      name: 'Neema Joseph',
      roleTitle: 'Accountant / Billing',
      department: 'Finance',
      lastLogin: 'Yesterday, 17:42',
      status: 'Active',
      scope: UserScope.global,
      businessUnitName: 'Magique Group Holding',
      officeLocation: 'Group HQ, Masaki',
    ),
    EmployeeAccount(
      id: '7',
      code: 'EMP-031',
      name: 'Peter Msuya',
      roleTitle: 'Front Bar Bartender',
      department: 'Bar Dispensing',
      lastLogin: '12 Mar 2026',
      status: 'Locked',
      pinResetDue: true,
      scope: UserScope.businessUnit,
      accountStatus: AccountStatus.locked,
      businessUnitId: '22222222-2222-2222-2222-222222222222',
      businessUnitName: 'Magique Luxury Lounge Ltd',
      officeLocation: 'Oysterbay Promenade, Dar es Salaam',
    ),
    // Holding Queue: Self-Registered staff awaiting activation
    EmployeeAccount(
      id: '8',
      code: 'REG-2026-001',
      name: 'Rashid Ally',
      roleTitle: 'Staff Applicant',
      department: 'Production & Media',
      lastLogin: 'Never (Provisional Registration)',
      status: 'PendingActivation',
      accountStatus: AccountStatus.pendingActivation,
      scope: UserScope.businessUnit,
      businessUnitId: '11111111-1111-1111-1111-111111111111',
      businessUnitName: 'Magique Media & Film Studios Ltd',
      officeLocation: 'Masaki Creative Hub, Dar es Salaam',
    ),
  ];

  void toggleEmployeeStatus(String id) {
    final emp = employees.firstWhere((e) => e.id == id);
    emp.status = emp.status == 'Active' ? 'Locked' : 'Active';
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
    notifyListeners();
  }

  // Live Forensic Security Audit Trail
  final List<SecurityAuditEntry> securityAuditLogs = [
    SecurityAuditEntry(
      id: '1',
      timestamp: DateTime.now().subtract(const Duration(minutes: 4)),
      actorName: 'Amara Mushi',
      actorEmployeeCode: 'EMP-001',
      action: 'LOGIN_SUCCESS',
      category: 'AUTH',
      resource: 'User',
      resourceId: '1',
      businessUnitName: 'Magique Group Holding',
      ipAddress: '192.168.1.10',
      isSuccess: true,
    ),
    SecurityAuditEntry(
      id: '2',
      timestamp: DateTime.now().subtract(const Duration(minutes: 18)),
      actorName: 'Peter Msuya',
      actorEmployeeCode: 'EMP-031',
      action: 'ACCOUNT_LOCKED',
      category: 'SECURITY',
      resource: 'User',
      resourceId: '7',
      businessUnitName: 'Magique Luxury Lounge Ltd',
      ipAddress: '192.168.10.42',
      isSuccess: false,
      failureReason: '3 consecutive invalid Argon2id PIN attempts',
    ),
    SecurityAuditEntry(
      id: '3',
      timestamp: DateTime.now().subtract(const Duration(minutes: 35)),
      actorName: 'Amina Bakari',
      actorEmployeeCode: 'EMP-011',
      action: 'CROSS_BUSINESS_CHECKOUT_BLOCKED',
      category: 'SECURITY_VIOLATION',
      resource: 'Asset',
      resourceId: 'AST-CAM-0048',
      businessUnitName: 'Magique Media & Film Studios Ltd',
      ipAddress: '192.168.10.15',
      isSuccess: false,
      failureReason: 'Cross-business checkout: Lounge staff attempted checkout of Media asset',
    ),
    SecurityAuditEntry(
      id: '4',
      timestamp: DateTime.now().subtract(const Duration(hours: 1, minutes: 12)),
      actorName: 'Kelvin Lema',
      actorEmployeeCode: 'EMP-008',
      action: 'CHECKOUT_HANDSHAKE_COMPLETED',
      category: 'ASSETS',
      resource: 'Asset',
      resourceId: 'AST-CPU-0019',
      businessUnitName: 'Magique Media & Film Studios Ltd',
      ipAddress: '192.168.1.18',
      isSuccess: true,
    ),
    SecurityAuditEntry(
      id: '5',
      timestamp: DateTime.now().subtract(const Duration(hours: 2, minutes: 5)),
      actorName: 'Rashid Ally',
      actorEmployeeCode: 'REG-2026-001',
      action: 'STAFF_REGISTERED',
      category: 'IAM',
      resource: 'User',
      resourceId: '8',
      businessUnitName: 'Magique Media & Film Studios Ltd',
      ipAddress: '102.214.88.19',
      isSuccess: true,
    ),
  ];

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
}
