enum UserRole {
  managingDirector,
  employeeRequester,
  departmentHead,
  assetStoreKeeper,
  mainStoreManager,
  barOperationsManager,
  waiterFloorStaff,
  frontBarBartender,
  accountantBilling,
  inventoryAuditor,
  systemAdministrator,
  barCashier,
  kitchenChef,
  barSupervisor,
  executiveOwner,
  directorOfOperations,
  groupBarManager,
}

enum AppModule {
  systemHub,
  executiveDashboard,
  assetManagement,
  barInventory,
  invoiceManagement,
  financeAccounting,
  auditLogs,
  usersAccess,
  settings,
}

enum UserScope {
  global, // Owner / Group MD (Consolidated visibility across all companies)
  businessUnit, // Scoped to a specific subsidiary office/branch
}

enum AccountStatus {
  pendingActivation, // Self-registered staff holding queue (0 module access)
  active, // Verified by Admin/MD, granted module permissions
  locked, // Locked due to 3 consecutive invalid PINs or security lock
  rejected,
  deactivated,
}

/// Granular, atomic security capabilities (tick & untick matrix).
enum UserCapability {
  // Asset Management
  viewAssets,
  createAssets,
  editAssets,
  deleteAssets,
  dispatchAssets,
  checkInAssets,
  sendToRepair,
  settleRepairPayment,
  printLabels,
  viewAssetFinancials,

  // Executive & Consolidated Overview
  viewExecutiveDashboard,
  switchCompanyView,
  registerNewCompany,

  // User Management & Security IAM
  viewStaffList,
  provisionStaff,
  activateStaff,
  lockUnlockStaff,
  modifyPermissions,
  viewSecurityAuditLogs,

  // Operations & Invoicing
  accessBarInventory,
  accessInvoicing,
  modifyCompanySettings,
}

enum AssetClass {
  all,
  mediaAndProduction,
  itAndOffice,
  hospitalityAndMachinery,
  vehiclesAndFleet,
  bulkAndConsumables,
}

enum DepreciationMethod {
  none,
  straightLine,
  decliningBalance,
  unitsOfUsage,
}

enum NotificationSeverity {
  info,
  warning,
  critical,
}

class AppNotification {
  final String id;
  final String type;
  final NotificationSeverity severity;
  final String title;
  final String message;
  final AppModule targetModule;
  final String? targetTab;
  final String? entityId;
  final bool isRead;
  final DateTime? readAt;
  final DateTime createdAt;

  const AppNotification({
    required this.id,
    required this.type,
    required this.severity,
    required this.title,
    required this.message,
    required this.targetModule,
    this.targetTab,
    this.entityId,
    this.isRead = false,
    this.readAt,
    required this.createdAt,
  });

  AppNotification copyWith({
    bool? isRead,
    DateTime? readAt,
  }) {
    return AppNotification(
      id: id,
      type: type,
      severity: severity,
      title: title,
      message: message,
      targetModule: targetModule,
      targetTab: targetTab,
      entityId: entityId,
      isRead: isRead ?? this.isRead,
      readAt: readAt ?? this.readAt,
      createdAt: createdAt,
    );
  }

  factory AppNotification.fromJson(Map<String, dynamic> json) {
    final rawSev = (json['severityName'] ?? json['severity'] ?? 'Info').toString().toLowerCase();
    final severity = (rawSev == 'critical' || rawSev == '2')
        ? NotificationSeverity.critical
        : ((rawSev == 'warning' || rawSev == '1') ? NotificationSeverity.warning : NotificationSeverity.info);

    final rawMod = json['targetModuleName'] ?? json['targetModule'];
    AppModule module = AppModule.systemHub;
    if (rawMod is int && rawMod >= 0 && rawMod < AppModule.values.length) {
      module = AppModule.values[rawMod];
    } else if (rawMod != null) {
      final lower = rawMod.toString().toLowerCase();
      module = AppModule.values.firstWhere(
        (m) => m.name.toLowerCase() == lower,
        orElse: () => AppModule.systemHub,
      );
    }

    return AppNotification(
      id: (json['id'] ?? '').toString(),
      type: (json['type'] ?? 'SYSTEM').toString(),
      severity: severity,
      title: (json['title'] ?? 'Notification').toString(),
      message: (json['message'] ?? '').toString(),
      targetModule: module,
      targetTab: json['targetTab']?.toString(),
      entityId: json['entityId']?.toString(),
      isRead: json['isRead'] == true,
      readAt: json['readAt'] != null ? DateTime.tryParse(json['readAt'].toString()) : null,
      createdAt: DateTime.tryParse((json['createdAt'] ?? '').toString()) ?? DateTime.now(),
    );
  }
}

class SecurityAuditEntry {
  final String id;
  final DateTime timestamp;
  final String actorName;
  final String actorEmployeeCode;
  final String action;
  final String category;
  final String resource;
  final String? resourceId;
  final String businessUnitName;
  final String ipAddress;
  final bool isSuccess;
  final String? failureReason;

  const SecurityAuditEntry({
    required this.id,
    required this.timestamp,
    required this.actorName,
    required this.actorEmployeeCode,
    required this.action,
    required this.category,
    required this.resource,
    this.resourceId,
    required this.businessUnitName,
    required this.ipAddress,
    this.isSuccess = true,
    this.failureReason,
  });
}

class BusinessUnit {
  final String id;
  final String code; // e.g. "MQ-MEDIA", "MQ-LOUNGE", "MQ-EVENTS"
  final String name; // e.g. "Magique Media & Film Studios Ltd"
  final String businessType; // Production, Hospitality, Events
  final String officeLocation; // Masaki, Oysterbay, Mikocheni
  final String? tinNumber;
  final String? vrnNumber;
  final String currency;
  final bool isActive;
  final int totalAssetsCount;
  final double totalAssetValueTzs;
  final List<String> departments;
  final String category; // HospitalityBar, MediaProduction, EventsSound, Corporate, Hybrid
  final List<String> enabledModules;

  bool get hasBarModule {
    if (enabledModules.isNotEmpty) {
      return enabledModules.any((m) => m.toLowerCase() == 'barinventory');
    }
    final cat = category.toLowerCase();
    final bt = businessType.toLowerCase();
    return cat == 'hospitalitybar' ||
        cat == 'hybrid' ||
        bt.contains('bar') ||
        bt.contains('lounge') ||
        bt.contains('hospitality');
  }

  const BusinessUnit({
    required this.id,
    required this.code,
    required this.name,
    required this.businessType,
    required this.officeLocation,
    this.tinNumber,
    this.vrnNumber,
    this.currency = 'TZS',
    this.isActive = true,
    this.totalAssetsCount = 0,
    this.totalAssetValueTzs = 0.0,
    this.departments = const [],
    this.category = 'Corporate',
    this.enabledModules = const [
      'FinanceAccounting',
      'AssetManagement',
      'InvoiceManagement',
      'UsersAccess',
      'AuditLogs',
      'Settings',
    ],
  });

  BusinessUnit copyWith({
    String? id,
    String? code,
    String? name,
    String? businessType,
    String? officeLocation,
    String? tinNumber,
    String? vrnNumber,
    String? currency,
    bool? isActive,
    int? totalAssetsCount,
    double? totalAssetValueTzs,
    List<String>? departments,
    String? category,
    List<String>? enabledModules,
  }) {
    return BusinessUnit(
      id: id ?? this.id,
      code: code ?? this.code,
      name: name ?? this.name,
      businessType: businessType ?? this.businessType,
      officeLocation: officeLocation ?? this.officeLocation,
      tinNumber: tinNumber ?? this.tinNumber,
      vrnNumber: vrnNumber ?? this.vrnNumber,
      currency: currency ?? this.currency,
      isActive: isActive ?? this.isActive,
      totalAssetsCount: totalAssetsCount ?? this.totalAssetsCount,
      totalAssetValueTzs: totalAssetValueTzs ?? this.totalAssetValueTzs,
      departments: departments ?? this.departments,
      category: category ?? this.category,
      enabledModules: enabledModules ?? this.enabledModules,
    );
  }
}

class RolePersona {
  final UserRole role;
  final String title;
  final String name;
  final String initials;
  final String email;
  final String department;
  final List<AppModule> authorizedModules;
  final Set<UserCapability> capabilities;
  final UserScope scope;
  final AccountStatus accountStatus;
  final String? businessUnitId;
  final List<String> additionalBusinessUnitIds;
  final String? businessUnitName;
  final String? officeLocation;

  const RolePersona({
    required this.role,
    required this.title,
    required this.name,
    required this.initials,
    required this.email,
    required this.department,
    required this.authorizedModules,
    this.capabilities = const {},
    this.scope = UserScope.businessUnit,
    this.accountStatus = AccountStatus.active,
    this.businessUnitId,
    this.additionalBusinessUnitIds = const [],
    this.businessUnitName,
    this.officeLocation,
  });

  bool get isGroupOwner => role == UserRole.managingDirector ||
      role == UserRole.executiveOwner ||
      role == UserRole.systemAdministrator;

  bool get canViewAllBusinessUnits => scope == UserScope.global || isGroupOwner;

  List<String> get allowedBusinessUnitIds {
    final ids = <String>[];
    if (businessUnitId != null && businessUnitId!.trim().isNotEmpty) {
      ids.add(businessUnitId!.trim());
    }
    for (final extra in additionalBusinessUnitIds) {
      final clean = extra.trim();
      if (clean.isNotEmpty && !ids.contains(clean)) {
        ids.add(clean);
      }
    }
    return List.unmodifiable(ids);
  }

  bool hasCapability(UserCapability cap) {
    if (isGroupOwner) return true;
    if (capabilities.contains(cap)) return true;
    final defaults = EmployeeAccount.defaultCapabilitiesForRole(title, role: role);
    return defaults.contains(cap);
  }
}

enum AssetTrackingType {
  serialized,
  bulkQuantity,
}

class AssetItem {
  final String id;
  final String businessUnitId;
  final String businessUnitName;
  final String officeLocation;
  final String code;
  final String shortTag; // Compact tag: e.g. MQ-0042, MQ-CBL-01
  final AssetClass assetClass;
  final AssetTrackingType trackingType;
  final String name;
  final String serialNumber;
  final String category;
  final String status; // Available, In Use, On Location (Gig), Personal Custody, Damaged, Workshop Repair, Maintenance, Retired
  final double valueTzs;
  final double currentBookValueTzs;
  final double salvageValueTzs;
  final int usefulLifeMonths;
  final DepreciationMethod depreciationMethod;
  final Map<String, dynamic> classAttributes;
  final int totalQuantity;
  final int availableQuantity;
  final String? storageLocationNote;
  final String? assignedTo;
  final String? currentPurpose; // GigOrProject, PersonalWorkTool, FacilityArea, InterCompanyLending
  final String? currentProjectName; // e.g. "Mlimani City Concert"
  final String? conditionNotes;
  final bool damagePendingAssessment;
  final String? pendingRepairNotes;
  final double? lastRepairCostTzs;
  final String? lastRepairInvoiceRef;
  final DateTime? nextServiceDueDate;
  final DateTime? lastServiceDate;
  final int? serviceIntervalDays;
  final String? loanedToBusinessUnitId;
  final String? loanedToBusinessUnitName;
  final double? totalLifetimeRepairCostTzs;
  final DateTime? currentDueReturnAtUtc;
  final bool isLongTermCustody;

  const AssetItem({
    required this.id,
    this.businessUnitId = '11111111-1111-1111-1111-111111111111',
    this.businessUnitName = 'Magique Media & Film Studios Ltd',
    this.officeLocation = 'Masaki Creative Hub, Dar es Salaam',
    required this.code,
    this.shortTag = '',
    this.assetClass = AssetClass.mediaAndProduction,
    this.trackingType = AssetTrackingType.serialized,
    required this.name,
    required this.serialNumber,
    required this.category,
    required this.status,
    required this.valueTzs,
    double? currentBookValueTzs,
    this.salvageValueTzs = 0.0,
    this.usefulLifeMonths = 36,
    this.depreciationMethod = DepreciationMethod.straightLine,
    this.classAttributes = const {},
    this.totalQuantity = 1,
    this.availableQuantity = 1,
    this.storageLocationNote,
    this.assignedTo,
    this.currentPurpose,
    this.currentProjectName,
    this.conditionNotes,
    this.damagePendingAssessment = false,
    this.pendingRepairNotes,
    this.lastRepairCostTzs,
    this.lastRepairInvoiceRef,
    this.nextServiceDueDate,
    this.lastServiceDate,
    this.serviceIntervalDays,
    this.loanedToBusinessUnitId,
    this.loanedToBusinessUnitName,
    this.totalLifetimeRepairCostTzs,
    this.currentDueReturnAtUtc,
    this.isLongTermCustody = false,
  }) : currentBookValueTzs = currentBookValueTzs ?? valueTzs;

  String get displayTag => shortTag.isNotEmpty ? shortTag : code;
  bool get isBulk => trackingType == AssetTrackingType.bulkQuantity;
  bool get isSerialized => trackingType == AssetTrackingType.serialized;
  bool get isServiceDue => nextServiceDueDate != null && DateTime.now().isAfter(nextServiceDueDate!);
  bool get isLoaned => loanedToBusinessUnitId != null;
  double get monthlyDepreciationTzs => usefulLifeMonths > 0 ? (valueTzs - salvageValueTzs) / usefulLifeMonths : 0.0;
  double get accumulatedDepreciationTzs => (valueTzs - currentBookValueTzs).clamp(0.0, valueTzs);
  bool get hasHighMaintenanceDrag => ((totalLifetimeRepairCostTzs ?? 0) + (lastRepairCostTzs ?? 0)) > (valueTzs * 0.35);

  /// Canonical normalized status formatted for presentation across all tabs
  String get normalizedStatus {
    final lower = status.trim().toLowerCase();
    if (lower == 'atworkshoprepair' || lower == 'workshoprepair' || lower == 'workshop repair' || lower == 'inrepair' || lower == '5') {
      return 'Workshop Repair';
    }
    if (lower == 'personalcustody' || lower == 'personal custody' || lower == '3') {
      return 'Personal Custody';
    }
    if (lower == 'inuse' || lower == 'in use' || lower == '1') {
      return 'In Use';
    }
    if (lower == 'onlocation' || lower == 'on location (gig)' || lower == '2') {
      return 'On Location (Gig)';
    }
    if (lower == 'maintenance' || lower == '6') {
      return 'Maintenance';
    }
    if (lower == 'damaged' || lower == '4') {
      return 'Damaged';
    }
    if (lower == 'reserved' || lower == 'booked') {
      return 'Reserved';
    }
    if (lower == 'available' || lower == '0') {
      return 'Available';
    }
    if (lower == 'retired' || lower == '7') {
      return 'Retired';
    }
    return status;
  }

  /// Whether the asset is currently broken, undergoing service, or at fundi
  bool get isUnderRepair =>
      normalizedStatus == 'Workshop Repair' ||
      normalizedStatus == 'Maintenance' ||
      normalizedStatus == 'Damaged' ||
      damagePendingAssessment;

  /// Whether the asset is assigned to a team member or project
  bool get isAssigned =>
      assignedTo != null &&
      assignedTo!.trim().isNotEmpty &&
      assignedTo!.trim().toLowerCase() != 'in store' &&
      assignedTo!.trim().toLowerCase() != 'stoo';

  /// Authoritative count of units physically in the store ready for checkout
  int get computedAvailableQuantity {
    if (isSerialized) {
      if (isUnderRepair || isAssigned || normalizedStatus != 'Available') {
        return 0;
      }
      return availableQuantity > 0 ? 1 : 0;
    }
    if (isUnderRepair) return 0;
    return availableQuantity.clamp(0, totalQuantity);
  }

  /// Whether the asset can be checked out or dispatched right now
  bool get isAvailableInStore => computedAvailableQuantity > 0;

  /// Canonical description of who holds the equipment or where it is located
  String get whoHasItDisplay {
    if (isAssigned) {
      final proj = (currentProjectName != null && currentProjectName!.trim().isNotEmpty)
          ? ' ($currentProjectName)'
          : '';
      return '$assignedTo$proj';
    }
    if (normalizedStatus == 'Workshop Repair' || damagePendingAssessment) {
      return 'Kwa Fundi (Workshop)';
    }
    if (normalizedStatus == 'Maintenance') {
      return 'Service / PM';
    }
    if (isLoaned) {
      return loanedToBusinessUnitName ?? 'Loaned Subsidiary';
    }
    return 'In Store';
  }

  AssetItem copyWith({
    String? id,
    String? businessUnitId,
    String? businessUnitName,
    String? officeLocation,
    String? code,
    String? shortTag,
    AssetClass? assetClass,
    AssetTrackingType? trackingType,
    String? name,
    String? serialNumber,
    String? category,
    String? status,
    double? valueTzs,
    double? currentBookValueTzs,
    double? salvageValueTzs,
    int? usefulLifeMonths,
    DepreciationMethod? depreciationMethod,
    Map<String, dynamic>? classAttributes,
    int? totalQuantity,
    int? availableQuantity,
    String? storageLocationNote,
    String? assignedTo,
    String? currentPurpose,
    String? currentProjectName,
    String? conditionNotes,
    bool? damagePendingAssessment,
    String? pendingRepairNotes,
    double? lastRepairCostTzs,
    String? lastRepairInvoiceRef,
    DateTime? nextServiceDueDate,
    DateTime? lastServiceDate,
    int? serviceIntervalDays,
    String? loanedToBusinessUnitId,
    String? loanedToBusinessUnitName,
    double? totalLifetimeRepairCostTzs,
    DateTime? currentDueReturnAtUtc,
    bool? isLongTermCustody,
  }) {
    return AssetItem(
      id: id ?? this.id,
      businessUnitId: businessUnitId ?? this.businessUnitId,
      businessUnitName: businessUnitName ?? this.businessUnitName,
      officeLocation: officeLocation ?? this.officeLocation,
      code: code ?? this.code,
      shortTag: shortTag ?? this.shortTag,
      assetClass: assetClass ?? this.assetClass,
      trackingType: trackingType ?? this.trackingType,
      name: name ?? this.name,
      serialNumber: serialNumber ?? this.serialNumber,
      category: category ?? this.category,
      status: status ?? this.status,
      valueTzs: valueTzs ?? this.valueTzs,
      currentBookValueTzs: currentBookValueTzs ?? this.currentBookValueTzs,
      salvageValueTzs: salvageValueTzs ?? this.salvageValueTzs,
      usefulLifeMonths: usefulLifeMonths ?? this.usefulLifeMonths,
      depreciationMethod: depreciationMethod ?? this.depreciationMethod,
      classAttributes: classAttributes ?? this.classAttributes,
      totalQuantity: totalQuantity ?? this.totalQuantity,
      availableQuantity: availableQuantity ?? this.availableQuantity,
      storageLocationNote: storageLocationNote ?? this.storageLocationNote,
      assignedTo: assignedTo ?? this.assignedTo,
      currentPurpose: currentPurpose ?? this.currentPurpose,
      currentProjectName: currentProjectName ?? this.currentProjectName,
      conditionNotes: conditionNotes ?? this.conditionNotes,
      damagePendingAssessment: damagePendingAssessment ?? this.damagePendingAssessment,
      pendingRepairNotes: pendingRepairNotes ?? this.pendingRepairNotes,
      lastRepairCostTzs: lastRepairCostTzs ?? this.lastRepairCostTzs,
      lastRepairInvoiceRef: lastRepairInvoiceRef ?? this.lastRepairInvoiceRef,
      nextServiceDueDate: nextServiceDueDate ?? this.nextServiceDueDate,
      lastServiceDate: lastServiceDate ?? this.lastServiceDate,
      serviceIntervalDays: serviceIntervalDays ?? this.serviceIntervalDays,
      loanedToBusinessUnitId: loanedToBusinessUnitId ?? this.loanedToBusinessUnitId,
      loanedToBusinessUnitName: loanedToBusinessUnitName ?? this.loanedToBusinessUnitName,
      totalLifetimeRepairCostTzs: totalLifetimeRepairCostTzs ?? this.totalLifetimeRepairCostTzs,
      currentDueReturnAtUtc: currentDueReturnAtUtc ?? this.currentDueReturnAtUtc,
      isLongTermCustody: isLongTermCustody ?? this.isLongTermCustody,
    );
  }
}

class ManifestStagedItem {
  final AssetItem asset;
  int quantity;
  String? notes;

  ManifestStagedItem({
    required this.asset,
    this.quantity = 1,
    this.notes,
  });

  double get totalValue => asset.valueTzs * quantity;
}

class PreventiveMaintenanceLog {
  final String id;
  final String assetId;
  final String assetName;
  final String assetTag;
  final DateTime scheduledDate;
  final DateTime? completedDate;
  final String taskDescription;
  final String technicianName;
  final double costTzs;
  final String status; // 'Scheduled', 'Completed', 'Overdue'
  final String? invoiceRef;

  const PreventiveMaintenanceLog({
    required this.id,
    required this.assetId,
    required this.assetName,
    required this.assetTag,
    required this.scheduledDate,
    this.completedDate,
    required this.taskDescription,
    required this.technicianName,
    this.costTzs = 0.0,
    this.status = 'Scheduled',
    this.invoiceRef,
  });

  bool get isOverdue => status != 'Completed' && DateTime.now().isAfter(scheduledDate);
}

class AssetCheckoutRecord {
  final String id;
  final String assetCode;
  final String shortTag;
  final String assetName;
  final int quantity;
  final String purpose; // 'GigOrProject', 'PersonalWorkTool', 'FacilityArea', 'InterCompanyLending'
  final String? projectName;
  final String custodianName;
  final DateTime dispatchedAt;
  final DateTime? returnedAt;
  final bool isDamaged;
  final String? damageNotes;
  final double? repairCostTzs;
  final String? repairInvoiceRef;
  final String? borrowingBusinessUnitId;
  final String? borrowingBusinessUnitName;
  final DateTime? expectedReturnDate;
  final String? waybillNumber;
  final bool isLongTermCustody;
  final String? durationLabel;

  AssetCheckoutRecord({
    required this.id,
    required this.assetCode,
    required this.shortTag,
    required this.assetName,
    required this.quantity,
    required this.purpose,
    this.projectName,
    required this.custodianName,
    required this.dispatchedAt,
    this.returnedAt,
    this.isDamaged = false,
    this.damageNotes,
    this.repairCostTzs,
    this.repairInvoiceRef,
    this.borrowingBusinessUnitId,
    this.borrowingBusinessUnitName,
    this.expectedReturnDate,
    this.waybillNumber,
    this.isLongTermCustody = false,
    this.durationLabel,
  });
}

class AssetRequest {
  final String id;
  final String requestCode;
  final String? assetId;
  final String businessUnitId;
  final String businessUnitName;
  final String officeLocation;
  final String requesterName;
  final String requesterInitials;
  final String department;
  final String assetName;
  final String dates;
  final DateTime? startDate;
  final DateTime? endDate;
  final String businessPurpose;
  final double assetValue;
  final String valueTier; // High value, Medium value
  String status; // Pending, Approved, Rejected, Checked Out, Returned
  String? waybillNumber;

  AssetRequest({
    required this.id,
    required this.requestCode,
    this.assetId,
    this.businessUnitId = '11111111-1111-1111-1111-111111111111',
    this.businessUnitName = 'Magique Media & Film Studios Ltd',
    this.officeLocation = 'Masaki Creative Hub, Dar es Salaam',
    required this.requesterName,
    required this.requesterInitials,
    required this.department,
    required this.assetName,
    required this.dates,
    this.startDate,
    this.endDate,
    required this.businessPurpose,
    required this.assetValue,
    required this.valueTier,
    this.status = 'Pending',
    this.waybillNumber,
  });
}

class BarProduct {
  final String id;
  final String name;
  final String category;
  final String unit;
  final double priceTzs;
  int mainStoreUnits;
  int frontBarUnits;
  final int minReorderPoint;

  BarProduct({
    required this.id,
    required this.name,
    required this.category,
    required this.unit,
    required this.priceTzs,
    required this.mainStoreUnits,
    required this.frontBarUnits,
    required this.minReorderPoint,
  });
}

class BarOrderTicket {
  final String id;
  final String orderCode;
  final String tableNumber;
  final String waiterName;
  final String timeAgo;
  final List<String> items;
  bool isCompleted;

  BarOrderTicket({
    required this.id,
    required this.orderCode,
    required this.tableNumber,
    required this.waiterName,
    required this.timeAgo,
    required this.items,
    this.isCompleted = false,
  });
}

class GrnRecord {
  final String id;
  final String grnCode;
  final String supplier;
  final int units;
  final double totalValueTzs;
  final String submissionTime;
  String status; // Pending, Approved, Rejected

  GrnRecord({
    required this.id,
    required this.grnCode,
    required this.supplier,
    required this.units,
    required this.totalValueTzs,
    required this.submissionTime,
    this.status = 'Pending',
  });
}

class InvoiceLineItem {
  String description;
  int quantity;
  double unitPriceTzs;
  bool applyVat;

  InvoiceLineItem({
    required this.description,
    required this.quantity,
    required this.unitPriceTzs,
    this.applyVat = true,
  });

  double get subtotal => quantity * unitPriceTzs;
  double get vatAmount => applyVat ? subtotal * 0.18 : 0.0;
  double get total => subtotal + vatAmount;
}

class InvoiceRecord {
  final String id;
  final String invoiceNumber;
  final String clientName;
  final String issueDate;
  final String dueDate;
  final double subtotal;
  final double vat;
  final double totalAmount;
  final String status; // Paid, Pending, Overdue
  final List<InvoiceLineItem> items;

  InvoiceRecord({
    required this.id,
    required this.invoiceNumber,
    required this.clientName,
    required this.issueDate,
    required this.dueDate,
    required this.subtotal,
    required this.vat,
    required this.totalAmount,
    required this.status,
    required this.items,
  });
}

class EmployeeAccount {
  final String id;
  final String code;
  final String name;
  final String? email;
  final String roleTitle;
  final String department;
  final String lastLogin;
  String status; // Active, Pending, Locked
  final bool pinResetDue;
  final bool hasPendingInitialCredentials;
  final UserScope scope;
  final AccountStatus accountStatus;
  final String? businessUnitId;
  final String? businessUnitName;
  final String? officeLocation;
  final List<String> secondaryRoles;
  Set<UserCapability> customCapabilities;

  EmployeeAccount({
    required this.id,
    required this.code,
    required this.name,
    this.email,
    required this.roleTitle,
    required this.department,
    required this.lastLogin,
    this.status = 'Active',
    this.pinResetDue = false,
    this.hasPendingInitialCredentials = false,
    this.scope = UserScope.businessUnit,
    this.accountStatus = AccountStatus.active,
    this.businessUnitId,
    this.businessUnitName,
    this.officeLocation,
    this.secondaryRoles = const [],
    Set<UserCapability>? customCapabilities,
  }) : customCapabilities = customCapabilities ?? {};

  List<String> get allRoles {
    final result = <String>[];
    if (roleTitle.trim().isNotEmpty) result.add(roleTitle.trim());
    for (final sec in secondaryRoles) {
      final clean = sec.trim();
      if (clean.isNotEmpty && !result.any((r) => r.toLowerCase() == clean.toLowerCase())) {
        result.add(clean);
      }
    }
    return result;
  }

  Set<UserCapability> get effectiveCapabilities {
    if (customCapabilities.isNotEmpty) {
      return customCapabilities;
    }
    return defaultCapabilitiesForRole(roleTitle);
  }

  bool hasCapability(UserCapability cap) => effectiveCapabilities.contains(cap);

  void toggleCapability(UserCapability cap) {
    if (customCapabilities.contains(cap)) {
      customCapabilities.remove(cap);
    } else {
      customCapabilities.add(cap);
    }
  }

  static Set<UserCapability> defaultCapabilitiesForRole(String roleTitle, {UserRole? role}) {
    if (role == UserRole.systemAdministrator) {
      return Set.from(UserCapability.values);
    }
    if (role == UserRole.managingDirector || role == UserRole.executiveOwner) {
      return {
        UserCapability.viewExecutiveDashboard,
        UserCapability.switchCompanyView,
        UserCapability.viewStaffList,
        UserCapability.viewSecurityAuditLogs,
        UserCapability.accessBarInventory,
        UserCapability.accessInvoicing,
      };
    }
    if (role == UserRole.barOperationsManager ||
        role == UserRole.barSupervisor ||
        role == UserRole.directorOfOperations ||
        role == UserRole.groupBarManager) {
      return {
        UserCapability.viewExecutiveDashboard,
        UserCapability.viewStaffList,
        UserCapability.activateStaff,
        UserCapability.lockUnlockStaff,
        UserCapability.viewSecurityAuditLogs,
        UserCapability.accessBarInventory,
        UserCapability.accessInvoicing,
        UserCapability.modifyCompanySettings,
      };
    }
    if (role == UserRole.assetStoreKeeper || role == UserRole.mainStoreManager) {
      return {
        UserCapability.viewAssets,
        UserCapability.createAssets,
        UserCapability.editAssets,
        UserCapability.dispatchAssets,
        UserCapability.checkInAssets,
        UserCapability.sendToRepair,
        UserCapability.printLabels,
      };
    }
    if (role == UserRole.departmentHead) {
      return {
        UserCapability.viewAssets,
        UserCapability.dispatchAssets,
        UserCapability.checkInAssets,
        UserCapability.viewStaffList,
      };
    }
    if (role == UserRole.inventoryAuditor) {
      return {
        UserCapability.viewAssets,
        UserCapability.printLabels,
        UserCapability.viewSecurityAuditLogs,
      };
    }
    if (role == UserRole.accountantBilling) {
      return {
        UserCapability.viewAssets,
        UserCapability.viewAssetFinancials,
        UserCapability.accessInvoicing,
        UserCapability.settleRepairPayment,
      };
    }
    if (role == UserRole.frontBarBartender) return {};
    if (role == UserRole.waiterFloorStaff ||
        role == UserRole.barCashier ||
        role == UserRole.kitchenChef ||
        role == UserRole.barSupervisor) {
      return {
        UserCapability.accessBarInventory,
      };
    }

    // Resilient string matching (case-insensitive and whitespace-stripped)
    final norm = roleTitle.replaceAll(' ', '').replaceAll('/', '').replaceAll('&', '').toLowerCase();
    if (norm.contains('administrator')) {
      return Set.from(UserCapability.values);
    }
    if (norm.contains('managingdirector') || norm.contains('executiveowner') || norm.contains('owner')) {
      return {
        UserCapability.viewExecutiveDashboard,
        UserCapability.switchCompanyView,
        UserCapability.viewStaffList,
        UserCapability.viewSecurityAuditLogs,
        UserCapability.accessBarInventory,
        UserCapability.accessInvoicing,
      };
    }
    if (norm.contains('storekeeper') || norm.contains('storemanager') || norm.contains('assetstore')) {
      return {
        UserCapability.viewAssets,
        UserCapability.createAssets,
        UserCapability.editAssets,
        UserCapability.dispatchAssets,
        UserCapability.checkInAssets,
        UserCapability.sendToRepair,
        UserCapability.printLabels,
      };
    }
    if (norm.contains('departmenthead')) {
      return {
        UserCapability.viewAssets,
        UserCapability.dispatchAssets,
        UserCapability.checkInAssets,
        UserCapability.viewStaffList,
      };
    }
    if (norm.contains('auditor')) {
      return {
        UserCapability.viewAssets,
        UserCapability.printLabels,
        UserCapability.viewSecurityAuditLogs,
      };
    }
    if (norm.contains('accountant') || norm.contains('billing')) {
      return {
        UserCapability.viewAssets,
        UserCapability.viewAssetFinancials,
        UserCapability.accessInvoicing,
        UserCapability.settleRepairPayment,
      };
    }
    if (norm.contains('bartender')) return {};
    if (norm.contains('bar') || norm.contains('waiter')) {
      return {
        UserCapability.accessBarInventory,
      };
    }
    // Default staff / requester:
    return {
      UserCapability.viewAssets,
      UserCapability.checkInAssets,
    };
  }
}
