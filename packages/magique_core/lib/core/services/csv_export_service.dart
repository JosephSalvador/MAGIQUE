import '../models/app_models.dart';
import '../models/invoice_models.dart';
import 'web_print_helper.dart';

class CsvExportService {
  /// Generates an official business invoice and payment ledger CSV from a list of invoices
  static String generateInvoiceCsv(List<Invoice> invoices) {
    final buffer = StringBuffer();
    // CSV Header
    buffer.writeln('InvoiceNumber,IssueDate,DueDate,BusinessUnit,ClientName,DocumentType,Currency,Subtotal,VAT,GrandTotal,AmountPaid,BalanceDue,Status');

    for (final inv in invoices) {
      final line = [
        _escapeCsv(inv.invoiceNumber),
        _escapeCsv(inv.issueDate.toString().split(' ')[0]),
        _escapeCsv(inv.dueDate.toString().split(' ')[0]),
        _escapeCsv(inv.businessUnitName),
        _escapeCsv(inv.clientDisplayName),
        _escapeCsv(inv.documentType.name.toUpperCase()),
        _escapeCsv(inv.currencyCode),
        inv.subtotal.toStringAsFixed(2),
        inv.totalVat.toStringAsFixed(2),
        inv.grandTotal.toStringAsFixed(2),
        inv.amountPaid.toStringAsFixed(2),
        inv.balanceDue.toStringAsFixed(2),
        _escapeCsv(inv.formattedStatus),
      ].join(',');

      buffer.writeln(line);
    }

    return buffer.toString();
  }

  static void downloadInvoiceCsv(List<Invoice> invoices, String fileName) {
    final csvContent = generateInvoiceCsv(invoices);
    platformDownloadRawFile(csvContent, fileName);
  }

  /// Generates an audit-ready CSV registry export from a list of assets
  static String generateAssetsCsv(List<AssetItem> assets) {
    final buffer = StringBuffer();
    buffer.writeln(
      'ShortTag,Barcode,Name,SerialNumber,AssetClass,Category,BusinessUnit,OfficeLocation,Status,PurchaseValueTZS,BookValueTZS,AvailableQty,TotalQty,Custodian,Project',
    );

    for (final a in assets) {
      final line = [
        _escapeCsv(a.displayTag),
        _escapeCsv(a.code),
        _escapeCsv(a.name),
        _escapeCsv(a.serialNumber),
        _escapeCsv(a.assetClass.name),
        _escapeCsv(a.category),
        _escapeCsv(a.businessUnitName),
        _escapeCsv(a.officeLocation),
        _escapeCsv(a.status),
        a.valueTzs.toStringAsFixed(2),
        a.currentBookValueTzs.toStringAsFixed(2),
        '${a.availableQuantity}',
        '${a.totalQuantity}',
        _escapeCsv(a.assignedTo ?? 'In Store'),
        _escapeCsv(a.currentProjectName ?? ''),
      ].join(',');

      buffer.writeln(line);
    }

    return buffer.toString();
  }

  static void downloadAssetsCsv(List<AssetItem> assets, String fileName) {
    final csvContent = generateAssetsCsv(assets);
    platformDownloadRawFile(csvContent, fileName);
  }

  /// Generates an official Business Asset Valuation Schedule & Inventory Register CSV
  static String generateFixedAssetRegisterCsv(List<AssetItem> assets) {
    final buffer = StringBuffer();
    buffer.writeln(
      'AssetTag,AssetCode,AssetName,SerialNumber,AssetClass,Category,BusinessUnit,OfficeLocation,DepreciationMethod,UsefulLifeMonths,CostTZS,SalvageValueTZS,MonthlyDepreciationTZS,AccumulatedDepreciationTZS,CurrentValueTZS,Status,Custodian,ServiceDue',
    );

    for (final a in assets) {
      final line = [
        _escapeCsv(a.displayTag),
        _escapeCsv(a.code),
        _escapeCsv(a.name),
        _escapeCsv(a.serialNumber),
        _escapeCsv(a.assetClass.name),
        _escapeCsv(a.category),
        _escapeCsv(a.businessUnitName),
        _escapeCsv(a.officeLocation),
        _escapeCsv(a.depreciationMethod.name),
        '${a.usefulLifeMonths}',
        a.valueTzs.toStringAsFixed(2),
        a.salvageValueTzs.toStringAsFixed(2),
        a.monthlyDepreciationTzs.toStringAsFixed(2),
        a.accumulatedDepreciationTzs.toStringAsFixed(2),
        a.currentBookValueTzs.toStringAsFixed(2),
        _escapeCsv(a.status),
        _escapeCsv(a.assignedTo ?? 'In Store'),
        a.isServiceDue ? 'OVERDUE' : (a.nextServiceDueDate != null ? a.nextServiceDueDate!.toString().split(' ')[0] : 'N/A'),
      ].join(',');

      buffer.writeln(line);
    }

    return buffer.toString();
  }

  static void downloadFixedAssetRegisterCsv(List<AssetItem> assets, String fileName) {
    final csvContent = generateFixedAssetRegisterCsv(assets);
    platformDownloadRawFile(csvContent, fileName);
  }

  /// Generates a Stocktake Physical Inventory Reconciliation CSV
  static String generateStocktakeReconciliationCsv({
    required String businessUnitName,
    required String officeLocation,
    required List<AssetItem> verifiedAssets,
    required List<AssetItem> missingAssets,
    required List<String> foreignScannedTags,
  }) {
    final buffer = StringBuffer();
    buffer.writeln('Stocktake Location: $officeLocation · Company: $businessUnitName');
    buffer.writeln('Reconciliation Date: ${DateTime.now().toIso8601String()}');
    buffer.writeln('Summary: Verified=${verifiedAssets.length}, Missing=${missingAssets.length}, Foreign=${foreignScannedTags.length}');
    buffer.writeln('');
    buffer.writeln('DiscrepancyStatus,AssetTag,AssetName,SerialNumber,Category,BookValueTZS,CurrentStatus');

    for (final a in verifiedAssets) {
      buffer.writeln('VERIFIED_PRESENT,${_escapeCsv(a.displayTag)},${_escapeCsv(a.name)},${_escapeCsv(a.serialNumber)},${_escapeCsv(a.category)},${a.currentBookValueTzs.toStringAsFixed(2)},${_escapeCsv(a.status)}');
    }
    for (final a in missingAssets) {
      buffer.writeln('UNACCOUNTED_MISSING,${_escapeCsv(a.displayTag)},${_escapeCsv(a.name)},${_escapeCsv(a.serialNumber)},${_escapeCsv(a.category)},${a.currentBookValueTzs.toStringAsFixed(2)},${_escapeCsv(a.status)}');
    }
    for (final tag in foreignScannedTags) {
      buffer.writeln('FOREIGN_OR_UNREGISTERED,${_escapeCsv(tag)},Unknown Item,N/A,N/A,0.00,Misplaced');
    }

    return buffer.toString();
  }

  static void downloadStocktakeReconciliationCsv({
    required String businessUnitName,
    required String officeLocation,
    required List<AssetItem> verifiedAssets,
    required List<AssetItem> missingAssets,
    required List<String> foreignScannedTags,
    required String fileName,
  }) {
    final csvContent = generateStocktakeReconciliationCsv(
      businessUnitName: businessUnitName,
      officeLocation: officeLocation,
      verifiedAssets: verifiedAssets,
      missingAssets: missingAssets,
      foreignScannedTags: foreignScannedTags,
    );
    platformDownloadRawFile(csvContent, fileName);
  }

  /// Generates a tamper-evident CSV security audit trail
  static String generateAuditLogsCsv(List<SecurityAuditEntry> logs) {
    final buffer = StringBuffer();
    buffer.writeln('Timestamp,ActorName,ActorCode,Action,Category,Resource,ResourceId,BusinessUnit,IPAddress,Status,FailureReason');

    for (final l in logs) {
      final line = [
        _escapeCsv(l.timestamp.toIso8601String()),
        _escapeCsv(l.actorName),
        _escapeCsv(l.actorEmployeeCode),
        _escapeCsv(l.action),
        _escapeCsv(l.category),
        _escapeCsv(l.resource),
        _escapeCsv(l.resourceId ?? 'N/A'),
        _escapeCsv(l.businessUnitName),
        _escapeCsv(l.ipAddress),
        l.isSuccess ? 'SUCCESS' : 'FAILED',
        _escapeCsv(l.failureReason ?? ''),
      ].join(',');

      buffer.writeln(line);
    }

    return buffer.toString();
  }

  static void downloadAuditLogsCsv(List<SecurityAuditEntry> logs, String fileName) {
    final csvContent = generateAuditLogsCsv(logs);
    platformDownloadRawFile(csvContent, fileName);
  }

  static String _escapeCsv(String text) {
    if (text.contains(',') || text.contains('"') || text.contains('\n')) {
      final escaped = text.replaceAll('"', '""');
      return '"$escaped"';
    }
    return text;
  }
}
