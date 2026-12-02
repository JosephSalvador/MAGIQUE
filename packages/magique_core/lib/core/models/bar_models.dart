// Multi-Counter Bar & Lounge Hospitality OS — Typed Frontend Models

class BarStationModel {
  final String id;
  final String businessUnitId;
  final String code;
  final String name;
  final String stationType;
  final String defaultPaymentMode;
  final bool isIndependentSettlement;
  final String? operatorOrVendorName;
  final bool tracksStock;
  final int activeTicketCount;

  const BarStationModel({
    required this.id,
    required this.businessUnitId,
    required this.code,
    required this.name,
    required this.stationType,
    required this.defaultPaymentMode,
    required this.isIndependentSettlement,
    this.operatorOrVendorName,
    required this.tracksStock,
    this.activeTicketCount = 0,
  });

  factory BarStationModel.fromJson(Map<String, dynamic> j) => BarStationModel(
        id: (j['id'] ?? '').toString(),
        businessUnitId: (j['businessUnitId'] ?? '').toString(),
        code: (j['code'] ?? '').toString(),
        name: (j['name'] ?? '').toString(),
        stationType: (j['stationType'] ?? 'LocalBeerAndSoda').toString(),
        defaultPaymentMode: (j['defaultPaymentMode'] ?? 'PayFirst').toString(),
        isIndependentSettlement: j['isIndependentSettlement'] == true,
        operatorOrVendorName: j['operatorOrVendorName']?.toString(),
        tracksStock: j['tracksStock'] != false,
        activeTicketCount: (j['activeTicketCount'] as num?)?.toInt() ?? 0,
      );
}

class VenueTableModel {
  final String id;
  final String venueZoneId;
  final String label;
  final int capacity;
  final bool hasOpenTab;
  final String? activeOrderId;
  final double activeTabTotalTzs;

  const VenueTableModel({
    required this.id,
    required this.venueZoneId,
    required this.label,
    required this.capacity,
    required this.hasOpenTab,
    this.activeOrderId,
    required this.activeTabTotalTzs,
  });

  factory VenueTableModel.fromJson(Map<String, dynamic> j) => VenueTableModel(
        id: (j['id'] ?? '').toString(),
        venueZoneId: (j['venueZoneId'] ?? '').toString(),
        label: (j['label'] ?? '').toString(),
        capacity: (j['capacity'] as num?)?.toInt() ?? 4,
        hasOpenTab: j['hasOpenTab'] == true,
        activeOrderId: j['activeOrderId']?.toString(),
        activeTabTotalTzs: (j['activeTabTotalTzs'] as num?)?.toDouble() ?? 0,
      );
}

class VenueZoneModel {
  final String id;
  final String code;
  final String name;
  final String paymentMode; // PayFirst | OpenTab
  final double? maxTabLimitTzs;
  final List<VenueTableModel> tables;

  const VenueZoneModel({
    required this.id,
    required this.code,
    required this.name,
    required this.paymentMode,
    this.maxTabLimitTzs,
    required this.tables,
  });

  bool get isPayFirst => paymentMode.toLowerCase() == 'payfirst';

  factory VenueZoneModel.fromJson(Map<String, dynamic> j) => VenueZoneModel(
        id: (j['id'] ?? '').toString(),
        code: (j['code'] ?? '').toString(),
        name: (j['name'] ?? '').toString(),
        paymentMode: (j['paymentMode'] ?? 'PayFirst').toString(),
        maxTabLimitTzs: (j['maxTabLimitTzs'] as num?)?.toDouble(),
        tables: ((j['tables'] as List<dynamic>?) ?? [])
            .map((e) => VenueTableModel.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class BarCatalogItem {
  final String id;
  final String businessUnitId;
  final String? defaultStationId;
  final String stationName;
  final String code;
  final String name;
  final String category;
  final String unitType;
  final String trackingMode; // CrateAndUnit | BottleAndTot | PortionOrService
  final int unitsPerCrate;
  final int totsPerBottle;
  final bool allowWholeBottleSale;
  final bool allowTotSale;
  final double costPriceTzs;
  final double priceTzs;
  final double totSellingPriceTzs;
  final int? emptyBottleWeightGrams;
  final int? fullBottleWeightGrams;
  final double pourToleranceTots;
  int mainStoreUnits;
  int counterSealedUnits;
  double counterOpenFraction;
  int emptyBottlesOnHand;
  final int minReorderPoint;
  final bool needsRestock;
  final bool requiresEmptyBottleReturn;

  BarCatalogItem({
    required this.id,
    required this.businessUnitId,
    this.defaultStationId,
    required this.stationName,
    required this.code,
    required this.name,
    required this.category,
    required this.unitType,
    required this.trackingMode,
    this.unitsPerCrate = 24,
    this.totsPerBottle = 25,
    this.allowWholeBottleSale = true,
    this.allowTotSale = false,
    this.costPriceTzs = 0,
    required this.priceTzs,
    this.totSellingPriceTzs = 0,
    this.emptyBottleWeightGrams,
    this.fullBottleWeightGrams,
    this.pourToleranceTots = 2.0,
    required this.mainStoreUnits,
    required this.counterSealedUnits,
    this.counterOpenFraction = 0,
    this.emptyBottlesOnHand = 0,
    this.minReorderPoint = 6,
    this.needsRestock = false,
    this.requiresEmptyBottleReturn = true,
  });

  bool get isBottleAndTot => trackingMode == 'BottleAndTot';
  bool get isCrateAndUnit => trackingMode == 'CrateAndUnit';
  bool get isPortion => trackingMode == 'PortionOrService';
  bool get supportsScale =>
      emptyBottleWeightGrams != null &&
      fullBottleWeightGrams != null &&
      fullBottleWeightGrams! > emptyBottleWeightGrams!;

  String get mainStoreFormatted {
    if (isPortion) return '—';
    if (unitsPerCrate > 1 && mainStoreUnits >= unitsPerCrate) {
      final crates = mainStoreUnits ~/ unitsPerCrate;
      final loose = mainStoreUnits % unitsPerCrate;
      return loose > 0 ? '${crates}cr + $loose' : '${crates}cr ($mainStoreUnits)';
    }
    return '$mainStoreUnits $unitType';
  }

  String get counterStockFormatted {
    if (isPortion) return 'Made to Order';
    if (isBottleAndTot && counterOpenFraction > 0.01) {
      final pct = (counterOpenFraction * 100).round();
      return '$counterSealedUnits + $pct%';
    }
    return '$counterSealedUnits $unitType';
  }

  factory BarCatalogItem.fromJson(Map<String, dynamic> j) => BarCatalogItem(
        id: (j['id'] ?? '').toString(),
        businessUnitId: (j['businessUnitId'] ?? '').toString(),
        defaultStationId: j['defaultStationId']?.toString(),
        stationName: (j['stationName'] ?? 'Counter').toString(),
        code: (j['code'] ?? '').toString(),
        name: (j['name'] ?? '').toString(),
        category: (j['category'] ?? '').toString(),
        unitType: (j['unitType'] ?? 'BTL').toString(),
        trackingMode: (j['trackingMode'] ?? 'CrateAndUnit').toString(),
        unitsPerCrate: (j['unitsPerCrate'] as num?)?.toInt() ?? 24,
        totsPerBottle: (j['totsPerBottle'] as num?)?.toInt() ?? 25,
        allowWholeBottleSale: j['allowWholeBottleSale'] != false,
        allowTotSale: j['allowTotSale'] == true,
        costPriceTzs: (j['costPriceTzs'] as num?)?.toDouble() ?? 0,
        priceTzs: (j['priceTzs'] as num?)?.toDouble() ?? 0,
        totSellingPriceTzs: (j['totSellingPriceTzs'] as num?)?.toDouble() ?? 0,
        emptyBottleWeightGrams: (j['emptyBottleWeightGrams'] as num?)?.toInt(),
        fullBottleWeightGrams: (j['fullBottleWeightGrams'] as num?)?.toInt(),
        pourToleranceTots: (j['pourToleranceTots'] as num?)?.toDouble() ?? 2.0,
        mainStoreUnits: (j['mainStoreUnits'] as num?)?.toInt() ?? 0,
        counterSealedUnits: (j['counterSealedUnits'] as num?)?.toInt() ?? 0,
        counterOpenFraction: (j['counterOpenFraction'] as num?)?.toDouble() ?? 0,
        emptyBottlesOnHand: (j['emptyBottlesOnHand'] as num?)?.toInt() ?? 0,
        minReorderPoint: (j['minReorderPoint'] as num?)?.toInt() ?? 6,
        needsRestock: j['needsRestock'] == true,
        requiresEmptyBottleReturn: j['requiresEmptyBottleReturn'] != false,
      );
}

class BarRecipeModel {
  final String id;
  final String code;
  final String name;
  final String category;
  final double sellingPriceTzs;

  const BarRecipeModel({
    required this.id,
    required this.code,
    required this.name,
    required this.category,
    required this.sellingPriceTzs,
  });

  factory BarRecipeModel.fromJson(Map<String, dynamic> j) => BarRecipeModel(
        id: (j['id'] ?? '').toString(),
        code: (j['code'] ?? '').toString(),
        name: (j['name'] ?? '').toString(),
        category: (j['category'] ?? 'Cocktail').toString(),
        sellingPriceTzs: (j['sellingPriceTzs'] as num?)?.toDouble() ?? 0,
      );
}

class BarGrnModel {
  final String id;
  final String grnNumber;
  final String barProductId;
  final String productName;
  final String supplierName;
  final String? supplierInvoiceRef;
  final int cratesReceived;
  final int looseUnitsReceived;
  final int totalUnits;
  final double totalCostTzs;
  final String status;
  final String submittedByName;
  final String? approvedByName;

  const BarGrnModel({
    required this.id,
    required this.grnNumber,
    required this.barProductId,
    required this.productName,
    required this.supplierName,
    this.supplierInvoiceRef,
    required this.cratesReceived,
    required this.looseUnitsReceived,
    required this.totalUnits,
    required this.totalCostTzs,
    required this.status,
    required this.submittedByName,
    this.approvedByName,
  });

  factory BarGrnModel.fromJson(Map<String, dynamic> j) => BarGrnModel(
        id: (j['id'] ?? '').toString(),
        grnNumber: (j['grnNumber'] ?? '').toString(),
        barProductId: (j['barProductId'] ?? '').toString(),
        productName: (j['productName'] ?? '').toString(),
        supplierName: (j['supplierName'] ?? '').toString(),
        supplierInvoiceRef: j['supplierInvoiceRef']?.toString(),
        cratesReceived: (j['cratesReceived'] as num?)?.toInt() ?? 0,
        looseUnitsReceived: (j['looseUnitsReceived'] as num?)?.toInt() ?? 0,
        totalUnits: (j['totalUnits'] as num?)?.toInt() ?? 0,
        totalCostTzs: (j['totalCostTzs'] as num?)?.toDouble() ?? 0,
        status: (j['status'] ?? 'Pending').toString(),
        submittedByName: (j['submittedByName'] ?? '').toString(),
        approvedByName: j['approvedByName']?.toString(),
      );
}

class BarRestockModel {
  final String id;
  final String transferCode;
  final String barStationId;
  final String stationName;
  final String barProductId;
  final String productName;
  final int requestedUnits;
  final int issuedUnits;
  final int emptyBottlesReturned;
  final String status;
  final String requestedByName;
  final String? dispatchedByName;
  final String? receivedByName;
  final DateTime? createdAt;

  const BarRestockModel({
    required this.id,
    required this.transferCode,
    required this.barStationId,
    required this.stationName,
    required this.barProductId,
    required this.productName,
    required this.requestedUnits,
    required this.issuedUnits,
    required this.emptyBottlesReturned,
    required this.status,
    required this.requestedByName,
    this.dispatchedByName,
    this.receivedByName,
    this.createdAt,
  });

  factory BarRestockModel.fromJson(Map<String, dynamic> j) => BarRestockModel(
        id: (j['id'] ?? '').toString(),
        transferCode: (j['transferCode'] ?? '').toString(),
        barStationId: (j['barStationId'] ?? '').toString(),
        stationName: (j['stationName'] ?? '').toString(),
        barProductId: (j['barProductId'] ?? '').toString(),
        productName: (j['productName'] ?? '').toString(),
        requestedUnits: (j['requestedUnits'] as num?)?.toInt() ?? 0,
        issuedUnits: (j['issuedUnits'] as num?)?.toInt() ?? 0,
        emptyBottlesReturned: (j['emptyBottlesReturned'] as num?)?.toInt() ?? 0,
        status: (j['status'] ?? 'Pending').toString(),
        requestedByName: (j['requestedByName'] ?? '').toString(),
        dispatchedByName: j['dispatchedByName']?.toString(),
        receivedByName: j['receivedByName']?.toString(),
        createdAt: j['createdAt'] != null ? DateTime.tryParse(j['createdAt'].toString()) : null,
      );
}

class BarOrderLineModel {
  final String id;
  final String? barStationId;
  final String stationName;
  final String? ticketId;
  final String saleMode;
  final String itemName;
  final int quantity;
  final double unitPriceTzs;
  final double lineTotalTzs;
  final bool isVoided;

  const BarOrderLineModel({
    required this.id,
    this.barStationId,
    required this.stationName,
    this.ticketId,
    required this.saleMode,
    required this.itemName,
    required this.quantity,
    required this.unitPriceTzs,
    required this.lineTotalTzs,
    this.isVoided = false,
  });

  factory BarOrderLineModel.fromJson(Map<String, dynamic> j) => BarOrderLineModel(
        id: (j['id'] ?? '').toString(),
        barStationId: j['barStationId']?.toString(),
        stationName: (j['stationName'] ?? 'Counter').toString(),
        ticketId: j['barStationTicketId']?.toString(),
        saleMode: (j['saleMode'] ?? 'WholeUnit').toString(),
        itemName: (j['itemName'] ?? '').toString(),
        quantity: (j['quantity'] as num?)?.toInt() ?? 1,
        unitPriceTzs: (j['unitPriceTzs'] as num?)?.toDouble() ?? 0,
        lineTotalTzs: (j['lineTotalTzs'] as num?)?.toDouble() ?? 0,
        isVoided: j['isVoided'] == true,
      );
}

class BarStationTicketModel {
  final String id;
  final String ticketNumber;
  final String orderId;
  final String orderNumber;
  final String tableOrTabLabel;
  final String waiterName;
  final String paymentMode;
  final String paymentStatus;
  final String stationId;
  final String stationName;
  final String status; // AwaitingPayment | Queued | Issued | Voided
  final List<BarOrderLineModel> items;
  final DateTime? createdAt;

  const BarStationTicketModel({
    required this.id,
    required this.ticketNumber,
    required this.orderId,
    required this.orderNumber,
    required this.tableOrTabLabel,
    required this.waiterName,
    required this.paymentMode,
    required this.paymentStatus,
    required this.stationId,
    required this.stationName,
    required this.status,
    required this.items,
    this.createdAt,
  });

  factory BarStationTicketModel.fromJson(Map<String, dynamic> j) => BarStationTicketModel(
        id: (j['id'] ?? '').toString(),
        ticketNumber: (j['ticketNumber'] ?? '').toString(),
        orderId: (j['barOrderId'] ?? '').toString(),
        orderNumber: (j['orderNumber'] ?? '').toString(),
        tableOrTabLabel: (j['tableOrTabLabel'] ?? '').toString(),
        waiterName: (j['waiterName'] ?? '').toString(),
        paymentMode: (j['paymentMode'] ?? 'PayFirst').toString(),
        paymentStatus: (j['paymentStatus'] ?? 'Unpaid').toString(),
        stationId: (j['barStationId'] ?? '').toString(),
        stationName: (j['stationName'] ?? '').toString(),
        status: (j['status'] ?? 'Queued').toString(),
        items: ((j['items'] as List<dynamic>?) ?? [])
            .map((e) => BarOrderLineModel.fromJson(e as Map<String, dynamic>))
            .toList(),
        createdAt: j['createdAt'] != null
            ? DateTime.tryParse(j['createdAt'].toString())
            : (j['queuedAt'] != null ? DateTime.tryParse(j['queuedAt'].toString()) : null),
      );
}

class BarOrderModel {
  final String id;
  final String orderNumber;
  final String tableOrTabLabel;
  final String waiterName;
  final String paymentMode;
  final String paymentStatus;
  final String status;
  final double totalAmountTzs;
  final double paidAmountTzs;
  final double balanceDueTzs;
  final List<BarOrderLineModel> items;
  final List<BarStationTicketModel> tickets;

  const BarOrderModel({
    required this.id,
    required this.orderNumber,
    required this.tableOrTabLabel,
    required this.waiterName,
    required this.paymentMode,
    required this.paymentStatus,
    required this.status,
    required this.totalAmountTzs,
    required this.paidAmountTzs,
    required this.balanceDueTzs,
    required this.items,
    required this.tickets,
  });

  factory BarOrderModel.fromJson(Map<String, dynamic> j) => BarOrderModel(
        id: (j['id'] ?? '').toString(),
        orderNumber: (j['orderNumber'] ?? '').toString(),
        tableOrTabLabel: (j['tableOrTabLabel'] ?? '').toString(),
        waiterName: (j['waiterName'] ?? '').toString(),
        paymentMode: (j['paymentMode'] ?? 'PayFirst').toString(),
        paymentStatus: (j['paymentStatus'] ?? 'Unpaid').toString(),
        status: (j['status'] ?? 'Open').toString(),
        totalAmountTzs: (j['totalAmountTzs'] as num?)?.toDouble() ?? 0,
        paidAmountTzs: (j['paidAmountTzs'] as num?)?.toDouble() ?? 0,
        balanceDueTzs: (j['balanceDueTzs'] as num?)?.toDouble() ?? 0,
        items: ((j['items'] as List<dynamic>?) ?? [])
            .map((e) => BarOrderLineModel.fromJson(e as Map<String, dynamic>))
            .toList(),
        tickets: ((j['tickets'] as List<dynamic>?) ?? [])
            .map((e) => BarStationTicketModel.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class BarBreakageModel {
  final String id;
  final String breakageCode;
  final String stationName;
  final String productName;
  final int quantity;
  final double costImpactTzs;
  final String reason;
  final String status;
  final String reportedByName;

  const BarBreakageModel({
    required this.id,
    required this.breakageCode,
    required this.stationName,
    required this.productName,
    required this.quantity,
    required this.costImpactTzs,
    required this.reason,
    required this.status,
    required this.reportedByName,
  });

  factory BarBreakageModel.fromJson(Map<String, dynamic> j) => BarBreakageModel(
        id: (j['id'] ?? '').toString(),
        breakageCode: (j['breakageCode'] ?? '').toString(),
        stationName: (j['stationName'] ?? '').toString(),
        productName: (j['productName'] ?? '').toString(),
        quantity: (j['quantity'] as num?)?.toInt() ?? 1,
        costImpactTzs: (j['costImpactTzs'] as num?)?.toDouble() ?? 0,
        reason: (j['reason'] ?? '').toString(),
        status: (j['status'] ?? 'Pending').toString(),
        reportedByName: (j['reportedByName'] ?? '').toString(),
      );
}

class BarShiftSummaryModel {
  final String id;
  final String shiftCode;
  final String stationName;
  final String outgoingUserName;
  final String? incomingUserName;
  final String status;
  final double totalVarianceCostTzs;
  final double totalVarianceRetailTzs;
  final int lineCount;
  final double openingCashFloatTzs;
  final double overnightVarianceUnits;
  final double overnightVarianceCostTzs;

  const BarShiftSummaryModel({
    required this.id,
    required this.shiftCode,
    required this.stationName,
    required this.outgoingUserName,
    this.incomingUserName,
    required this.status,
    required this.totalVarianceCostTzs,
    required this.totalVarianceRetailTzs,
    required this.lineCount,
    this.openingCashFloatTzs = 0,
    this.overnightVarianceUnits = 0,
    this.overnightVarianceCostTzs = 0,
  });

  factory BarShiftSummaryModel.fromJson(Map<String, dynamic> j) => BarShiftSummaryModel(
        id: (j['id'] ?? '').toString(),
        shiftCode: (j['shiftCode'] ?? '').toString(),
        stationName: (j['stationName'] ?? '').toString(),
        outgoingUserName: (j['outgoingUserName'] ?? '').toString(),
        incomingUserName: j['incomingUserName']?.toString(),
        status: (j['status'] ?? 'ClosedClean').toString(),
        totalVarianceCostTzs: (j['totalVarianceCostTzs'] as num?)?.toDouble() ?? 0,
        totalVarianceRetailTzs: (j['totalVarianceRetailTzs'] as num?)?.toDouble() ?? 0,
        lineCount: ((j['lines'] as List<dynamic>?) ?? []).length,
        openingCashFloatTzs: (j['openingCashFloatTzs'] as num?)?.toDouble() ?? 0,
        overnightVarianceUnits: (j['overnightVarianceUnits'] as num?)?.toDouble() ?? 0,
        overnightVarianceCostTzs: (j['overnightVarianceCostTzs'] as num?)?.toDouble() ?? 0,
      );
}

class BarShiftOpeningInput {
  final String barProductId;
  final int countedSealedUnits;
  final double? visualOpenFraction;

  BarShiftOpeningInput({
    required this.barProductId,
    required this.countedSealedUnits,
    this.visualOpenFraction,
  });

  Map<String, dynamic> toJson() => {
        'barProductId': barProductId,
        'countedSealedUnits': countedSealedUnits,
        if (visualOpenFraction != null) 'visualOpenFraction': visualOpenFraction,
      };
}

class BarPaymentBreakdownModel {
  final String paymentMethod;
  final int transactionCount;
  final double totalAmountTzs;

  const BarPaymentBreakdownModel({
    required this.paymentMethod,
    required this.transactionCount,
    required this.totalAmountTzs,
  });

  factory BarPaymentBreakdownModel.fromJson(Map<String, dynamic> j) => BarPaymentBreakdownModel(
        paymentMethod: (j['paymentMethod'] ?? '').toString(),
        transactionCount: (j['transactionCount'] as num?)?.toInt() ?? 0,
        totalAmountTzs: (j['totalAmountTzs'] as num?)?.toDouble() ?? 0,
      );
}

class BarStationSettlementModel {
  final String stationId;
  final String stationCode;
  final String stationName;
  final String stationType;
  final bool isIndependentSettlement;
  final String? operatorOrVendorName;
  final int ordersCount;
  final int itemsIssuedCount;
  final double grossRevenueTzs;
  final double estimatedCogsTzs;
  final double grossMarginTzs;

  const BarStationSettlementModel({
    required this.stationId,
    required this.stationCode,
    required this.stationName,
    required this.stationType,
    required this.isIndependentSettlement,
    this.operatorOrVendorName,
    required this.ordersCount,
    required this.itemsIssuedCount,
    required this.grossRevenueTzs,
    required this.estimatedCogsTzs,
    required this.grossMarginTzs,
  });

  factory BarStationSettlementModel.fromJson(Map<String, dynamic> j) => BarStationSettlementModel(
        stationId: (j['barStationId'] ?? '').toString(),
        stationCode: (j['stationCode'] ?? '').toString(),
        stationName: (j['stationName'] ?? '').toString(),
        stationType: (j['stationType'] ?? '').toString(),
        isIndependentSettlement: j['isIndependentSettlement'] == true,
        operatorOrVendorName: j['operatorOrVendorName']?.toString(),
        ordersCount: (j['ordersCount'] as num?)?.toInt() ?? 0,
        itemsIssuedCount: (j['itemsIssuedCount'] as num?)?.toInt() ?? 0,
        grossRevenueTzs: (j['grossRevenueTzs'] as num?)?.toDouble() ?? 0,
        estimatedCogsTzs: (j['estimatedCogsTzs'] as num?)?.toDouble() ?? 0,
        grossMarginTzs: (j['grossMarginTzs'] as num?)?.toDouble() ?? 0,
      );
}

class BarReportsModel {
  final double totalSalesTzs;
  final double totalCollectedTzs;
  final double openTabsBalanceTzs;
  final double totalBreakageCostTzs;
  final double totalShiftShrinkageCostTzs;
  final List<BarPaymentBreakdownModel> paymentBreakdown;
  final List<BarStationSettlementModel> stationSettlements;
  final List<BarShiftSummaryModel> recentShifts;

  const BarReportsModel({
    required this.totalSalesTzs,
    required this.totalCollectedTzs,
    required this.openTabsBalanceTzs,
    required this.totalBreakageCostTzs,
    required this.totalShiftShrinkageCostTzs,
    required this.paymentBreakdown,
    required this.stationSettlements,
    required this.recentShifts,
  });

  factory BarReportsModel.fromJson(Map<String, dynamic> j) => BarReportsModel(
        totalSalesTzs: (j['totalSalesTzs'] as num?)?.toDouble() ?? 0,
        totalCollectedTzs: (j['totalCollectedTzs'] as num?)?.toDouble() ?? 0,
        openTabsBalanceTzs: (j['openTabsBalanceTzs'] as num?)?.toDouble() ?? 0,
        totalBreakageCostTzs: (j['totalBreakageCostTzs'] as num?)?.toDouble() ?? 0,
        totalShiftShrinkageCostTzs: (j['totalShiftShrinkageCostTzs'] as num?)?.toDouble() ?? 0,
        paymentBreakdown: ((j['paymentBreakdown'] as List<dynamic>?) ?? [])
            .map((e) => BarPaymentBreakdownModel.fromJson(e as Map<String, dynamic>))
            .toList(),
        stationSettlements: ((j['stationSettlements'] as List<dynamic>?) ?? [])
            .map((e) => BarStationSettlementModel.fromJson(e as Map<String, dynamic>))
            .toList(),
        recentShifts: ((j['recentShifts'] as List<dynamic>?) ?? [])
            .map((e) => BarShiftSummaryModel.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class BarWorkspaceSnapshot {
  final String? businessUnitId;
  final List<BarStationModel> stations;
  final List<VenueZoneModel> zones;
  final List<BarCatalogItem> products;
  final List<BarRecipeModel> recipes;
  final List<BarGrnModel> grnReceipts;
  final List<BarRestockModel> restockTransfers;
  final List<BarOrderModel> activeOrders;
  final List<BarStationTicketModel> stationTickets;
  final List<BarBreakageModel> breakages;
  final List<BarShiftSummaryModel> recentShifts;

  const BarWorkspaceSnapshot({
    this.businessUnitId,
    required this.stations,
    required this.zones,
    required this.products,
    required this.recipes,
    required this.grnReceipts,
    required this.restockTransfers,
    required this.activeOrders,
    required this.stationTickets,
    required this.breakages,
    required this.recentShifts,
  });

  factory BarWorkspaceSnapshot.fromJson(Map<String, dynamic> j) => BarWorkspaceSnapshot(
        businessUnitId: j['businessUnitId']?.toString(),
        stations: ((j['stations'] as List<dynamic>?) ?? [])
            .map((e) => BarStationModel.fromJson(e as Map<String, dynamic>))
            .toList(),
        zones: ((j['zones'] as List<dynamic>?) ?? [])
            .map((e) => VenueZoneModel.fromJson(e as Map<String, dynamic>))
            .toList(),
        products: ((j['products'] as List<dynamic>?) ?? [])
            .map((e) => BarCatalogItem.fromJson(e as Map<String, dynamic>))
            .toList(),
        recipes: ((j['recipes'] as List<dynamic>?) ?? [])
            .map((e) => BarRecipeModel.fromJson(e as Map<String, dynamic>))
            .toList(),
        grnReceipts: ((j['grnReceipts'] as List<dynamic>?) ?? [])
            .map((e) => BarGrnModel.fromJson(e as Map<String, dynamic>))
            .toList(),
        restockTransfers: ((j['restockTransfers'] as List<dynamic>?) ?? [])
            .map((e) => BarRestockModel.fromJson(e as Map<String, dynamic>))
            .toList(),
        activeOrders: ((j['activeOrders'] as List<dynamic>?) ?? [])
            .map((e) => BarOrderModel.fromJson(e as Map<String, dynamic>))
            .toList(),
        stationTickets: ((j['stationTickets'] as List<dynamic>?) ?? [])
            .map((e) => BarStationTicketModel.fromJson(e as Map<String, dynamic>))
            .toList(),
        breakages: ((j['breakages'] as List<dynamic>?) ?? [])
            .map((e) => BarBreakageModel.fromJson(e as Map<String, dynamic>))
            .toList(),
        recentShifts: ((j['recentShifts'] as List<dynamic>?) ?? [])
            .map((e) => BarShiftSummaryModel.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}
