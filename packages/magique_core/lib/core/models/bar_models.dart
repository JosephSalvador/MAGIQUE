// Multi-Counter Bar & Lounge Hospitality OS — Typed Frontend Models

String shortOrder(Object? value) {
  final raw = value?.toString() ?? '';
  final match = RegExp(r'^MG-[0-9]{6}-([0-9]+)$').firstMatch(raw);
  return match == null ? raw : '#${match[1]}';
}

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
        defaultPaymentMode: (j['defaultPaymentMode'] ?? 'OpenTab').toString(),
        isIndependentSettlement: j['isIndependentSettlement'] == true,
        operatorOrVendorName: j['operatorOrVendorName']?.toString(),
        tracksStock: j['tracksStock'] != false,
        activeTicketCount: (j['activeTicketCount'] as num?)?.toInt() ?? 0,
      );
}

class ActiveTabOrderItemInput {
  final String? barProductId;
  final String? drinkRecipeId;
  final String saleMode;
  final int quantity;

  const ActiveTabOrderItemInput({
    this.barProductId,
    this.drinkRecipeId,
    required this.saleMode,
    required this.quantity,
  });

  factory ActiveTabOrderItemInput.fromJson(Map<String, dynamic> j) => ActiveTabOrderItemInput(
        barProductId: j['barProductId']?.toString(),
        drinkRecipeId: j['drinkRecipeId']?.toString(),
        saleMode: (j['saleMode'] ?? 'WholeUnit').toString(),
        quantity: (j['quantity'] as num?)?.toInt() ?? 1,
      );
}

class ActiveTabSummaryModel {
  final String waiterName;
  final String orderId;
  final String orderNumber;
  final String tabLabel;
  final double totalAmountTzs;
  final double balanceDueTzs;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final List<ActiveTabOrderItemInput> lastRoundItems;

  const ActiveTabSummaryModel({
    this.waiterName = '',
    required this.orderId,
    required this.orderNumber,
    required this.tabLabel,
    required this.totalAmountTzs,
    required this.balanceDueTzs,
    this.createdAt,
    this.updatedAt,
    this.lastRoundItems = const [],
  });

  factory ActiveTabSummaryModel.fromJson(Map<String, dynamic> j) => ActiveTabSummaryModel(
        orderId: (j['orderId'] ?? '').toString(),
        orderNumber: (j['orderNumber'] ?? '').toString(),
        waiterName: (j["waiterName"] ?? "").toString(),
        tabLabel: (j['tabLabel'] ?? '').toString(),
        totalAmountTzs: (j['totalAmountTzs'] as num?)?.toDouble() ?? 0,
        balanceDueTzs: (j['balanceDueTzs'] as num?)?.toDouble() ?? 0,
        createdAt: j['createdAt'] != null ? DateTime.tryParse(j['createdAt'].toString()) : null,
        updatedAt: j['updatedAt'] != null ? DateTime.tryParse(j['updatedAt'].toString()) : null,
        lastRoundItems: ((j['lastRoundItems'] as List<dynamic>?) ?? [])
            .map((e) => ActiveTabOrderItemInput.fromJson(e as Map<String, dynamic>))
            .toList(),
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
  final String floorStatus; // Free | Occupied | NeedsClearing
  final DateTime? seatedAtUtc;
  final DateTime? lastOrderAtUtc;
  final bool waiterCallRequested;
  final bool billRequested;
  final DateTime? serviceRequestedAtUtc;
  final String qrToken;
  final List<ActiveTabSummaryModel> activeTabs;
  final String? lockedByUserId;
  final String? lockedByName;
  final DateTime? lockedUntilUtc;

  const VenueTableModel({
    required this.id,
    required this.venueZoneId,
    required this.label,
    required this.capacity,
    required this.hasOpenTab,
    this.activeOrderId,
    required this.activeTabTotalTzs,
    this.floorStatus = 'Free',
    this.seatedAtUtc,
    this.lastOrderAtUtc,
    this.waiterCallRequested = false,
    this.billRequested = false,
    this.serviceRequestedAtUtc,
    this.qrToken = '',
    this.activeTabs = const [],
    this.lockedByUserId,
    this.lockedByName,
    this.lockedUntilUtc,
  });

  bool get isCurrentlyLocked =>
      lockedByUserId != null &&
      lockedUntilUtc != null &&
      lockedUntilUtc!.toUtc().isAfter(DateTime.now().toUtc());

  factory VenueTableModel.fromJson(Map<String, dynamic> j) => VenueTableModel(
        id: (j['id'] ?? '').toString(),
        venueZoneId: (j['venueZoneId'] ?? '').toString(),
        label: (j['label'] ?? '').toString(),
        capacity: (j['capacity'] as num?)?.toInt() ?? 4,
        hasOpenTab: j['hasOpenTab'] == true,
        activeOrderId: j['activeOrderId']?.toString(),
        activeTabTotalTzs: (j['activeTabTotalTzs'] as num?)?.toDouble() ?? 0,
        floorStatus: (j['floorStatus'] ?? 'Free').toString(),
        seatedAtUtc: j['seatedAtUtc'] != null ? DateTime.tryParse(j['seatedAtUtc'].toString()) : null,
        lastOrderAtUtc: j['lastOrderAtUtc'] != null ? DateTime.tryParse(j['lastOrderAtUtc'].toString()) : null,
        waiterCallRequested: j['waiterCallRequested'] == true,
        billRequested: j['billRequested'] == true,
        serviceRequestedAtUtc: j['serviceRequestedAtUtc'] != null ? DateTime.tryParse(j['serviceRequestedAtUtc'].toString()) : null,
        qrToken: (j['qrToken'] ?? '').toString(),
        activeTabs: ((j['activeTabs'] as List<dynamic>?) ?? [])
            .map((e) => ActiveTabSummaryModel.fromJson(e as Map<String, dynamic>))
            .toList(),
        lockedByUserId: j['lockedByUserId']?.toString(),
        lockedByName: j['lockedByName']?.toString(),
        lockedUntilUtc: j['lockedUntilUtc'] != null ? DateTime.tryParse(j['lockedUntilUtc'].toString()) : null,
      );
}

class VenueZoneModel {
  final String id;
  final String code;
  final String name;
  final String paymentMode; // PayFirst | OpenTab
  final String zoneMode; // TableFree | TableTracked
  final bool allowGuestSelfOrder;
  final String? defaultBarStationId;
  final String? defaultBarStationName;
  final double? maxTabLimitTzs;
  final List<VenueTableModel> tables;

  const VenueZoneModel({
    required this.id,
    required this.code,
    required this.name,
    required this.paymentMode,
    this.zoneMode = 'TableTracked',
    this.allowGuestSelfOrder = false,
    this.defaultBarStationId,
    this.defaultBarStationName,
    this.maxTabLimitTzs,
    required this.tables,
  });

  bool get isPayFirst => paymentMode.toLowerCase() == 'payfirst';
  bool get isTableFree => zoneMode.toLowerCase() == 'tablefree';

  factory VenueZoneModel.fromJson(Map<String, dynamic> j) => VenueZoneModel(
        id: (j['id'] ?? '').toString(),
        code: (j['code'] ?? '').toString(),
        name: (j['name'] ?? '').toString(),
        paymentMode: (j['paymentMode'] ?? 'OpenTab').toString(),
        zoneMode: (j['zoneMode'] ?? 'TableTracked').toString(),
        allowGuestSelfOrder: j['allowGuestSelfOrder'] == true,
        defaultBarStationId: j['defaultBarStationId']?.toString(),
        defaultBarStationName: j['defaultBarStationName']?.toString(),
        maxTabLimitTzs: (j['maxTabLimitTzs'] as num?)?.toDouble(),
        tables: ((j['tables'] as List<dynamic>?) ?? [])
            .map((e) => VenueTableModel.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class BarCatalogItem {
  final Map<String,int> stationSealedUnits;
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
  final String? imageUrl;
  final String? allergenTags;
  final double salesScore;
  final bool isPopularQuickPick;
  final int? availablePortions;
  final String? kitchenSourceId;
  final int kitchenUnitsPerSale;

  BarCatalogItem({
    this.stationSealedUnits = const {},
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
    this.imageUrl,
    this.allergenTags,
    this.salesScore = 0,
    this.isPopularQuickPick = false,
    this.availablePortions,
    this.kitchenSourceId,
    this.kitchenUnitsPerSale = 1,
  });

  bool get isStockMaterial => category.toLowerCase() == 'malighafi';
  bool get isBottleAndTot => trackingMode == 'BottleAndTot';
  bool get isCrateAndUnit => trackingMode == 'CrateAndUnit';
  bool get isPortion => trackingMode == 'PortionOrService';

  /// A product is out of stock at the selling counter when there are no sealed
  /// units and no open spirit fraction left. Portion/service items are made to
  /// order and are never treated as out of stock here.
  bool get isOutOfStock =>
      isPortion
          ? (unitType.toUpperCase() == 'SERVICE' ? (availablePortions ?? 1) <= 0 : (availablePortions ?? 0) <= 0)
          : counterSealedUnits <= 0 && counterOpenFraction <= 0;

  bool get supportsScale =>
      emptyBottleWeightGrams != null &&
      fullBottleWeightGrams != null &&
      fullBottleWeightGrams! > emptyBottleWeightGrams!;

  String get mainStoreFormatted {
    if (isStockMaterial) {
      final factor=unitType=='G'||unitType=='ML'?1000:unitType=='QTR'?4:1;
      return '${mainStoreUnits/factor} ${unitType=='G'?'kg':unitType=='ML'?'L':unitType=='QTR'?'whole':unitType}';
    }
    if (isPortion) return '$mainStoreUnits $unitType';
    if (unitsPerCrate > 1 && mainStoreUnits >= unitsPerCrate) {
      final crates = mainStoreUnits ~/ unitsPerCrate;
      final loose = mainStoreUnits % unitsPerCrate;
      return loose > 0 ? '${crates}cr + $loose' : '${crates}cr ($mainStoreUnits)';
    }
    return '$mainStoreUnits $unitType';
  }

  String get counterStockFormatted {
    if (isPortion || isStockMaterial) return '${availablePortions ?? 0} $unitType';
    if (isBottleAndTot && counterOpenFraction > 0.01) {
      final pct = (counterOpenFraction * 100).round();
      return '$counterSealedUnits + $pct%';
    }
    return '$counterSealedUnits $unitType';
  }

  factory BarCatalogItem.fromJson(Map<String, dynamic> j) => BarCatalogItem(
        stationSealedUnits: {for(final b in (j['stationBalances'] as List? ?? []))
          b['stationId'].toString(): (b['sealedUnits'] as num).toInt()},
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
        imageUrl: j['imageUrl']?.toString(),
        allergenTags: j['allergenTags']?.toString(),
        salesScore: (j['salesScore'] as num?)?.toDouble() ?? 0,
        isPopularQuickPick: j['isPopularQuickPick'] == true,
        availablePortions: (j['availablePortions'] as num?)?.toInt(),
        kitchenSourceId: j['kitchenSourceId']?.toString(),
        kitchenUnitsPerSale: (j['kitchenUnitsPerSale'] as num?)?.toInt() ?? 1,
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
  final double unitCostTzs;
  final double totalCostTzs;
  final String status;
  final String submittedByName;
  final String? approvedByName;
  final String? invoiceAttachmentName;
  final String? invoiceAttachmentDataUrl;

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
    this.unitCostTzs = 0,
    required this.totalCostTzs,
    required this.status,
    required this.submittedByName,
    this.approvedByName,
    this.invoiceAttachmentName,
    this.invoiceAttachmentDataUrl,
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
        unitCostTzs: (j['unitCostTzs'] as num?)?.toDouble() ?? 0,
        totalCostTzs: (j['totalCostTzs'] as num?)?.toDouble() ?? 0,
        status: (j['status'] ?? 'Pending').toString(),
        submittedByName: (j['submittedByName'] ?? '').toString(),
        approvedByName: j['approvedByName']?.toString(),
        invoiceAttachmentName: j['invoiceAttachmentName']?.toString(),
        invoiceAttachmentDataUrl: j['invoiceAttachmentDataUrl']?.toString(),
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
  final String? amendmentReason;
  final String? amendmentDisposition;
  final String? replacedByItemId;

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
    this.amendmentReason,
    this.amendmentDisposition,
    this.replacedByItemId,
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
        amendmentReason: j['amendmentReason']?.toString(),
        amendmentDisposition: j['amendmentDisposition']?.toString(),
        replacedByItemId: j['replacedByItemId']?.toString(),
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
        paymentMode: (j['paymentMode'] ?? 'OpenTab').toString(),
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
  final String? waiterUserId;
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
  final String? venueTableId;
  final String? barGuestProfileId;
  final String? appliedVoucherCode;
  final double discountTzs;
  final DateTime? createdAt;

  const BarOrderModel({
    this.waiterUserId,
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
    this.venueTableId,
    this.barGuestProfileId,
    this.appliedVoucherCode,
    this.discountTzs = 0,
    this.createdAt,
  });

  factory BarOrderModel.fromJson(Map<String, dynamic> j) => BarOrderModel(
        waiterUserId: j['waiterUserId']?.toString(),
        id: (j['id'] ?? '').toString(),
        orderNumber: (j['orderNumber'] ?? '').toString(),
        tableOrTabLabel: (j['tableOrTabLabel'] ?? '').toString(),
        waiterName: (j['waiterName'] ?? '').toString(),
        paymentMode: (j['paymentMode'] ?? 'OpenTab').toString(),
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
        venueTableId: j['venueTableId']?.toString(),
        barGuestProfileId: j['barGuestProfileId']?.toString(),
        appliedVoucherCode: j['appliedVoucherCode']?.toString(),
        discountTzs: (j['discountTzs'] as num?)?.toDouble() ?? 0,
        createdAt: j['createdAt'] != null ? DateTime.tryParse(j['createdAt'].toString()) : null,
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
  final List<Map<String,dynamic>> lines;
  final String? closedAt;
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
    this.lines = const [],
    this.closedAt,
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
        lines: (j['lines'] as List? ?? []).cast<Map<String,dynamic>>(),
        closedAt: j['closedAt']?.toString(),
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

class BarHourlyBreakdownModel {
  final int hour;
  final int orderCount;
  final double revenueTzs;

  const BarHourlyBreakdownModel({
    required this.hour,
    required this.orderCount,
    required this.revenueTzs,
  });

  factory BarHourlyBreakdownModel.fromJson(Map<String, dynamic> j) => BarHourlyBreakdownModel(
        hour: (j['hour'] as num?)?.toInt() ?? 0,
        orderCount: (j['orderCount'] as num?)?.toInt() ?? 0,
        revenueTzs: (j['revenueTzs'] as num?)?.toDouble() ?? 0,
      );
}

class BarStationSlaModel {
  final String stationId;
  final String stationName;
  final int ticketsIssued;
  final double avgPrepMinutes;

  const BarStationSlaModel({
    required this.stationId,
    required this.stationName,
    required this.ticketsIssued,
    required this.avgPrepMinutes,
  });

  factory BarStationSlaModel.fromJson(Map<String, dynamic> j) => BarStationSlaModel(
        stationId: (j['barStationId'] ?? '').toString(),
        stationName: (j['stationName'] ?? '').toString(),
        ticketsIssued: (j['ticketsIssued'] as num?)?.toInt() ?? 0,
        avgPrepMinutes: (j['avgPrepMinutes'] as num?)?.toDouble() ?? 0,
      );
}

class BarVenueGuestConfigModel {
  final String id;
  final String businessUnitId;
  final String venueDisplayName;
  final String venueQrToken;
  final String? wifiSsid;
  final String? wifiPassword;
  final String? lipaNambaCode;
  final String? lipaNambaName;
  final String? googleReviewUrl;
  final int loyaltyTargetStamps;
  final String loyaltyRewardTitle;
  final bool allowGuestOrdering;

  const BarVenueGuestConfigModel({
    required this.id,
    required this.businessUnitId,
    required this.venueDisplayName,
    required this.venueQrToken,
    this.wifiSsid,
    this.wifiPassword,
    this.lipaNambaCode,
    this.lipaNambaName,
    this.googleReviewUrl,
    this.loyaltyTargetStamps = 9,
    this.loyaltyRewardTitle = 'Free House Drink',
    this.allowGuestOrdering = false,
  });

  factory BarVenueGuestConfigModel.fromJson(Map<String, dynamic> j) => BarVenueGuestConfigModel(
        id: (j['id'] ?? '').toString(),
        businessUnitId: (j['businessUnitId'] ?? '').toString(),
        venueDisplayName: (j['venueDisplayName'] ?? 'Magique Lounge').toString(),
        venueQrToken: (j['venueQrToken'] ?? '').toString(),
        wifiSsid: j['wifiSsid']?.toString(),
        wifiPassword: j['wifiPassword']?.toString(),
        lipaNambaCode: j['lipaNambaCode']?.toString(),
        lipaNambaName: j['lipaNambaName']?.toString(),
        googleReviewUrl: j['googleReviewUrl']?.toString(),
        loyaltyTargetStamps: (j['loyaltyTargetStamps'] as num?)?.toInt() ?? 9,
        loyaltyRewardTitle: (j['loyaltyRewardTitle'] ?? 'Free House Drink').toString(),
        allowGuestOrdering: j['allowGuestOrdering'] == true,
      );
}

class BarGuestProfileModel {
  final String id;
  final String businessUnitId;
  final String fullName;
  final String phoneNumber;
  final String? email;
  final int? birthdayMonth;
  final int? birthdayDay;
  final bool marketingOptIn;
  final int stampCount;
  final int totalVisits;
  final double totalSpentTzs;
  final String? favoriteCategory;
  final DateTime? lastVisitAtUtc;
  final String? notes;

  const BarGuestProfileModel({
    required this.id,
    required this.businessUnitId,
    required this.fullName,
    required this.phoneNumber,
    this.email,
    this.birthdayMonth,
    this.birthdayDay,
    this.marketingOptIn = true,
    this.stampCount = 0,
    this.totalVisits = 0,
    this.totalSpentTzs = 0,
    this.favoriteCategory,
    this.lastVisitAtUtc,
    this.notes,
  });

  factory BarGuestProfileModel.fromJson(Map<String, dynamic> j) => BarGuestProfileModel(
        id: (j['id'] ?? '').toString(),
        businessUnitId: (j['businessUnitId'] ?? '').toString(),
        fullName: (j['fullName'] ?? '').toString(),
        phoneNumber: (j['phoneNumber'] ?? '').toString(),
        email: j['email']?.toString(),
        birthdayMonth: (j['birthdayMonth'] as num?)?.toInt(),
        birthdayDay: (j['birthdayDay'] as num?)?.toInt(),
        marketingOptIn: j['marketingOptIn'] != false,
        stampCount: (j['stampCount'] as num?)?.toInt() ?? 0,
        totalVisits: (j['totalVisits'] as num?)?.toInt() ?? 0,
        totalSpentTzs: (j['totalSpentTzs'] as num?)?.toDouble() ?? 0,
        favoriteCategory: j['favoriteCategory']?.toString(),
        lastVisitAtUtc: j['lastVisitAtUtc'] != null ? DateTime.tryParse(j['lastVisitAtUtc'].toString()) : null,
        notes: j['notes']?.toString(),
      );
}

class BarGuestFeedbackModel {
  final String id;
  final String? venueTableId;
  final String? tableLabel;
  final String? orderNumber;
  final int rating;
  final String? comment;
  final bool acknowledged;
  final DateTime? createdAt;

  const BarGuestFeedbackModel({
    required this.id,
    this.venueTableId,
    this.tableLabel,
    this.orderNumber,
    required this.rating,
    this.comment,
    this.acknowledged = false,
    this.createdAt,
  });

  factory BarGuestFeedbackModel.fromJson(Map<String, dynamic> j) => BarGuestFeedbackModel(
        id: (j['id'] ?? '').toString(),
        venueTableId: j['venueTableId']?.toString(),
        tableLabel: j['tableLabel']?.toString(),
        orderNumber: j['orderNumber']?.toString(),
        rating: (j['rating'] as num?)?.toInt() ?? 3,
        comment: j['comment']?.toString(),
        acknowledged: j['acknowledged'] == true,
        createdAt: j['createdAt'] != null ? DateTime.tryParse(j['createdAt'].toString()) : null,
      );
}

class BarOfferVoucherModel {
  final String id;
  final String businessUnitId;
  final String? barGuestProfileId;
  final String? guestName;
  final String voucherCode;
  final String title;
  final String discountType;
  final double discountValue;
  final bool isRedeemed;
  final DateTime? redeemedAtUtc;
  final DateTime? expiresAtUtc;

  const BarOfferVoucherModel({
    required this.id,
    required this.businessUnitId,
    this.barGuestProfileId,
    this.guestName,
    required this.voucherCode,
    required this.title,
    required this.discountType,
    required this.discountValue,
    this.isRedeemed = false,
    this.redeemedAtUtc,
    this.expiresAtUtc,
  });

  factory BarOfferVoucherModel.fromJson(Map<String, dynamic> j) => BarOfferVoucherModel(
        id: (j['id'] ?? '').toString(),
        businessUnitId: (j['businessUnitId'] ?? '').toString(),
        barGuestProfileId: j['barGuestProfileId']?.toString(),
        guestName: j['guestName']?.toString(),
        voucherCode: (j['voucherCode'] ?? '').toString(),
        title: (j['title'] ?? '').toString(),
        discountType: (j['discountType'] ?? 'FixedTzs').toString(),
        discountValue: (j['discountValue'] as num?)?.toDouble() ?? 0,
        isRedeemed: j['isRedeemed'] == true,
        redeemedAtUtc: j['redeemedAtUtc'] != null ? DateTime.tryParse(j['redeemedAtUtc'].toString()) : null,
        expiresAtUtc: j['expiresAtUtc'] != null ? DateTime.tryParse(j['expiresAtUtc'].toString()) : null,
      );
}

class BarStaffSummary {
  final String name;
  final double cash, other, outstanding;

  BarStaffSummary.fromJson(Map<String, dynamic> j)
      : name = (j['name'] ?? '').toString(),
        cash = (j['cashTzs'] as num?)?.toDouble() ?? 0,
        other = (j['otherTzs'] as num?)?.toDouble() ?? 0,
        outstanding = (j['outstandingTzs'] as num?)?.toDouble() ?? 0;
}

class BarReportsModel {
  final List<Map<String, dynamic>> receipts;
  final List<BarStaffSummary> staffSummary;
  final double totalSalesTzs;
  final double totalCollectedTzs;
  final double openTabsBalanceTzs;
  final double totalBreakageCostTzs;
  final double totalShiftShrinkageCostTzs;
  final List<BarPaymentBreakdownModel> paymentBreakdown;
  final List<BarStationSettlementModel> stationSettlements;
  final List<BarShiftSummaryModel> recentShifts;
  final List<BarHourlyBreakdownModel> hourlyBreakdown;
  final List<BarStationSlaModel> stationSlaStats;

  const BarReportsModel({
    this.receipts = const [],
    this.staffSummary = const [],
    required this.totalSalesTzs,
    required this.totalCollectedTzs,
    required this.openTabsBalanceTzs,
    required this.totalBreakageCostTzs,
    required this.totalShiftShrinkageCostTzs,
    required this.paymentBreakdown,
    required this.stationSettlements,
    required this.recentShifts,
    this.hourlyBreakdown = const [],
    this.stationSlaStats = const [],
  });

  factory BarReportsModel.fromJson(Map<String, dynamic> j) => BarReportsModel(
        receipts: (j['receipts'] as List? ?? const []).whereType<Map<String, dynamic>>().toList(),
        staffSummary: ((j['staffSummary'] as List?) ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(BarStaffSummary.fromJson)
            .toList(),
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
        hourlyBreakdown: ((j['hourlyBreakdown'] as List<dynamic>?) ?? [])
            .map((e) => BarHourlyBreakdownModel.fromJson(e as Map<String, dynamic>))
            .toList(),
        stationSlaStats: ((j['stationSlaStats'] as List<dynamic>?) ?? [])
            .map((e) => BarStationSlaModel.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class BarWorkspaceSnapshot {
  final String? businessUnitId;
  final int terminalPendingTableCount;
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
  final BarVenueGuestConfigModel? guestConfig;
  final DateTime? stockOverrideUntilUtc;
  bool get stockOverrideActive =>
      stockOverrideUntilUtc != null && stockOverrideUntilUtc!.toUtc().isAfter(DateTime.now().toUtc());
  final List<BarGuestFeedbackModel> recentFeedback;

  const BarWorkspaceSnapshot({
    this.businessUnitId,
    this.terminalPendingTableCount = 0,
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
    this.guestConfig,
    this.stockOverrideUntilUtc,
    this.recentFeedback = const [],
  });

  factory BarWorkspaceSnapshot.fromJson(Map<String, dynamic> j) => BarWorkspaceSnapshot(
        businessUnitId: j['businessUnitId']?.toString(),
        terminalPendingTableCount: (j['terminalPendingTableCount'] as num?)?.toInt() ?? 0,
        stockOverrideUntilUtc: DateTime.tryParse(j['stockOverrideUntilUtc']?.toString() ?? ''),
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
        guestConfig: j['guestConfig'] != null
            ? BarVenueGuestConfigModel.fromJson(j['guestConfig'] as Map<String, dynamic>)
            : null,
        recentFeedback: ((j['recentFeedback'] as List<dynamic>?) ?? [])
            .map((e) => BarGuestFeedbackModel.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}
