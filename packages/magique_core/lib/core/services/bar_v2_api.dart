import 'dart:convert';
import 'package:http/http.dart' as http;
import 'api_service.dart';

/// API client for Magique v2 Cashier, Storekeeper, Duty/Handover, Prepaids, Closeout, and Reports Center endpoints.
class BarV2Api {
  static const Duration _timeout = Duration(seconds: 15);

  static Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        if (ApiService.authToken != null && ApiService.authToken!.isNotEmpty)
          'Authorization': 'Bearer ${ApiService.authToken}',
      };

  static String get _base => '${ApiService.baseUrl}/api/v1/bar';

  static Future<Map<String, dynamic>> _decodeObj(http.Response res) async {
    final decoded = res.body.isEmpty ? <String, dynamic>{} : jsonDecode(res.body);
    if (res.statusCode >= 200 && res.statusCode < 300) {
      return decoded is Map<String, dynamic> ? decoded : {'data': decoded};
    }
    if (decoded is Map<String, dynamic>) {
      return {
        'error': decoded['error'] ?? decoded['message'] ?? 'HTTP ${res.statusCode}',
        'errorCode': decoded['errorCode'],
        'statusCode': res.statusCode,
        'details': decoded,
      };
    }
    return {'error': 'HTTP ${res.statusCode}', 'statusCode': res.statusCode};
  }

  static Future<Map<String, dynamic>> _get(String path) async {
    try {
      final res = await http.get(Uri.parse('$_base/$path'), headers: _headers).timeout(_timeout);
      return await _decodeObj(res);
    } catch (e) {
      return {'error': e.toString()};
    }
  }

  static Future<Map<String, dynamic>> _post(String path, Map<String, dynamic> body) async {
    try {
      final res = await http
          .post(Uri.parse('$_base/$path'), headers: _headers, body: jsonEncode(body))
          .timeout(_timeout);
      return await _decodeObj(res);
    } catch (e) {
      return {'error': e.toString()};
    }
  }

  static Future<Map<String, dynamic>> _put(String path, Map<String, dynamic> body) async {
    try {
      final res = await http
          .put(Uri.parse('$_base/$path'), headers: _headers, body: jsonEncode(body))
          .timeout(_timeout);
      return await _decodeObj(res);
    } catch (e) {
      return {'error': e.toString()};
    }
  }

  static Future<Map<String, dynamic>> appendOrder(String orderId, List<Map<String, dynamic>> items) =>
      _post('orders/$orderId/append', {'items': items});

  static Future<Map<String, dynamic>> applyBillDiscount(String orderId, double amountTzs, String reason, String pin) =>
      _post('orders/$orderId/discount', {'discountTzs': amountTzs, 'reason': reason, 'pin': pin});

  // Duty, Handover & Emergency Extensions
  static Future<Map<String, dynamic>> getDutyStatus(String unitId, {String? staffUserId}) =>
      _get('duty/$unitId/status${staffUserId != null ? '?staffUserId=$staffUserId' : ''}');

  static Future<Map<String, dynamic>> getDutyStaffRoster(String unitId) =>
      _get('duty/$unitId/staff-roster');

  static Future<Map<String, dynamic>> getShiftScheduleConfig(String unitId) =>
      _get('duty/$unitId/schedule-config');

  static Future<Map<String, dynamic>> updateShiftScheduleConfig(String unitId, Map<String, dynamic> body) =>
      _put('duty/$unitId/schedule-config', body);

  static Future<Map<String, dynamic>> recordCashHandover(String unitId, Map<String, dynamic> body) =>
      _post('duty/$unitId/handover', body);

  static Future<Map<String, dynamic>> grantEmergencyExtension(String unitId, Map<String, dynamic> body) =>
      _post('duty/$unitId/extend', body);

  // Stock-Entry Lock
  static Future<Map<String, dynamic>> getStockEntryLock(String unitId, {String? stationId}) =>
      _get('stock-entry-lock/$unitId${stationId != null ? '?stationId=$stationId' : ''}');

  static Future<Map<String, dynamic>> startStockEntryLock(String unitId, {String? stationId, String? locationName, String? sessionType}) =>
      _post('stock-entry-lock/$unitId/start', {
        if (stationId != null) 'barStationId': stationId,
        if (locationName != null) 'locationName': locationName,
        'sessionType': sessionType ?? 'StockEntry',
      });

  static Future<Map<String, dynamic>> finishStockEntryLock(String sessionId) =>
      _post('stock-entry-lock/$sessionId/finish', {});

  static Future<Map<String, dynamic>> forceReleaseStockEntryLock(String sessionId, String reason, String pin) =>
      _post('stock-entry-lock/$sessionId/force-release', {'reason': reason, 'pin': pin});

  // Printing & Billing
  static Future<Map<String, dynamic>> recordTicketPrintResult(String ticketId, String status, {String? errorMessage}) =>
      _post('tickets/$ticketId/print-result', {'status': status, if (errorMessage != null) 'errorMessage': errorMessage});

  static Future<Map<String, dynamic>> reprintTicket(String ticketId, String reason) =>
      _post('tickets/$ticketId/reprint', {'reason': reason});

  static Future<Map<String, dynamic>> printCustomerBill(String orderId) =>
      _post('orders/$orderId/print-bill', {});

  static Future<Map<String, dynamic>> printPaymentReceipt(String orderId) =>
      _post('orders/$orderId/print-receipt', {});

  static Future<Map<String, dynamic>> applyItemDiscount(String orderId, String itemId,
          {double? discountTzs, double? discountPercent, required String reason, String? pin}) =>
      _post('orders/$orderId/items/$itemId/discount', {
        if (discountTzs != null) 'discountTzs': discountTzs,
        if (discountPercent != null) 'discountPercent': discountPercent,
        'reason': reason,
        if (pin != null) 'pin': pin,
      });

  static Future<Map<String, dynamic>> breakOrderItem(String orderId, String itemId, int splitQuantity, {String? reason}) =>
      _post('orders/$orderId/items/$itemId/break', {'splitQuantity': splitQuantity, if (reason != null) 'reason': reason});

  static Future<Map<String, dynamic>> voidOrderOrItems(String orderId, {
    required String reason,
    required bool returnToStock,
    String? pin,
    List<Map<String, dynamic>>? items,
  }) =>
      _post('orders/$orderId/void', {
        'reason': reason,
        'returnToStock': returnToStock,
        if (pin != null) 'pin': pin,
        if (items != null) 'items': items,
      });

  static Future<Map<String, dynamic>> recordSplitPayments(String orderId, {
    required List<Map<String, dynamic>> payments,
    required String clientRequestId,
    String? pin,
  }) =>
      _post('orders/$orderId/split-payments', {
        'payments': payments,
        'clientRequestId': clientRequestId,
        if (pin != null) 'pin': pin,
      });

  static Future<Map<String, dynamic>> getLiveDashboard(String unitId) =>
      _get('orders/$unitId/live');

  // Prepaids, Expenses & Closeouts
  static Future<Map<String, dynamic>> getCustomerPrepaids(String unitId, {String? guestId}) =>
      _get('prepaids/$unitId${guestId != null ? '?guestId=$guestId' : ''}');

  static Future<Map<String, dynamic>> createPrepaidCustomer(String unitId, String fullName, String? phone) =>
      _post('prepaids/$unitId/customers', {'fullName': fullName, if (phone != null) 'phoneNumber': phone});

  static Future<Map<String, dynamic>> depositPrepaid(String unitId, Map<String, dynamic> body) =>
      _post('prepaids/$unitId/deposit', body);

  static Future<Map<String, dynamic>> refundPrepaid(String unitId, Map<String, dynamic> body) =>
      _post('prepaids/$unitId/refund', body);

  static Future<Map<String, dynamic>> getExpenses(String unitId) => _get('expenses/$unitId');

  static Future<Map<String, dynamic>> createExpense(String unitId, Map<String, dynamic> body) =>
      _post('expenses/$unitId', body);

  static Future<Map<String, dynamic>> previewCloseout(String unitId, {String? cashierUserId}) =>
      _get('closeouts/$unitId/preview${cashierUserId != null ? '?cashierUserId=$cashierUserId' : ''}');

  static Future<Map<String, dynamic>> closeCashierShift(String unitId, Map<String, dynamic> body) =>
      _post('closeouts/$unitId/close', body);

  static Future<Map<String, dynamic>> listCloseouts(String unitId) => _get('closeouts/$unitId');

  // Storekeeper GRN, Transfers, Stock Sheet, Swap Sales, Spoilages
  static Future<Map<String, dynamic>> listStoreGrns(String unitId) => _get('store/$unitId/grns');
  static Future<Map<String, dynamic>> saveOrPostGrn(String unitId, Map<String, dynamic> body) =>
      _post('store/$unitId/grns', body);

  static Future<Map<String, dynamic>> listStoreTransfers(String unitId) => _get('store/$unitId/transfers');
  static Future<Map<String, dynamic>> createStoreTransfer(String unitId, Map<String, dynamic> body) =>
      _post('store/$unitId/transfers', body);

  static Future<Map<String, dynamic>> loadStockSheet(String unitId, {String? stationId, String? sheetId}) {
    final params = <String>[
      if (stationId != null) 'stationId=$stationId',
      if (sheetId != null) 'sheetId=$sheetId',
    ];
    return _get('store/$unitId/stock-sheet${params.isEmpty ? '' : '?${params.join('&')}'}');
  }

  static Future<Map<String, dynamic>> saveStockSheet(String unitId, Map<String, dynamic> body) =>
      _post('store/$unitId/stock-sheet/save', body);

  static Future<Map<String, dynamic>> finishStockSheet(String sheetId) =>
      _post('store/stock-sheet/$sheetId/finish', {});

  static Future<Map<String, dynamic>> reopenStockSheet(String sheetId, String reason, String pin) =>
      _post('store/stock-sheet/$sheetId/reopen', {'reason': reason, 'pin': pin});

  static Future<Map<String, dynamic>> swapSales(String unitId, Map<String, dynamic> body) =>
      _post('store/$unitId/swap-sales', body);

  static Future<Map<String, dynamic>> listSpoilages(String unitId) => _get('store/$unitId/spoilages');
  static Future<Map<String, dynamic>> recordSpoilage(String unitId, Map<String, dynamic> body) =>
      _post('store/$unitId/spoilages', body);

  // Reports Center & Unnamed Products Audit
  static Future<Map<String, dynamic>> getItemProfitReport(String unitId, {String? stationId}) =>
      _get('reports-center/$unitId/item-profit${stationId != null ? '?stationId=$stationId' : ''}');

  static Future<Map<String, dynamic>> getAttendantSalesReport(String unitId) =>
      _get('reports-center/$unitId/attendant-sales');

  static Future<Map<String, dynamic>> getDutyAuditReport(String unitId) =>
      _get('reports-center/$unitId/duty-audit');

  static Future<Map<String, dynamic>> getUnnamedProductsAudit(String unitId) =>
      _get('products/$unitId/unnamed-audit');

  static Future<Map<String, dynamic>> updateProduct(String productId, Map<String, dynamic> body) =>
      _put('products/$productId', body);
}
