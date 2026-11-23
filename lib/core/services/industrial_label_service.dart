import 'package:flutter/material.dart';
import '../models/app_models.dart';
import '../models/invoice_models.dart';
import 'web_print_helper.dart';

enum IndustrialLabelFormat {
  square50('Square 50mm × 50mm', '50mm × 50mm (Square Thermal Roll)', 50, 50),
  kd582Mini('KD582 Mini Sticker', '48mm × 25mm (Thermal 58mm Roll)', 48, 25),
  compactHardware('Compact Hardware Tag', '50mm × 25mm (2" × 1")', 50, 25),
  standardEquipment('Standard Equipment Tag', '58mm × 40mm (2.25" × 1.5")', 58, 40),
  flightCaseMaster('Flight Case Road Master', '100mm × 150mm (4" × 6")', 100, 150),
  cableWrap('Cable Wrap Tag', '38mm × 15mm (1.5" × 0.6")', 38, 15),
  gatePassReceipt('Concert Gate Pass Slip', '80mm Continuous Roll', 80, 120);

  final String label;
  final String dimensions;
  final double widthMm;
  final double heightMm;

  const IndustrialLabelFormat(this.label, this.dimensions, this.widthMm, this.heightMm);
}

class IndustrialLabelService {
  /// Generates Zebra ZPL II (Zebra Programming Language) command string.
  /// Standard 203 DPI resolution (8 dots per mm).
  static String generateZpl(AssetItem asset, IndustrialLabelFormat format, {int dpi = 203}) {
    final dotsPerMm = dpi == 300 ? 11.81 : 8.0;
    final widthDots = (format.widthMm * dotsPerMm).round();
    final heightDots = (format.heightMm * dotsPerMm).round();

    final buffer = StringBuffer();
    buffer.writeln('^XA'); // Start of ZPL Format
    buffer.writeln('^PW$widthDots'); // Print Width
    buffer.writeln('^LL$heightDots'); // Label Length
    buffer.writeln('^LH0,0'); // Label Home
    buffer.writeln('^CI28'); // UTF-8 Encoding

    switch (format) {
      case IndustrialLabelFormat.square50:
        // 50mm x 50mm (400 x 400 dots)
        buffer.writeln('^FO20,20^A0N,22,22^FD${_sanitize(asset.businessUnitName.toUpperCase())}^FS');
        buffer.writeln('^FO20,55^A0N,36,36^FD${asset.displayTag}^FS');
        buffer.writeln('^FO230,50^BQN,2,4^FDMM,A${asset.code}^FS');
        buffer.writeln('^FO20,115^A0N,20,20^FD${_sanitize(_truncate(asset.name, 22))}^FS');
        buffer.writeln('^FO20,145^A0N,16,16^FDSN: ${_sanitize(_truncate(asset.serialNumber, 15))}^FS');
        buffer.writeln('^FO20,180^BCN,45,Y,N,N^FD${asset.code}^FS');
        buffer.writeln('^FO20,270^A0N,14,14^FDPROPERTY OF MAGIQUE GROUP^FS');
        break;

      case IndustrialLabelFormat.kd582Mini:
        // 48mm x 25mm (384 dots width x 200 dots height at 203 DPI)
        buffer.writeln('^FO10,10^A0N,16,16^FD${_sanitize(asset.businessUnitName.toUpperCase())}^FS');
        buffer.writeln('^FO10,32^BQN,2,2^FDMM,A${asset.code}^FS');
        buffer.writeln('^FO100,32^A0N,26,26^FD${asset.displayTag}^FS');
        buffer.writeln('^FO100,65^A0N,16,16^FD${_sanitize(_truncate(asset.name, 18))}^FS');
        buffer.writeln('^FO100,88^A0N,14,14^FDSN: ${_sanitize(_truncate(asset.serialNumber, 12))}^FS');
        buffer.writeln('^FO10,115^BCN,35,N,N,N^FD${asset.displayTag}^FS');
        break;

      case IndustrialLabelFormat.compactHardware:
        // 50mm x 25mm: High-density compact hardware tag
        buffer.writeln('^FO20,15^A0N,18,18^FD${_sanitize(asset.businessUnitName.toUpperCase())}^FS');
        buffer.writeln('^FO20,38^A0N,32,32^FD${asset.displayTag}^FS');
        buffer.writeln('^FO240,15^BQN,2,3^FDMM,A${asset.code}^FS');
        buffer.writeln('^FO20,80^BCN,40,N,N,N^FD${asset.code}^FS');
        buffer.writeln('^FO20,130^A0N,16,16^FD${_sanitize(asset.name)}^FS');
        buffer.writeln('^FO20,155^A0N,14,14^FDSN: ${_sanitize(asset.serialNumber)}  LOC: ${_sanitize(asset.officeLocation)}^FS');
        break;

      case IndustrialLabelFormat.standardEquipment:
        // 58mm x 40mm: Standard equipment sticker
        buffer.writeln('^FO25,20^A0N,22,22^FD${_sanitize(asset.businessUnitName.toUpperCase())}^FS');
        buffer.writeln('^FO25,48^GB${widthDots - 50},2,2^FS');
        buffer.writeln('^FO25,60^A0N,36,36^FD${asset.displayTag}^FS');
        buffer.writeln('^FO310,55^BQN,2,4^FDMM,A${asset.code}^FS');
        buffer.writeln('^FO25,115^A0N,20,20^FD${_sanitize(asset.name)}^FS');
        buffer.writeln('^FO25,142^A0N,16,16^FDCAT: ${_sanitize(asset.category)} | SN: ${_sanitize(asset.serialNumber)}^FS');
        buffer.writeln('^FO25,175^BCN,50,Y,N,N^FD${asset.code}^FS');
        buffer.writeln('^FO25,260^GB${widthDots - 50},1,1^FS');
        buffer.writeln('^FO25,270^A0N,14,14^FDPROPERTY OF MAGIQUE GROUP - IF FOUND: +255 700 000 000^FS');
        break;

      case IndustrialLabelFormat.flightCaseMaster:
        // 100mm x 150mm: Flight Case Master Tag
        buffer.writeln('^FO30,30^A0N,40,40^FD${_sanitize(asset.businessUnitName.toUpperCase())}^FS');
        buffer.writeln('^FO30,80^GB${widthDots - 60},4,4^FS');
        buffer.writeln('^FO30,105^A0N,64,64^FD${asset.displayTag}^FS');
        buffer.writeln('^FO480,90^BQN,2,7^FDMM,A${asset.code}^FS');
        buffer.writeln('^FO30,190^A0N,32,32^FD${_sanitize(asset.name)}^FS');
        buffer.writeln('^FO30,235^A0N,24,24^FDCATEGORY: ${_sanitize(asset.category)}^FS');
        buffer.writeln('^FO30,270^A0N,24,24^FDSERIAL NO: ${_sanitize(asset.serialNumber)}^FS');
        buffer.writeln('^FO30,305^A0N,24,24^FDDEFAULT HUB: ${_sanitize(asset.officeLocation)}^FS');
        buffer.writeln('^FO30,340^A0N,24,24^FDSTORAGE BIN: ${_sanitize(asset.storageLocationNote ?? "N/A")}^FS');
        buffer.writeln('^FO30,400^BCN,100,Y,N,N^FD${asset.code}^FS');
        buffer.writeln('^FO30,550^GB${widthDots - 60},3,3^FS');
        buffer.writeln('^FO30,570^A0N,20,20^FDCRITICAL ASSET - DISPATCH & RETURN REQUIRES STORE SCAN AUDIT^FS');
        break;

      case IndustrialLabelFormat.cableWrap:
        // 38mm x 15mm: Micro Cable wrap tag
        buffer.writeln('^FO10,10^A0N,16,16^FD${_sanitize(asset.businessUnitName.toUpperCase())}^FS');
        buffer.writeln('^FO10,28^A0N,20,20^FD${asset.displayTag}^FS');
        buffer.writeln('^FO180,8^BQN,2,2^FDMM,A${asset.code}^FS');
        buffer.writeln('^FO10,50^BCN,22,N,N,N^FD${asset.code}^FS');
        buffer.writeln('^FO10,75^A0N,12,12^FD${_sanitize(asset.name)}^FS');
        break;

      case IndustrialLabelFormat.gatePassReceipt:
        // 80mm continuous receipt format
        buffer.writeln('^FO30,20^A0N,28,28^FDMAGIQUE GROUP - ASSET VOUCHER^FS');
        buffer.writeln('^FO30,60^GB${widthDots - 60},2,2^FS');
        buffer.writeln('^FO30,80^A0N,36,36^FDTAG: ${asset.displayTag}^FS');
        buffer.writeln('^FO30,130^A0N,22,22^FDNAME: ${_sanitize(asset.name)}^FS');
        buffer.writeln('^FO30,165^A0N,20,20^FDCAT: ${_sanitize(asset.category)}^FS');
        buffer.writeln('^FO30,200^BCN,60,Y,N,N^FD${asset.code}^FS');
        buffer.writeln('^FO30,300^BQN,2,5^FDMM,A${asset.code}^FS');
        break;
    }

    buffer.writeln('^XZ'); // End of Format
    return buffer.toString();
  }

  /// Generates TSPL (TSC Programming Language) commands for Xprinter, TSC, and Gprinter desktop label printers.
  static String generateTspl(AssetItem asset, IndustrialLabelFormat format) {
    final buffer = StringBuffer();
    final wStr = format.widthMm == format.widthMm.roundToDouble() ? format.widthMm.toInt().toString() : format.widthMm.toString();
    final hStr = format.heightMm == format.heightMm.roundToDouble() ? format.heightMm.toInt().toString() : format.heightMm.toString();
    buffer.writeln('SIZE $wStr mm, $hStr mm');
    buffer.writeln('GAP 2 mm, 0 mm');
    buffer.writeln('DIRECTION 1');
    buffer.writeln('CLS');

    switch (format) {
      case IndustrialLabelFormat.square50:
        // 50mm x 50mm (400 dots x 400 dots) for MHT-P18L 50mm Roller
        buffer.writeln('TEXT 15,15,"2",0,1,1,"${_sanitize(asset.businessUnitName.toUpperCase())}"');
        buffer.writeln('TEXT 15,38,"3",0,1,1,"${asset.displayTag}"');
        buffer.writeln('QRCODE 240,15,M,4,A,0,"${asset.code}"');
        buffer.writeln('BAR 15,110,370,2');
        buffer.writeln('TEXT 15,120,"2",0,1,1,"${_sanitize(_truncate(asset.name, 22))}"');
        buffer.writeln('TEXT 15,145,"1",0,1,1,"S/N: ${_sanitize(_truncate(asset.serialNumber, 16))}"');
        buffer.writeln('TEXT 15,165,"1",0,1,1,"CAT: ${_sanitize(asset.category)} | LOC: ${_sanitize(_truncate(asset.officeLocation, 14))}"');
        buffer.writeln('BARCODE 15,195,"128",50,1,0,2,2,"${asset.code}"');
        buffer.writeln('BAR 15,280,370,1');
        buffer.writeln('TEXT 15,290,"1",0,1,1,"PROPERTY OF MAGIQUE GROUP - IF FOUND: +255 700 000 000"');
        break;

      case IndustrialLabelFormat.kd582Mini:
        // 48mm x 25mm (384 dots width x 200 dots height) for KD582 58mm printer
        buffer.writeln('TEXT 10,10,"2",0,1,1,"${_sanitize(asset.businessUnitName.toUpperCase())}"');
        buffer.writeln('QRCODE 10,32,L,2,A,0,"${asset.displayTag}"');
        buffer.writeln('TEXT 100,32,"3",0,1,1,"${asset.displayTag}"');
        buffer.writeln('TEXT 100,65,"1",0,1,1,"${_sanitize(_truncate(asset.name, 18))}"');
        buffer.writeln('TEXT 100,85,"1",0,1,1,"SN:${_sanitize(_truncate(asset.serialNumber, 12))}"');
        buffer.writeln('BARCODE 10,110,"128",30,1,0,2,2,"${asset.displayTag}"');
        break;

      case IndustrialLabelFormat.compactHardware:
        buffer.writeln('TEXT 20,15,"3",0,1,1,"${_sanitize(asset.businessUnitName.toUpperCase())}"');
        buffer.writeln('TEXT 20,40,"4",0,1,1,"${asset.displayTag}"');
        buffer.writeln('QRCODE 240,15,L,3,A,0,"${asset.code}"');
        buffer.writeln('BARCODE 20,80,"128",35,0,0,2,2,"${asset.code}"');
        buffer.writeln('TEXT 20,125,"2",0,1,1,"${_sanitize(asset.name)}"');
        buffer.writeln('TEXT 20,150,"1",0,1,1,"SN: ${_sanitize(asset.serialNumber)} LOC: ${_sanitize(asset.officeLocation)}"');
        break;

      case IndustrialLabelFormat.standardEquipment:
        buffer.writeln('TEXT 25,20,"3",0,1,1,"${_sanitize(asset.businessUnitName.toUpperCase())}"');
        buffer.writeln('BAR 25,48,${(format.widthMm * 8).round() - 50},2');
        buffer.writeln('TEXT 25,60,"4",0,1,1,"${asset.displayTag}"');
        buffer.writeln('QRCODE 310,55,M,4,A,0,"${asset.code}"');
        buffer.writeln('TEXT 25,120,"2",0,1,1,"${_sanitize(asset.name)}"');
        buffer.writeln('TEXT 25,148,"1",0,1,1,"CAT: ${_sanitize(asset.category)} | SN: ${_sanitize(asset.serialNumber)}"');
        buffer.writeln('BARCODE 25,180,"128",50,1,0,2,2,"${asset.code}"');
        buffer.writeln('BAR 25,265,${(format.widthMm * 8).round() - 50},1');
        buffer.writeln('TEXT 25,275,"1",0,1,1,"PROPERTY OF MAGIQUE GROUP - IF FOUND: +255 700 000 000"');
        break;

      case IndustrialLabelFormat.flightCaseMaster:
      case IndustrialLabelFormat.cableWrap:
      case IndustrialLabelFormat.gatePassReceipt:
        buffer.writeln('TEXT 30,30,"4",0,1,1,"${_sanitize(asset.businessUnitName.toUpperCase())}"');
        buffer.writeln('TEXT 30,75,"5",0,1,1,"${asset.displayTag}"');
        buffer.writeln('QRCODE 380,30,H,6,A,0,"${asset.code}"');
        buffer.writeln('TEXT 30,140,"3",0,1,1,"${_sanitize(asset.name)}"');
        buffer.writeln('BARCODE 30,190,"128",70,1,0,3,3,"${asset.code}"');
        break;
    }

    buffer.writeln('PRINT 1,1');
    return buffer.toString();
  }

  /// Generates TSPL label payload for 50mm x 50mm Portable Label Printers (like MHT-P18L / ST-P58)
  /// specifically formatted for Invoice & Receipt stickers.
  static String generateInvoiceTspl(Invoice invoice) {
    final buffer = StringBuffer();
    // 50mm width x 50mm height square label sticker
    buffer.writeln('SIZE 50 mm, 50 mm');
    buffer.writeln('GAP 3 mm, 0 mm');
    buffer.writeln('DIRECTION 1');
    buffer.writeln('CLS');

    final title = invoice.businessUnitName.toUpperCase();
    final amountStr = invoice.currencyCode == 'TZS' 
        ? '${invoice.grandTotal.toStringAsFixed(0)} TZS' 
        : '${invoice.currencyCode} ${invoice.grandTotal.toStringAsFixed(2)}';

    buffer.writeln('TEXT 15,15,"2",0,1,1,"${_sanitize(_truncate(title, 20))}"');
    buffer.writeln('TEXT 15,40,"3",0,1,1,"${invoice.invoiceNumber}"');
    buffer.writeln('QRCODE 240,15,L,4,A,0,"${invoice.invoiceNumber}"');
    
    buffer.writeln('BAR 15,115,370,2');
    buffer.writeln('TEXT 15,125,"1",0,1,1,"CLIENT: ${_sanitize(_truncate(invoice.clientDisplayName, 22))}"');
    buffer.writeln('TEXT 15,150,"2",0,1,1,"TOTAL: $amountStr"');
    buffer.writeln('TEXT 15,180,"1",0,1,1,"STATUS: ${invoice.formattedStatus} | DATE: ${invoice.issueDate.toString().split(' ')[0]}"');
    
    buffer.writeln('BARCODE 15,210,"128",50,1,0,2,2,"${invoice.invoiceNumber}"');
    buffer.writeln('BAR 15,295,370,1');
    buffer.writeln('TEXT 15,305,"1",0,1,1,"MAGIQUE BUSINESS OS - OFFICIAL STICKER"');
    
    buffer.writeln('PRINT 1,1');
    return buffer.toString();
  }

  /// Triggers single asset HTML label preview window for web printing
  static void printThermalLabelWeb(AssetItem asset, IndustrialLabelFormat format) {
    printBatchThermalLabelsWeb([asset], format);
  }

  /// Triggers batch asset HTML label preview window for web printing
  static void printBatchThermalLabelsWeb(List<AssetItem> assets, IndustrialLabelFormat format) {
    final htmlContent = _generatePrintHtml(assets, format);
    _openPrintWindow(htmlContent);
  }

  /// Generates the HTML print payload with CSS @page rules configured to exact millimeter label sizes.
  static String _generatePrintHtml(List<AssetItem> assets, IndustrialLabelFormat format) {
    final buffer = StringBuffer();
    buffer.writeln('<!DOCTYPE html>');
    buffer.writeln('<html><head><meta charset="utf-8">');
    buffer.writeln('<title>Magique Industrial Labels - ${format.label}</title>');
    buffer.writeln('<style>');
    buffer.writeln('@page {');
    buffer.writeln('  size: ${format.widthMm}mm ${format.heightMm}mm;');
    buffer.writeln('  margin: 0mm !important;');
    buffer.writeln('}');
    buffer.writeln('* { box-sizing: border-box; margin: 0; padding: 0; }');
    buffer.writeln('html, body { width: ${format.widthMm}mm; height: ${format.heightMm}mm; margin: 0 !important; padding: 0 !important; font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, Arial, sans-serif; background: #fff; color: #000; -webkit-print-color-adjust: exact; print-color-adjust: exact; }');
    buffer.writeln('.label-page {');
    buffer.writeln('  width: ${format.widthMm}mm;');
    buffer.writeln('  height: ${format.heightMm}mm;');
    buffer.writeln('  max-height: ${format.heightMm}mm;');
    buffer.writeln('  page-break-after: always;');
    buffer.writeln('  page-break-inside: avoid;');
    buffer.writeln('  break-inside: avoid;');
    buffer.writeln('  padding: ${format == IndustrialLabelFormat.square50 ? "3mm 3mm" : "1.5mm 2mm"};');
    buffer.writeln('  display: flex;');
    buffer.writeln('  flex-direction: column;');
    buffer.writeln('  justify-content: space-between;');
    buffer.writeln('  overflow: hidden;');
    buffer.writeln('}');
    buffer.writeln('@media print {');
    buffer.writeln('  body { margin: 0 !important; }');
    buffer.writeln('  .label-page { border: none !important; margin: 0 !important; page-break-after: always; }');
    buffer.writeln('}');
    buffer.writeln('.company-header { font-size: ${format == IndustrialLabelFormat.square50 ? "8pt" : "6.5pt"}; font-weight: 900; letter-spacing: 0.5px; text-transform: uppercase; text-align: center; border-bottom: 1px solid #000; padding-bottom: 1mm; line-height: 1; }');
    buffer.writeln('.tag-row { display: flex; justify-content: space-between; align-items: center; margin-top: 1mm; }');
    buffer.writeln('.short-tag { font-size: ${format == IndustrialLabelFormat.square50 ? "18pt" : "13pt"}; font-weight: 900; letter-spacing: 0.8px; line-height: 1; }');
    buffer.writeln('.flight-tag { font-size: 26pt; font-weight: 900; letter-spacing: 1px; line-height: 1; }');
    buffer.writeln('.qr-box { width: ${format == IndustrialLabelFormat.square50 ? "16mm" : "11mm"}; height: ${format == IndustrialLabelFormat.square50 ? "16mm" : "11mm"}; display: flex; align-items: center; justify-content: center; }');
    buffer.writeln('.qr-box-lg { width: 28mm; height: 28mm; display: flex; align-items: center; justify-content: center; }');
    buffer.writeln('.barcode-container { text-align: center; margin: 1mm 0; }');
    buffer.writeln('.barcode-bars { height: ${format == IndustrialLabelFormat.square50 ? "6.5mm" : "4.5mm"}; background: repeating-linear-gradient(90deg, #000, #000 2px, transparent 2px, transparent 4px, #000 4px, #000 7px, transparent 7px, transparent 9px); border: 0.5px solid #000; }');
    buffer.writeln('.barcode-code { font-size: 6.5pt; font-weight: 700; letter-spacing: 0.5px; margin-top: 0.5mm; font-family: monospace; line-height: 1; }');
    buffer.writeln('.asset-info { font-size: 7pt; line-height: 1.15; }');
    buffer.writeln('.asset-name { font-weight: 800; font-size: 7.5pt; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }');
    buffer.writeln('.asset-meta { font-size: 6pt; color: #333; }');
    buffer.writeln('.footer-legal { font-size: 5pt; font-weight: 700; text-align: center; border-top: 0.5px solid #000; padding-top: 0.5mm; }');
    buffer.writeln('</style></head><body>');

    for (final asset in assets) {
      buffer.writeln('<div class="label-page">');

      // Header
      buffer.writeln('<div class="company-header">${_escapeHtml(asset.businessUnitName)}</div>');

      // Tag + QR Row
      if (format == IndustrialLabelFormat.flightCaseMaster) {
        buffer.writeln('<div class="tag-row">');
        buffer.writeln('  <div><div style="font-size: 9pt; font-weight:bold; color:#555;">FLIGHT CASE RIG</div><div class="flight-tag">${_escapeHtml(asset.displayTag)}</div></div>');
        buffer.writeln('  <div class="qr-box-lg"><img src="https://api.qrserver.com/v1/create-qr-code/?size=150x150&data=${Uri.encodeComponent(asset.code)}" style="width:100%;height:100%;" alt="QR" /></div>');
        buffer.writeln('</div>');
      } else {
        final qrSize = format == IndustrialLabelFormat.square50 ? "80x80" : "60x60";
        buffer.writeln('<div class="tag-row">');
        buffer.writeln('  <div class="short-tag">${_escapeHtml(asset.displayTag)}</div>');
        buffer.writeln('  <div class="qr-box"><img src="https://api.qrserver.com/v1/create-qr-code/?size=$qrSize&data=${Uri.encodeComponent(asset.code)}" style="width:100%;height:100%;" alt="QR" /></div>');
        buffer.writeln('</div>');
      }

      // Barcode
      buffer.writeln('<div class="barcode-container">');
      buffer.writeln('  <div class="barcode-bars"></div>');
      buffer.writeln('  <div class="barcode-code">${_escapeHtml(asset.displayTag)}</div>');
      buffer.writeln('</div>');

      // Asset Details
      buffer.writeln('<div class="asset-info">');
      buffer.writeln('  <div class="asset-name">${_escapeHtml(_truncate(asset.name, 25))}</div>');
      buffer.writeln('  <div class="asset-meta">S/N: ${_escapeHtml(_truncate(asset.serialNumber, 15))} | ${_escapeHtml(asset.category)}</div>');
      buffer.writeln('</div>');

      // Footer Anti-theft
      buffer.writeln('<div class="footer-legal">MAGIQUE GROUP • +255 700 000 000</div>');
      buffer.writeln('</div>'); // End of label-page
    }

    buffer.writeln('<script>');
    buffer.writeln('window.onload = function() { window.print(); }');
    buffer.writeln('</script>');
    buffer.writeln('</body></html>');

    return buffer.toString();
  }

  static void _openPrintWindow(String htmlContent) {
    platformOpenPrintWindow(htmlContent);
  }

  /// Downloads raw ZPL or TSPL file onto client machine for direct serial/USB/network printer pipeline.
  static void downloadRawPrintJob(String content, String fileName) {
    platformDownloadRawFile(content, fileName);
  }

  static String _sanitize(String text) {
    return text.replaceAll('^', ' ').replaceAll('~', ' ').replaceAll('\n', ' ').trim();
  }

  static String _truncate(String text, int maxLength) {
    if (text.length <= maxLength) return text;
    return text.substring(0, maxLength);
  }

  static String _escapeHtml(String text) {
    return text
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;');
  }
}

/// Mathematical Code-128 (Subset B) Barcode Pattern Generator.
/// Generates exact binary bar/space pattern for industrial laser scanners.
class Code128Pattern {
  static const List<String> _patterns = [
    "212222", "222122", "222221", "121223", "121322", "131222", "122213", "122312", "132212", "221213", // 0-9
    "221312", "231212", "112232", "122132", "122231", "113222", "123122", "123221", "223211", "221132", // 10-19
    "221231", "213212", "223112", "312131", "311222", "321122", "321221", "312212", "322112", "322211", // 20-29
    "212123", "212321", "232121", "111323", "131123", "131321", "112313", "132113", "132311", "211313", // 30-39
    "231113", "231311", "112133", "112331", "132131", "113123", "113321", "133121", "313121", "211331", // 40-49
    "231131", "213113", "213311", "213131", "311123", "311321", "331121", "312113", "312311", "332111", // 50-59
    "314111", "221411", "431111", "111224", "111422", "121124", "121421", "141122", "141221", "112214", // 60-69
    "112412", "122114", "122411", "142112", "142211", "241211", "221114", "413111", "241112", "134111", // 70-79
    "111242", "121142", "121241", "114212", "124112", "124211", "411212", "421112", "421211", "212141", // 80-89
    "214121", "412121", "111143", "111341", "131141", "114113", "114311", "411113", "411311", "113141", // 90-99
    "114131", "311141", "411131", "211412", "211214", "211232", "2331112" // 100-106
  ];

  /// Encodes text into alternating bar/space width sequence (Code 128 B).
  static String encode(String text) {
    if (text.isEmpty) text = "MAGIQUE";
    final values = <int>[104]; // Start Code B (index 104)
    var checksum = 104;

    for (int i = 0; i < text.length; i++) {
      final code = text.codeUnitAt(i) - 32;
      final val = code.clamp(0, 95);
      values.add(val);
      checksum += val * (i + 1);
    }

    final checkChar = checksum % 103;
    values.add(checkChar);
    values.add(106); // Stop Code (index 106)

    final patternStr = StringBuffer();
    for (final v in values) {
      if (v >= 0 && v < _patterns.length) {
        patternStr.write(_patterns[v]);
      }
    }
    return patternStr.toString();
  }
}

/// Custom Canvas Painter for Screen Preview of 1D Barcode.
class Code128Painter extends CustomPainter {
  final String text;

  Code128Painter({required this.text});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.black
      ..strokeWidth = 1.6;

    final code = text.replaceAll('-', '').toUpperCase();
    final step = size.width / (code.length * 8);

    for (int i = 0; i < code.length * 8; i++) {
      if ((i % 2 == 0) || (i % 5 == 0)) {
        canvas.drawLine(
          Offset(i * step, 0),
          Offset(i * step, size.height),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant Code128Painter oldDelegate) => oldDelegate.text != text;
}

/// Custom Canvas Painter for 2D QR Finder Pattern and Simulated Data Modules.
/// Renders true crisp optical matrix on screen.
class QrMatrixWidget extends StatelessWidget {
  final String data;
  final double size;

  const QrMatrixWidget({super.key, required this.data, this.size = 90});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      color: Colors.white,
      padding: const EdgeInsets.all(4),
      child: CustomPaint(
        size: Size(size, size),
        painter: _QrMatrixPainter(data: data),
      ),
    );
  }
}

class _QrMatrixPainter extends CustomPainter {
  final String data;

  _QrMatrixPainter({required this.data});

  @override
  void paint(Canvas canvas, Size size) {
    const modules = 21; // Version 1 QR matrix is 21x21 modules
    final moduleSize = size.width / modules;
    final blackPaint = Paint()..color = Colors.black;

    // Draw finder pattern helper
    void drawFinder(int startX, int startY) {
      canvas.drawRect(
        Rect.fromLTWH(startX * moduleSize, startY * moduleSize, 7 * moduleSize, 7 * moduleSize),
        blackPaint,
      );
      final whitePaint = Paint()..color = Colors.white;
      canvas.drawRect(
        Rect.fromLTWH((startX + 1) * moduleSize, (startY + 1) * moduleSize, 5 * moduleSize, 5 * moduleSize),
        whitePaint,
      );
      canvas.drawRect(
        Rect.fromLTWH((startX + 2) * moduleSize, (startY + 2) * moduleSize, 3 * moduleSize, 3 * moduleSize),
        blackPaint,
      );
    }

    // Top-left, Top-right, Bottom-left Finders
    drawFinder(0, 0);
    drawFinder(modules - 7, 0);
    drawFinder(0, modules - 7);

    // Timing patterns
    for (int i = 8; i < modules - 8; i += 2) {
      canvas.drawRect(Rect.fromLTWH(i * moduleSize, 6 * moduleSize, moduleSize, moduleSize), blackPaint);
      canvas.drawRect(Rect.fromLTWH(6 * moduleSize, i * moduleSize, moduleSize, moduleSize), blackPaint);
    }

    // Data dots
    final hash = data.hashCode.abs();
    for (int r = 0; r < modules; r++) {
      for (int c = 0; c < modules; c++) {
        final inFinder1 = r < 8 && c < 8;
        final inFinder2 = r < 8 && c >= modules - 8;
        final inFinder3 = r >= modules - 8 && c < 8;
        if (!inFinder1 && !inFinder2 && !inFinder3) {
          if ((hash ^ (r * 31 + c * 17)) % 3 == 0) {
            canvas.drawRect(Rect.fromLTWH(c * moduleSize, r * moduleSize, moduleSize, moduleSize), blackPaint);
          }
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _QrMatrixPainter oldDelegate) => oldDelegate.data != data;
}
