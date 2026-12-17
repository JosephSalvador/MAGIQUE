import 'app_models.dart';

class SettingsCapabilities {
  final bool canManageOrganization;
  final bool canManageSecurityPolicies;
  final bool canManageFinance;
  final bool canManageNotifications;
  final bool canBindLocalHardware;
  final bool canManageHardwareRegistry;
  final bool isGlobalScope;
  final List<String> permissions;

  const SettingsCapabilities({
    required this.canManageOrganization,
    required this.canManageSecurityPolicies,
    required this.canManageFinance,
    required this.canManageNotifications,
    required this.canBindLocalHardware,
    required this.canManageHardwareRegistry,
    required this.isGlobalScope,
    this.permissions = const [],
  });

  bool get canAccessHardwareSection => canBindLocalHardware || canManageHardwareRegistry;

  factory SettingsCapabilities.fromJson(Map<String, dynamic> json) {
    return SettingsCapabilities(
      canManageOrganization: json['canManageOrganization'] == true,
      canManageSecurityPolicies: json['canManageSecurityPolicies'] == true,
      canManageFinance: json['canManageFinance'] == true,
      canManageNotifications: json['canManageNotifications'] == true,
      canBindLocalHardware: json['canBindLocalHardware'] == true,
      canManageHardwareRegistry: json['canManageHardwareRegistry'] == true,
      isGlobalScope: json['isGlobalScope'] == true,
      permissions: ((json['permissions'] as List<dynamic>?) ?? const [])
          .map((e) => e.toString())
          .toList(),
    );
  }

  /// Exact 1:1 mirror of backend `RolePermissionMatrix` for offline / initial render before API hydration.
  factory SettingsCapabilities.fromRoleFallback(UserRole role) {
    switch (role) {
      case UserRole.managingDirector:
        return const SettingsCapabilities(
          canManageOrganization: true,
          canManageSecurityPolicies: true,
          canManageFinance: true,
          canManageNotifications: true,
          canBindLocalHardware: true,
          canManageHardwareRegistry: true,
          isGlobalScope: true,
          permissions: [
            'settings:read',
            'settings:org-manage',
            'settings:security-manage',
            'settings:finance-manage',
            'settings:notifications-manage',
            'hardware:bind-local',
            'hardware:registry-manage',
          ],
        );
      case UserRole.systemAdministrator:
        return const SettingsCapabilities(
          canManageOrganization: true,
          canManageSecurityPolicies: true,
          canManageFinance: false,
          canManageNotifications: true,
          canBindLocalHardware: true,
          canManageHardwareRegistry: true,
          isGlobalScope: true,
          permissions: [
            'settings:read',
            'settings:org-manage',
            'settings:security-manage',
            'settings:notifications-manage',
            'hardware:bind-local',
            'hardware:registry-manage',
          ],
        );
      case UserRole.accountantBilling:
        return const SettingsCapabilities(
          canManageOrganization: false,
          canManageSecurityPolicies: false,
          canManageFinance: true,
          canManageNotifications: false,
          canBindLocalHardware: true,
          canManageHardwareRegistry: false,
          isGlobalScope: false,
          permissions: [
            'settings:read',
            'settings:finance-manage',
            'hardware:bind-local',
          ],
        );
      case UserRole.assetStoreKeeper:
      case UserRole.mainStoreManager:
      case UserRole.barOperationsManager:
        return const SettingsCapabilities(
          canManageOrganization: false,
          canManageSecurityPolicies: false,
          canManageFinance: false,
          canManageNotifications: false,
          canBindLocalHardware: true,
          canManageHardwareRegistry: true,
          isGlobalScope: false,
          permissions: [
            'settings:read',
            'hardware:bind-local',
            'hardware:registry-manage',
          ],
        );
      case UserRole.frontBarBartender:
      case UserRole.barCashier:
      case UserRole.barSupervisor:
        return const SettingsCapabilities(
          canManageOrganization: false,
          canManageSecurityPolicies: false,
          canManageFinance: false,
          canManageNotifications: false,
          canBindLocalHardware: true,
          canManageHardwareRegistry: false,
          isGlobalScope: false,
          permissions: [
            'settings:read',
            'hardware:bind-local',
          ],
        );
      case UserRole.waiterFloorStaff:
      case UserRole.kitchenChef:
      case UserRole.employeeRequester:
      case UserRole.departmentHead:
      case UserRole.inventoryAuditor:
        return const SettingsCapabilities(
          canManageOrganization: false,
          canManageSecurityPolicies: false,
          canManageFinance: false,
          canManageNotifications: false,
          canBindLocalHardware: false,
          canManageHardwareRegistry: false,
          isGlobalScope: false,
          permissions: ['settings:read'],
        );
    }
  }
}

class OrganizationProfileData {
  final String holdingName;
  final String hqAddress;
  final String tinNumber;
  final String vrnNumber;
  final String contactEmail;
  final String contactPhone;
  final String defaultCurrency;
  final String companyLogo;
  final String tagline;
  final String website;

  const OrganizationProfileData({
    this.holdingName = 'Magical Network (Magique Group Ltd.)',
    this.hqAddress = 'Mikocheni, Industrial Way Road, Suredi Street, Dar es Salaam',
    this.tinNumber = '145-882-901',
    this.vrnNumber = '40-228193-X',
    this.contactEmail = 'info@magicalnetwork.co.tz',
    this.contactPhone = '+255 686 430 127',
    this.defaultCurrency = 'TZS',
    this.companyLogo = 'assets/icons/app_icon.png',
    this.tagline = 'Audiovisual Systems, Cinema Production & Luxury Hospitality',
    this.website = 'www.magiquegroup.com',
  });

  factory OrganizationProfileData.fromJson(Map<String, dynamic> json) {
    return OrganizationProfileData(
      holdingName: (json['holdingName'] ?? 'Magical Network (Magique Group Ltd.)').toString(),
      hqAddress: (json['hqAddress'] ?? '').toString(),
      tinNumber: (json['tinNumber'] ?? '').toString(),
      vrnNumber: (json['vrnNumber'] ?? '').toString(),
      contactEmail: (json['contactEmail'] ?? '').toString(),
      contactPhone: (json['contactPhone'] ?? '').toString(),
      defaultCurrency: (json['defaultCurrency'] ?? 'TZS').toString(),
      companyLogo: (json['companyLogo'] ?? 'assets/icons/app_icon.png').toString(),
      tagline: (json['tagline'] ?? 'Audiovisual Systems, Cinema Production & Luxury Hospitality').toString(),
      website: (json['website'] ?? 'www.magiquegroup.com').toString(),
    );
  }
}

class PolicySettingsData {
  final bool requireDualPinCheckout;
  final bool forceFirstLoginPinRotation;
  final int maxLoginAttempts;
  final int maxPinAttempts;
  final bool barAutoRestockAlerts;
  final bool barMandatoryBlindAudit;
  final bool enforceCreditLimitHold;

  const PolicySettingsData({
    this.requireDualPinCheckout = true,
    this.forceFirstLoginPinRotation = true,
    this.maxLoginAttempts = 5,
    this.maxPinAttempts = 3,
    this.barAutoRestockAlerts = true,
    this.barMandatoryBlindAudit = true,
    this.enforceCreditLimitHold = true,
  });

  factory PolicySettingsData.fromJson(Map<String, dynamic> json) {
    return PolicySettingsData(
      requireDualPinCheckout: json['requireDualPinCheckout'] != false,
      forceFirstLoginPinRotation: json['forceFirstLoginPinRotation'] != false,
      maxLoginAttempts: (json['maxLoginAttempts'] as num?)?.toInt() ?? 5,
      maxPinAttempts: (json['maxPinAttempts'] as num?)?.toInt() ?? 3,
      barAutoRestockAlerts: json['barAutoRestockAlerts'] != false,
      barMandatoryBlindAudit: json['barMandatoryBlindAudit'] != false,
      enforceCreditLimitHold: json['enforceCreditLimitHold'] != false,
    );
  }
}

class SequencePreviewData {
  final String prefix;
  final int currentValue;
  final String nextPreview;

  const SequencePreviewData({
    required this.prefix,
    required this.currentValue,
    required this.nextPreview,
  });

  factory SequencePreviewData.fromJson(Map<String, dynamic> json) {
    return SequencePreviewData(
      prefix: (json['prefix'] ?? '').toString(),
      currentValue: (json['currentValue'] as num?)?.toInt() ?? 0,
      nextPreview: (json['nextPreview'] ?? '').toString(),
    );
  }
}

class FinanceSettingsData {
  final double defaultVatPercent;
  final int defaultPaymentTermsDays;
  final String baseCurrency;
  final bool traEfdEnabled;
  final String invoiceFooterNote;
  final List<SequencePreviewData> codeSequences;

  // Banking & Digital Disbursements
  final String bankName;
  final String bankAccountName;
  final String bankAccountNumber;
  final String bankSwift;
  final String bankBranch;
  final String lipaNamba;

  // Document Templates & Logistics Waybill Defaults
  final String invoiceTemplateStyle; // 'corporate', 'minimalist', 'industrial'
  final int quotationValidityDays;
  final String deliveryNoteDisclaimer;

  const FinanceSettingsData({
    this.defaultVatPercent = 18.0,
    this.defaultPaymentTermsDays = 14,
    this.baseCurrency = 'TZS',
    this.traEfdEnabled = false,
    this.invoiceFooterNote = 'Thank you for doing business with Magique Group.',
    this.codeSequences = const [],
    this.bankName = 'CRDB Bank Plc',
    this.bankAccountName = 'Magique Group Limited',
    this.bankAccountNumber = '0150244982100',
    this.bankSwift = 'CORUTZTZ',
    this.bankBranch = 'Oysterbay Corporate Branch',
    this.lipaNamba = '5549210 (M-Pesa / Tigo Pesa)',
    this.invoiceTemplateStyle = 'corporate',
    this.quotationValidityDays = 14,
    this.deliveryNoteDisclaimer = 'All equipment dispatched in good working order. The recipient assumes operational custody upon signature.',
  });

  factory FinanceSettingsData.fromJson(Map<String, dynamic> json) {
    return FinanceSettingsData(
      defaultVatPercent: (json['defaultVatPercent'] as num?)?.toDouble() ?? 18.0,
      defaultPaymentTermsDays: (json['defaultPaymentTermsDays'] as num?)?.toInt() ?? 14,
      baseCurrency: (json['baseCurrency'] ?? 'TZS').toString(),
      traEfdEnabled: json['traEfdEnabled'] == true,
      invoiceFooterNote: (json['invoiceFooterNote'] ?? 'Thank you for doing business with Magique Group.').toString(),
      codeSequences: ((json['codeSequences'] as List<dynamic>?) ?? const [])
          .map((e) => SequencePreviewData.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      bankName: (json['bankName'] ?? 'CRDB Bank Plc').toString(),
      bankAccountName: (json['bankAccountName'] ?? 'Magique Group Limited').toString(),
      bankAccountNumber: (json['bankAccountNumber'] ?? '0150244982100').toString(),
      bankSwift: (json['bankSwift'] ?? 'CORUTZTZ').toString(),
      bankBranch: (json['bankBranch'] ?? 'Oysterbay Corporate Branch').toString(),
      lipaNamba: (json['lipaNamba'] ?? '5549210 (M-Pesa / Tigo Pesa)').toString(),
      invoiceTemplateStyle: (json['invoiceTemplateStyle'] ?? 'corporate').toString(),
      quotationValidityDays: (json['quotationValidityDays'] as num?)?.toInt() ?? 14,
      deliveryNoteDisclaimer: (json['deliveryNoteDisclaimer'] ?? 'All equipment dispatched in good working order. The recipient assumes operational custody upon signature.').toString(),
    );
  }
}

class NotificationSettingsData {
  final bool sseEnabled;
  final bool emailEnabled;
  final bool webhookEnabled;
  final bool hasWebhookUrl;
  final String smtpHost;
  final String smtpFrom;

  const NotificationSettingsData({
    this.sseEnabled = true,
    this.emailEnabled = false,
    this.webhookEnabled = false,
    this.hasWebhookUrl = false,
    this.smtpHost = '',
    this.smtpFrom = 'noreply@magicalnetwork.co.tz',
  });

  factory NotificationSettingsData.fromJson(Map<String, dynamic> json) {
    return NotificationSettingsData(
      sseEnabled: json['sseEnabled'] != false,
      emailEnabled: json['emailEnabled'] == true,
      webhookEnabled: json['webhookEnabled'] == true,
      hasWebhookUrl: json['hasWebhookUrl'] == true,
      smtpHost: (json['smtpHost'] ?? '').toString(),
      smtpFrom: (json['smtpFrom'] ?? '').toString(),
    );
  }
}

class HardwareDeviceRecord {
  final String id;
  final String businessUnitId;
  final String businessUnitName;
  final String? locationId;
  final String? locationName;
  final String deviceCode;
  final String name;
  final String deviceType;
  final String connectionType;
  final String connectionTarget;
  final int? port;
  final int? paperWidthMm;
  final int? labelHeightMm;
  final String protocol;
  final bool autoCut;
  final bool openCashDrawerOnCash;
  final bool isDefaultForLocation;
  final bool isActive;
  final DateTime? lastTestedAt;
  final String? lastTestStatus;
  final String? notes;

  const HardwareDeviceRecord({
    required this.id,
    required this.businessUnitId,
    required this.businessUnitName,
    this.locationId,
    this.locationName,
    required this.deviceCode,
    required this.name,
    required this.deviceType,
    required this.connectionType,
    required this.connectionTarget,
    this.port,
    this.paperWidthMm,
    this.labelHeightMm,
    required this.protocol,
    this.autoCut = true,
    this.openCashDrawerOnCash = false,
    this.isDefaultForLocation = false,
    this.isActive = true,
    this.lastTestedAt,
    this.lastTestStatus,
    this.notes,
  });

  factory HardwareDeviceRecord.fromJson(Map<String, dynamic> json) {
    return HardwareDeviceRecord(
      id: (json['id'] ?? '').toString(),
      businessUnitId: (json['businessUnitId'] ?? '').toString(),
      businessUnitName: (json['businessUnitName'] ?? '').toString(),
      locationId: json['locationId']?.toString(),
      locationName: json['locationName']?.toString(),
      deviceCode: (json['deviceCode'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      deviceType: (json['deviceType'] ?? 'ReceiptPrinter').toString(),
      connectionType: (json['connectionType'] ?? 'WindowsSpooler').toString(),
      connectionTarget: (json['connectionTarget'] ?? '').toString(),
      port: (json['port'] as num?)?.toInt(),
      paperWidthMm: (json['paperWidthMm'] as num?)?.toInt(),
      labelHeightMm: (json['labelHeightMm'] as num?)?.toInt(),
      protocol: (json['protocol'] ?? 'EscPos').toString(),
      autoCut: json['autoCut'] != false,
      openCashDrawerOnCash: json['openCashDrawerOnCash'] == true,
      isDefaultForLocation: json['isDefaultForLocation'] == true,
      isActive: json['isActive'] != false,
      lastTestedAt: json['lastTestedAt'] != null ? DateTime.tryParse(json['lastTestedAt'].toString()) : null,
      lastTestStatus: json['lastTestStatus']?.toString(),
      notes: json['notes']?.toString(),
    );
  }
}

class LocationRecord {
  final String id;
  final String businessUnitId;
  final String code;
  final String name;
  final String locationType;
  final String address;
  final bool isPrimary;
  final bool isActive;

  const LocationRecord({
    required this.id,
    required this.businessUnitId,
    required this.code,
    required this.name,
    required this.locationType,
    required this.address,
    required this.isPrimary,
    required this.isActive,
  });

  factory LocationRecord.fromJson(Map<String, dynamic> json) {
    return LocationRecord(
      id: (json['id'] ?? '').toString(),
      businessUnitId: (json['businessUnitId'] ?? '').toString(),
      code: (json['code'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      locationType: (json['locationType'] ?? 'Branch').toString(),
      address: (json['address'] ?? '').toString(),
      isPrimary: json['isPrimary'] == true,
      isActive: json['isActive'] != false,
    );
  }
}

class DepartmentRecord {
  final String id;
  final String code;
  final String name;
  final String? description;

  const DepartmentRecord({
    required this.id,
    required this.code,
    required this.name,
    this.description,
  });

  factory DepartmentRecord.fromJson(Map<String, dynamic> json) {
    return DepartmentRecord(
      id: (json['id'] ?? '').toString(),
      code: (json['code'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      description: json['description']?.toString(),
    );
  }
}

class SystemHealthData {
  final String status;
  final String databaseStatus;
  final int databaseLatencyMs;
  final int businessUnitsCount;
  final int activeUsersCount;
  final int hardwareDevicesCount;
  final DateTime? serverUtcTime;
  final String schemaArchitecture;

  const SystemHealthData({
    required this.status,
    required this.databaseStatus,
    required this.databaseLatencyMs,
    required this.businessUnitsCount,
    required this.activeUsersCount,
    required this.hardwareDevicesCount,
    this.serverUtcTime,
    required this.schemaArchitecture,
  });

  factory SystemHealthData.fromJson(Map<String, dynamic> json) {
    return SystemHealthData(
      status: (json['status'] ?? 'Unknown').toString(),
      databaseStatus: (json['databaseStatus'] ?? 'Unknown').toString(),
      databaseLatencyMs: (json['databaseLatencyMs'] as num?)?.toInt() ?? 0,
      businessUnitsCount: (json['businessUnitsCount'] as num?)?.toInt() ?? 0,
      activeUsersCount: (json['activeUsersCount'] as num?)?.toInt() ?? 0,
      hardwareDevicesCount: (json['hardwareDevicesCount'] as num?)?.toInt() ?? 0,
      serverUtcTime: json['serverUtcTime'] != null ? DateTime.tryParse(json['serverUtcTime'].toString()) : null,
      schemaArchitecture: (json['schemaArchitecture'] ?? '').toString(),
    );
  }
}
