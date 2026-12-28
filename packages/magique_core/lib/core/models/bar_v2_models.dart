class DutyExposureModel {
  final double unpaidBillsTzs;
  final double attendantCashCollectedTzs;
  final double cashierCollectedPaymentsTzs;
  final double cardAndMobileTzs;
  final double cashHandedOverTzs;
  final double netCashExposureTzs;
  final double configuredThresholdTzs;
  final bool thresholdEnabled;
  final bool exceedsOrReachesThreshold;

  const DutyExposureModel({
    this.unpaidBillsTzs = 0,
    this.attendantCashCollectedTzs = 0,
    this.cashierCollectedPaymentsTzs = 0,
    this.cardAndMobileTzs = 0,
    this.cashHandedOverTzs = 0,
    this.netCashExposureTzs = 0,
    this.configuredThresholdTzs = 0,
    this.thresholdEnabled = false,
    this.exceedsOrReachesThreshold = false,
  });

  factory DutyExposureModel.fromJson(Map<String, dynamic> j) => DutyExposureModel(
        unpaidBillsTzs: _d(j['unpaidBillsTzs']),
        attendantCashCollectedTzs: _d(j['attendantCashCollectedTzs']),
        cashierCollectedPaymentsTzs: _d(j['cashierCollectedPaymentsTzs']),
        cardAndMobileTzs: _d(j['cardAndMobileTzs']),
        cashHandedOverTzs: _d(j['cashHandedOverTzs']),
        netCashExposureTzs: _d(j['netCashExposureTzs']),
        configuredThresholdTzs: _d(j['configuredThresholdTzs']),
        thresholdEnabled: j['thresholdEnabled'] == true,
        exceedsOrReachesThreshold: j['exceedsOrReachesThreshold'] == true,
      );
}

class StockEntryLockModel {
  final String id;
  final String locationName;
  final String sessionType;
  final String startedByName;
  final String status;
  final DateTime? expiresAtUtc;
  final String? barStationId;

  const StockEntryLockModel({
    required this.id,
    required this.locationName,
    required this.sessionType,
    required this.startedByName,
    required this.status,
    this.expiresAtUtc,
    this.barStationId,
  });

  factory StockEntryLockModel.fromJson(Map<String, dynamic> j) => StockEntryLockModel(
        id: (j['id'] ?? '').toString(),
        locationName: (j['locationName'] ?? 'Outlet').toString(),
        sessionType: (j['sessionType'] ?? 'StockEntry').toString(),
        startedByName: (j['startedByName'] ?? '').toString(),
        status: (j['status'] ?? 'Active').toString(),
        barStationId: j['barStationId']?.toString(),
        expiresAtUtc: j['expiresAtUtc'] != null ? DateTime.tryParse(j['expiresAtUtc'].toString()) : null,
      );
}

class CustomerPrepaidModel {
  final String id;
  final String fullName;
  final String phoneNumber;
  final String currencyCode;
  final double balanceTzs;
  final String source;

  const CustomerPrepaidModel({
    required this.id,
    required this.fullName,
    required this.phoneNumber,
    this.currencyCode = 'TZS',
    this.balanceTzs = 0,
    this.source = 'Customer Prepaid Ledger',
  });

  factory CustomerPrepaidModel.fromJson(Map<String, dynamic> j) => CustomerPrepaidModel(
        id: (j['id'] ?? '').toString(),
        fullName: (j['fullName'] ?? '').toString(),
        phoneNumber: (j['phoneNumber'] ?? '').toString(),
        currencyCode: (j['currencyCode'] ?? 'TZS').toString(),
        balanceTzs: _d(j['balanceTzs']),
        source: (j['source'] ?? 'Customer Prepaid Ledger').toString(),
      );
}

class StockSheetLineModel {
  final String barProductId;
  final String productCode;
  final String productName;
  final String unitName;
  final double opening;
  final double purchases;
  final double received;
  final double issued;
  final double preparation;
  final double total;
  final double sales;
  final double recipe;
  final double breakages;
  final double system;
  double closing;
  double variance;
  String remarks;
  final double stockSales;
  final double posSales;
  final double unitCostTzs;
  final double unitSellingPriceTzs;

  StockSheetLineModel({
    required this.barProductId,
    required this.productCode,
    required this.productName,
    required this.unitName,
    this.opening = 0,
    this.purchases = 0,
    this.received = 0,
    this.issued = 0,
    this.preparation = 0,
    this.total = 0,
    this.sales = 0,
    this.recipe = 0,
    this.breakages = 0,
    this.system = 0,
    this.closing = 0,
    this.variance = 0,
    this.remarks = '',
    this.stockSales = 0,
    this.posSales = 0,
    this.unitCostTzs = 0,
    this.unitSellingPriceTzs = 0,
  });

  factory StockSheetLineModel.fromJson(Map<String, dynamic> j) => StockSheetLineModel(
        barProductId: (j['barProductId'] ?? '').toString(),
        productCode: (j['productCode'] ?? '').toString(),
        productName: (j['productName'] ?? '').toString(),
        unitName: (j['unitName'] ?? 'Unit').toString(),
        opening: _d(j['opening']),
        purchases: _d(j['purchases']),
        received: _d(j['received']),
        issued: _d(j['issued']),
        preparation: _d(j['preparation']),
        total: _d(j['total']),
        sales: _d(j['sales']),
        recipe: _d(j['recipe']),
        breakages: _d(j['breakages']),
        system: _d(j['system']),
        closing: _d(j['closing']),
        variance: _d(j['variance']),
        remarks: (j['remarks'] ?? '').toString(),
        stockSales: _d(j['stockSales']),
        posSales: _d(j['posSales']),
        unitCostTzs: _d(j['unitCostTzs']),
        unitSellingPriceTzs: _d(j['unitSellingPriceTzs']),
      );

  Map<String, dynamic> toSaveJson() => {
        'barProductId': barProductId,
        'closing': closing,
        'remarks': remarks,
      };
}

class ItemProfitRowModel {
  final String? productId;
  final String productName;
  final int qty;
  final double unitPrice;
  final double discount;
  final double totalSales;
  final double turnover;
  final bool costAvailable;
  final double? unitCost;
  final double? totalCost;
  final double? profit;
  final double? marginPercent;
  final String costStatus;

  const ItemProfitRowModel({
    this.productId,
    required this.productName,
    required this.qty,
    required this.unitPrice,
    required this.discount,
    required this.totalSales,
    required this.turnover,
    required this.costAvailable,
    this.unitCost,
    this.totalCost,
    this.profit,
    this.marginPercent,
    required this.costStatus,
  });

  factory ItemProfitRowModel.fromJson(Map<String, dynamic> j) => ItemProfitRowModel(
        productId: j['productId']?.toString(),
        productName: (j['productName'] ?? '').toString(),
        qty: (j['qty'] as num?)?.toInt() ?? 0,
        unitPrice: _d(j['unitPrice']),
        discount: _d(j['discount']),
        totalSales: _d(j['totalSales']),
        turnover: _d(j['turnover']),
        costAvailable: j['costAvailable'] == true,
        unitCost: j['unitCost'] != null ? _d(j['unitCost']) : null,
        totalCost: j['totalCost'] != null ? _d(j['totalCost']) : null,
        profit: j['profit'] != null ? _d(j['profit']) : null,
        marginPercent: j['marginPercent'] != null ? _d(j['marginPercent']) : null,
        costStatus: (j['costStatus'] ?? 'MISSING_COST').toString(),
      );
}

double _d(Object? v) => v is num ? v.toDouble() : double.tryParse(v?.toString() ?? '') ?? 0.0;
