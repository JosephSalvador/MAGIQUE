import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:magique_core/core/models/app_models.dart';
import 'package:magique_core/core/models/invoice_models.dart';
import 'package:magique_core/core/services/web_print_helper.dart';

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

/// Layout styles for the primary 50mm × 50mm square asset sticker.
enum Square50LayoutMode {
  qrHero('QR Code Only (Clean 2D)', 'Best for 2D Scanners & Phones - Zero Collision'),
  barcode1D('1D Barcode Only (Laser Gun)', 'Best for 1D Red Laser Guns - Zero Collision'),
  hybrid('Hybrid (Both QR & 1D)', 'Both symbols on one label (Requires careful aiming)');

  final String label;
  final String subtitle;

  const Square50LayoutMode(this.label, this.subtitle);
}

/// Customization options for asset sticker generation (Preview, TSPL, ZPL, PDF, HTML).
class AssetStickerOptions {
  final Square50LayoutMode square50Mode;
  final bool showItemName;
  final bool showSerialNumber;
  final bool showCategory;
  final bool encodeShortTag;
  final String footerPrefix;
  final String returnContact;

  const AssetStickerOptions({
    this.square50Mode = Square50LayoutMode.hybrid,
    this.showItemName = true,
    this.showSerialNumber = true,
    this.showCategory = true,
    this.encodeShortTag = true,
    this.footerPrefix = 'PROPERTY OF MAGIQUE GROUP',
    this.returnContact = '',
  });

  String get footerText {
    final prefix = footerPrefix.trim().isEmpty ? 'PROPERTY OF MAGIQUE GROUP' : footerPrefix.trim().toUpperCase();
    final contact = returnContact.trim();
    if (contact.isEmpty) return prefix;
    return '$prefix • $contact';
  }

  /// ASCII-safe footer for thermal printer firmware (TSPL/ZPL).
  String get thermalFooterText {
    final prefix = footerPrefix.trim().isEmpty ? 'PROPERTY OF MAGIQUE GROUP' : footerPrefix.trim().toUpperCase();
    final contact = returnContact.trim();
    if (contact.isEmpty) return prefix;
    return '$prefix - $contact';
  }

  String scanPayloadFor(AssetItem asset) {
    if (encodeShortTag && asset.displayTag.trim().isNotEmpty) {
      return asset.displayTag.trim();
    }
    return asset.code.trim().isNotEmpty ? asset.code.trim() : asset.displayTag.trim();
  }

  AssetStickerOptions copyWith({
    Square50LayoutMode? square50Mode,
    bool? showItemName,
    bool? showSerialNumber,
    bool? showCategory,
    bool? encodeShortTag,
    String? footerPrefix,
    String? returnContact,
  }) {
    return AssetStickerOptions(
      square50Mode: square50Mode ?? this.square50Mode,
      showItemName: showItemName ?? this.showItemName,
      showSerialNumber: showSerialNumber ?? this.showSerialNumber,
      showCategory: showCategory ?? this.showCategory,
      encodeShortTag: encodeShortTag ?? this.encodeShortTag,
      footerPrefix: footerPrefix ?? this.footerPrefix,
      returnContact: returnContact ?? this.returnContact,
    );
  }
}

class IndustrialLabelService {
  /// Generates Zebra ZPL II (Zebra Programming Language) command string.
  /// Standard 203 DPI resolution (8 dots per mm).
  static String generateZpl(
    AssetItem asset,
    IndustrialLabelFormat format, {
    int dpi = 203,
    AssetStickerOptions options = const AssetStickerOptions(),
  }) {
    final dotsPerMm = dpi == 300 ? 11.81 : 8.0;
    final widthDots = (format.widthMm * dotsPerMm).round();
    final heightDots = (format.heightMm * dotsPerMm).round();
    final scanValue = _sanitize(options.scanPayloadFor(asset));
    final unitName = _sanitize(asset.businessUnitName.toUpperCase());
    final footer = _sanitize(options.thermalFooterText);

    final buffer = StringBuffer();
    buffer.writeln('^XA'); // Start of ZPL Format
    buffer.writeln('^PW$widthDots'); // Print Width
    buffer.writeln('^LL$heightDots'); // Label Length
    buffer.writeln('^LH0,0'); // Label Home
    buffer.writeln('^CI28'); // UTF-8 Encoding

    switch (format) {
      case IndustrialLabelFormat.square50:
        // 50mm x 50mm (400 x 400 dots at 203 DPI)
        // Inverted monochrome top ownership banner
        buffer.writeln('^FO0,0^GB$widthDots,46,46^FS');
        buffer.writeln('^FO14,12^FR^A0N,22,22^FB${widthDots - 28},1,0,C^FD${_truncate(unitName, 26)}^FS');

        if (options.square50Mode == Square50LayoutMode.qrHero) {
          // QR Hero: Centered high-ECC QR with generous white quiet zone
          buffer.writeln('^FO120,62^BQN,2,6^FDHA,$scanValue^FS');
          buffer.writeln('^FO16,236^A0N,38,38^FB${widthDots - 32},1,0,C^FD${_sanitize(asset.displayTag)}^FS');
          if (options.showItemName) {
            buffer.writeln('^FO16,282^A0N,20,20^FB${widthDots - 32},1,0,C^FD${_sanitize(_truncate(asset.name, 26))}^FS');
          }
          if (options.showSerialNumber && asset.serialNumber.trim().isNotEmpty) {
            buffer.writeln('^FO16,308^A0N,16,16^FB${widthDots - 32},1,0,C^FDS/N: ${_sanitize(_truncate(asset.serialNumber, 20))}^FS');
          }
        } else if (options.square50Mode == Square50LayoutMode.barcode1D) {
          // 1D Barcode Only: Wide Code-128, zero QR interference
          buffer.writeln('^FO18,56^A0N,38,38^FD${_sanitize(asset.displayTag)}^FS');
          if (options.showItemName) {
            buffer.writeln('^FO18,98^A0N,20,20^FB${widthDots - 36},1,0,L^FD${_sanitize(_truncate(asset.name, 24))}^FS');
          }
          if (options.showSerialNumber && asset.serialNumber.trim().isNotEmpty) {
            buffer.writeln('^FO18,124^A0N,16,16^FDS/N: ${_sanitize(_truncate(asset.serialNumber, 20))}^FS');
          }
          buffer.writeln('^FO16,160^GB${widthDots - 32},2,2^FS');
          buffer.writeln('^BY2,2,88');
          buffer.writeln('^FO28,180^BCN,88,Y,N,N^FD$scanValue^FS');
        } else {
          // Hybrid: Bold identity left + High-ECC QR right (2mm quiet zone) + Code-128 below
          buffer.writeln('^FO18,62^A0N,36,36^FD${_sanitize(asset.displayTag)}^FS');
          var textY = 106;
          if (options.showItemName) {
            buffer.writeln('^FO18,$textY^A0N,19,19^FD${_sanitize(_truncate(asset.name, 19))}^FS');
            textY += 26;
          }
          if (options.showSerialNumber && asset.serialNumber.trim().isNotEmpty) {
            buffer.writeln('^FO18,$textY^A0N,16,16^FDS/N: ${_sanitize(_truncate(asset.serialNumber, 15))}^FS');
            textY += 22;
          }
          if (options.showCategory && asset.category.trim().isNotEmpty) {
            buffer.writeln('^FO18,$textY^A0N,15,15^FD${_sanitize(_truncate(asset.category.toUpperCase(), 18))}^FS');
          }
          // Right QR with generous quiet zone (no bordering box)
          buffer.writeln('^FO250,58^BQN,2,4^FDHA,$scanValue^FS');
          // Divider + centered Code-128 with wide left/right quiet zones
          buffer.writeln('^FO16,214^GB${widthDots - 32},2,2^FS');
          buffer.writeln('^BY2,2,62');
          buffer.writeln('^FO44,230^BCN,62,Y,N,N^FD$scanValue^FS');
        }

        // Bottom hairline + clean English ownership footer
        buffer.writeln('^FO16,352^GB${widthDots - 32},2,2^FS');
        buffer.writeln('^FO10,364^A0N,14,14^FB${widthDots - 20},1,0,C^FD${_truncate(footer, 48)}^FS');
        break;

      case IndustrialLabelFormat.kd582Mini:
      case IndustrialLabelFormat.compactHardware:
        // 48mm/50mm x 25mm: Cheqroom/Rentman QR-left + crisp identity right
        buffer.writeln('^FO14,22^BQN,2,4^FDHA,$scanValue^FS');
        buffer.writeln('^FO152,18^A0N,16,16^FD${_truncate(unitName, 22)}^FS');
        buffer.writeln('^FO152,40^GB${widthDots - 166},2,2^FS');
        buffer.writeln('^FO152,52^A0N,30,30^FD${_sanitize(asset.displayTag)}^FS');
        if (options.showItemName) {
          buffer.writeln('^FO152,90^A0N,18,18^FD${_sanitize(_truncate(asset.name, 20))}^FS');
        }
        if (options.showSerialNumber && asset.serialNumber.trim().isNotEmpty) {
          buffer.writeln('^FO152,116^A0N,15,15^FDS/N: ${_sanitize(_truncate(asset.serialNumber, 16))}^FS');
        }
        buffer.writeln('^FO152,162^A0N,13,13^FD${_truncate(footer, 28)}^FS');
        break;

      case IndustrialLabelFormat.standardEquipment:
        // 58mm x 40mm: Dual-Scan Enterprise Tag
        buffer.writeln('^FO0,0^GB$widthDots,38,38^FS');
        buffer.writeln('^FO16,10^FR^A0N,20,20^FB${widthDots - 32},1,0,C^FD${_truncate(unitName, 30)}^FS');
        buffer.writeln('^FO20,52^A0N,34,34^FD${_sanitize(asset.displayTag)}^FS');
        if (options.showItemName) {
          buffer.writeln('^FO20,94^A0N,19,19^FD${_sanitize(_truncate(asset.name, 24))}^FS');
        }
        if (options.showSerialNumber && asset.serialNumber.trim().isNotEmpty) {
          buffer.writeln('^FO20,118^A0N,16,16^FDS/N: ${_sanitize(_truncate(asset.serialNumber, 20))}^FS');
        }
        buffer.writeln('^FO324,48^BQN,2,4^FDHA,$scanValue^FS');
        buffer.writeln('^BY2,2,54');
        buffer.writeln('^FO44,176^BCN,54,Y,N,N^FD$scanValue^FS');
        buffer.writeln('^FO18,274^GB${widthDots - 36},2,2^FS');
        buffer.writeln('^FO14,284^A0N,15,15^FB${widthDots - 28},1,0,C^FD${_truncate(footer, 44)}^FS');
        break;

      case IndustrialLabelFormat.flightCaseMaster:
        // 100mm x 150mm: High-visibility Flight Case Master Tag
        buffer.writeln('^FO0,0^GB$widthDots,74,74^FS');
        buffer.writeln('^FO24,20^FR^A0N,36,36^FB${widthDots - 48},1,0,C^FD${_truncate(unitName, 26)}^FS');
        buffer.writeln('^FO30,96^A0N,22,22^FDFLIGHT CASE MASTER^FS');
        buffer.writeln('^FO30,126^A0N,68,68^FD${_sanitize(asset.displayTag)}^FS');
        buffer.writeln('^FO240,210^BQN,2,9^FDHA,$scanValue^FS');
        buffer.writeln('^FO30,540^GB${widthDots - 60},3,3^FS');
        if (options.showItemName) {
          buffer.writeln('^FO30,564^A0N,32,32^FD${_sanitize(_truncate(asset.name, 30))}^FS');
        }
        if (options.showCategory) {
          buffer.writeln('^FO30,612^A0N,24,24^FDCATEGORY: ${_sanitize(asset.category.toUpperCase())}^FS');
        }
        if (options.showSerialNumber && asset.serialNumber.trim().isNotEmpty) {
          buffer.writeln('^FO30,652^A0N,24,24^FDSERIAL NO: ${_sanitize(asset.serialNumber)}^FS');
        }
        buffer.writeln('^FO30,720^GB${widthDots - 60},3,3^FS');
        buffer.writeln('^BY3,2,110');
        buffer.writeln('^FO70,760^BCN,110,Y,N,N^FD$scanValue^FS');
        buffer.writeln('^FO0,${heightDots - 68}^GB$widthDots,68,68^FS');
        buffer.writeln('^FO20,${heightDots - 46}^FR^A0N,22,22^FB${widthDots - 40},1,0,C^FD${_truncate(footer, 48)}^FS');
        break;

      case IndustrialLabelFormat.cableWrap:
        // 38mm x 15mm: Micro Cable Wrap (QR + Short Tag only)
        buffer.writeln('^FO10,10^BQN,2,3^FDHA,$scanValue^FS');
        buffer.writeln('^FO104,18^A0N,24,24^FD${_sanitize(asset.displayTag)}^FS');
        buffer.writeln('^FO104,50^A0N,14,14^FD${_sanitize(_truncate(asset.name, 16))}^FS');
        buffer.writeln('^FO104,72^A0N,12,12^FDMAGIQUE GROUP^FS');
        break;

      case IndustrialLabelFormat.gatePassReceipt:
        // 80mm continuous receipt format
        buffer.writeln('^FO30,20^A0N,28,28^FDMAGIQUE GROUP - ASSET VOUCHER^FS');
        buffer.writeln('^FO30,60^GB${widthDots - 60},2,2^FS');
        buffer.writeln('^FO30,80^A0N,36,36^FDTAG: ${_sanitize(asset.displayTag)}^FS');
        buffer.writeln('^FO30,130^A0N,22,22^FDNAME: ${_sanitize(asset.name)}^FS');
        buffer.writeln('^FO30,165^A0N,20,20^FDCAT: ${_sanitize(asset.category)}^FS');
        buffer.writeln('^FO40,205^BCN,60,Y,N,N^FD$scanValue^FS');
        buffer.writeln('^FO200,310^BQN,2,5^FDHA,$scanValue^FS');
        buffer.writeln('^FO30,480^A0N,16,16^FD$footer^FS');
        break;
    }

    buffer.writeln('^XZ'); // End of Format
    return buffer.toString();
  }

  /// Generates TSPL (TSC Programming Language) commands for MHT-P18L, Xprinter, TSC, KD582, and Gprinter.
  static String generateTspl(
    AssetItem asset,
    IndustrialLabelFormat format, {
    AssetStickerOptions options = const AssetStickerOptions(),
  }) {
    final buffer = StringBuffer();
    final wStr = format.widthMm == format.widthMm.roundToDouble()
        ? format.widthMm.toInt().toString()
        : format.widthMm.toString();
    final hStr = format.heightMm == format.heightMm.roundToDouble()
        ? format.heightMm.toInt().toString()
        : format.heightMm.toString();
    final scanValue = _sanitize(options.scanPayloadFor(asset));
    final unitName = _sanitize(asset.businessUnitName.toUpperCase());
    final footer = _sanitize(options.thermalFooterText);
    final widthDots = (format.widthMm * 8).round();

    buffer.writeln('SIZE $wStr mm, $hStr mm');
    buffer.writeln('GAP 2 mm, 0 mm');
    buffer.writeln('DIRECTION 1');
    buffer.writeln('CLS');

    switch (format) {
      case IndustrialLabelFormat.square50:
        // 50mm x 50mm (400 x 400 dots at 203 DPI) — MHT-P18L 50mm Square Roll
        // Inverted monochrome brand header banner
        buffer.writeln('TEXT 16,12,"2",0,1,1,"${_truncate(unitName, 26)}"');
        buffer.writeln('REVERSE 0,0,400,44');

        if (options.square50Mode == Square50LayoutMode.qrHero) {
          // QR Hero: Large centered ECC-H QR with clean white quiet zone
          buffer.writeln('QRCODE 120,62,H,6,A,0,"$scanValue"');
          buffer.writeln('TEXT 108,244,"4",0,1,1,"${_sanitize(asset.displayTag)}"');
          if (options.showItemName) {
            buffer.writeln('TEXT 24,290,"2",0,1,1,"${_sanitize(_truncate(asset.name, 28))}"');
          }
          if (options.showSerialNumber && asset.serialNumber.trim().isNotEmpty) {
            buffer.writeln('TEXT 24,316,"1",0,1,1,"S/N: ${_sanitize(_truncate(asset.serialNumber, 24))}"');
          }
        } else if (options.square50Mode == Square50LayoutMode.barcode1D) {
          // 1D Barcode Only: Clean tall Code-128
          buffer.writeln('TEXT 18,56,"4",0,1,1,"${_sanitize(asset.displayTag)}"');
          if (options.showItemName) {
            buffer.writeln('TEXT 18,98,"2",0,1,1,"${_sanitize(_truncate(asset.name, 24))}"');
          }
          if (options.showSerialNumber && asset.serialNumber.trim().isNotEmpty) {
            buffer.writeln('TEXT 18,126,"1",0,1,1,"S/N: ${_sanitize(_truncate(asset.serialNumber, 20))}"');
          }
          buffer.writeln('BAR 16,160,368,2');
          buffer.writeln('BARCODE 28,180,"128",88,1,0,2,4,"$scanValue"');
        } else {
          // Hybrid: Crisp identity left + High-ECC QR right + full Code-128 below
          buffer.writeln('TEXT 16,60,"4",0,1,1,"${_sanitize(asset.displayTag)}"');
          var textY = 104;
          if (options.showItemName) {
            buffer.writeln('TEXT 16,$textY,"2",0,1,1,"${_sanitize(_truncate(asset.name, 17))}"');
            textY += 26;
          }
          if (options.showSerialNumber && asset.serialNumber.trim().isNotEmpty) {
            buffer.writeln('TEXT 16,$textY,"1",0,1,1,"S/N: ${_sanitize(_truncate(asset.serialNumber, 15))}"');
            textY += 22;
          }
          if (options.showCategory && asset.category.trim().isNotEmpty) {
            buffer.writeln('TEXT 16,$textY,"1",0,1,1,"${_sanitize(_truncate(asset.category.toUpperCase(), 18))}"');
          }
          // Right QR (ECC Level H, clean 2mm white quiet zone)
          buffer.writeln('QRCODE 254,60,H,5,A,0,"$scanValue"');

          // Hairline divider + Code-128 with >=4mm side quiet zones
          buffer.writeln('BAR 16,216,368,2');
          buffer.writeln('BARCODE 44,234,"128",64,1,0,2,2,"$scanValue"');
        }

        // Bottom hairline + clean English ownership footer
        buffer.writeln('BAR 16,352,368,2');
        buffer.writeln('TEXT 12,366,"1",0,1,1,"${_truncate(footer, 46)}"');
        break;

      case IndustrialLabelFormat.kd582Mini:
      case IndustrialLabelFormat.compactHardware:
        // 48mm/50mm x 25mm (384/400 x 200 dots) — QR left + clean identity right
        buffer.writeln('QRCODE 16,26,H,5,A,0,"$scanValue"');
        buffer.writeln('TEXT 152,18,"2",0,1,1,"${_truncate(unitName, 18)}"');
        buffer.writeln('BAR 152,42,${widthDots - 168},2');
        buffer.writeln('TEXT 152,52,"3",0,1,1,"${_sanitize(asset.displayTag)}"');
        if (options.showItemName) {
          buffer.writeln('TEXT 152,88,"2",0,1,1,"${_sanitize(_truncate(asset.name, 18))}"');
        }
        if (options.showSerialNumber && asset.serialNumber.trim().isNotEmpty) {
          buffer.writeln('TEXT 152,116,"1",0,1,1,"S/N: ${_sanitize(_truncate(asset.serialNumber, 16))}"');
        }
        buffer.writeln('TEXT 152,164,"1",0,1,1,"${_truncate(footer, 24)}"');
        break;

      case IndustrialLabelFormat.standardEquipment:
        // 58mm x 40mm (464 x 320 dots) — Dual-Scan Enterprise Tag
        buffer.writeln('TEXT 18,10,"2",0,1,1,"${_truncate(unitName, 30)}"');
        buffer.writeln('REVERSE 0,0,$widthDots,38');
        buffer.writeln('TEXT 20,52,"4",0,1,1,"${_sanitize(asset.displayTag)}"');
        if (options.showItemName) {
          buffer.writeln('TEXT 20,96,"2",0,1,1,"${_sanitize(_truncate(asset.name, 22))}"');
        }
        if (options.showSerialNumber && asset.serialNumber.trim().isNotEmpty) {
          buffer.writeln('TEXT 20,122,"1",0,1,1,"S/N: ${_sanitize(_truncate(asset.serialNumber, 18))}"');
        }
        buffer.writeln('QRCODE 322,50,H,5,A,0,"$scanValue"');
        buffer.writeln('BARCODE 44,174,"128",56,1,0,2,2,"$scanValue"');
        buffer.writeln('BAR 18,274,${widthDots - 36},2');
        buffer.writeln('TEXT 18,286,"1",0,1,1,"${_truncate(footer, 44)}"');
        break;

      case IndustrialLabelFormat.cableWrap:
        // 38mm x 15mm (304 x 120 dots) — Micro QR + Tag
        buffer.writeln('QRCODE 12,12,H,3,A,0,"$scanValue"');
        buffer.writeln('TEXT 104,18,"3",0,1,1,"${_sanitize(asset.displayTag)}"');
        buffer.writeln('TEXT 104,54,"1",0,1,1,"${_sanitize(_truncate(asset.name, 16))}"');
        buffer.writeln('TEXT 104,78,"1",0,1,1,"MAGIQUE GROUP"');
        break;

      case IndustrialLabelFormat.flightCaseMaster:
      case IndustrialLabelFormat.gatePassReceipt:
        buffer.writeln('TEXT 24,18,"3",0,1,1,"${_truncate(unitName, 26)}"');
        buffer.writeln('REVERSE 0,0,$widthDots,64');
        buffer.writeln('TEXT 30,86,"5",0,1,1,"${_sanitize(asset.displayTag)}"');
        buffer.writeln('QRCODE 380,86,H,7,A,0,"$scanValue"');
        if (options.showItemName) {
          buffer.writeln('TEXT 30,160,"3",0,1,1,"${_sanitize(_truncate(asset.name, 28))}"');
        }
        if (options.showSerialNumber && asset.serialNumber.trim().isNotEmpty) {
          buffer.writeln('TEXT 30,204,"2",0,1,1,"S/N: ${_sanitize(asset.serialNumber)}"');
        }
        buffer.writeln('BARCODE 44,250,"128",80,1,0,3,3,"$scanValue"');
        buffer.writeln('TEXT 30,380,"2",0,1,1,"${_truncate(footer, 44)}"');
        break;
    }

    buffer.writeln('PRINT 1,1');
    return buffer.toString();
  }

  /// Generates a print-ready, exact-millimeter Vector PDF for one or more asset stickers.
  /// Works completely offline with real ISO-standard QR (ECC-H) and Code-128 barcodes.
  static Future<Uint8List> generateStickerPdfBytes(
    List<AssetItem> assets,
    IndustrialLabelFormat format, {
    AssetStickerOptions options = const AssetStickerOptions(),
  }) async {
    final pdf = pw.Document(
      title: 'Magique Asset Stickers - ${format.label}',
      author: 'Magique Business OS',
    );

    final pageFormat = PdfPageFormat(
      format.widthMm * PdfPageFormat.mm,
      format.heightMm * PdfPageFormat.mm,
      marginAll: 0,
    );

    for (final asset in assets) {
      pdf.addPage(
        pw.Page(
          pageFormat: pageFormat,
          margin: pw.EdgeInsets.zero,
          build: (_) => _buildPdfStickerPage(asset, format, options),
        ),
      );
    }

    return pdf.save();
  }

  static pw.Widget _buildPdfStickerPage(
    AssetItem asset,
    IndustrialLabelFormat format,
    AssetStickerOptions options,
  ) {
    final scanValue = options.scanPayloadFor(asset);
    final unitName = _pdfSafe(asset.businessUnitName.toUpperCase());
    final itemNamePdf = _pdfSafe(asset.name);
    final serialPdf = _pdfSafe(asset.serialNumber);
    final categoryPdf = _pdfSafe(asset.category.toUpperCase());
    final footerPdf = _pdfSafe(options.thermalFooterText);
    final qrBarcode = pw.Barcode.qrCode(errorCorrectLevel: pw.BarcodeQRCorrectionLevel.high);
    final code128 = pw.Barcode.code128();

    switch (format) {
      case IndustrialLabelFormat.square50:
        if (options.square50Mode == Square50LayoutMode.qrHero) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              // Inverted top header
              pw.Container(
                color: PdfColors.black,
                padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 3.5),
                alignment: pw.Alignment.center,
                child: pw.Text(
                  unitName,
                  maxLines: 1,
                  style: pw.TextStyle(
                    color: PdfColors.white,
                    fontSize: 6.8,
                    fontWeight: pw.FontWeight.bold,
                    letterSpacing: 0.6,
                  ),
                ),
              ),
              pw.Expanded(
                child: pw.Padding(
                  padding: const pw.EdgeInsets.fromLTRB(6, 6, 6, 4),
                  child: pw.Column(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      // Large centered QR with quiet zone
                      pw.Container(
                        padding: const pw.EdgeInsets.all(4),
                        color: PdfColors.white,
                        child: pw.BarcodeWidget(
                          barcode: qrBarcode,
                          data: scanValue,
                          width: 22 * PdfPageFormat.mm,
                          height: 22 * PdfPageFormat.mm,
                          drawText: false,
                        ),
                      ),
                      pw.Column(
                        children: [
                          pw.Text(
                            _pdfSafe(asset.displayTag),
                            style: pw.TextStyle(
                              fontSize: 13,
                              fontWeight: pw.FontWeight.bold,
                              letterSpacing: 0.9,
                            ),
                          ),
                          if (options.showItemName)
                            pw.Text(
                              _truncate(itemNamePdf, 26),
                              maxLines: 1,
                              textAlign: pw.TextAlign.center,
                              style: pw.TextStyle(fontSize: 6.8, fontWeight: pw.FontWeight.bold),
                            ),
                          if (options.showSerialNumber && serialPdf.isNotEmpty)
                            pw.Text(
                              'S/N: ${_truncate(serialPdf, 20)}',
                              maxLines: 1,
                              style: const pw.TextStyle(fontSize: 5.8, color: PdfColors.grey800),
                            ),
                        ],
                      ),
                      pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                        children: [
                          pw.Divider(height: 3, thickness: 0.7, color: PdfColors.black),
                          pw.Text(
                            footerPdf,
                            maxLines: 1,
                            textAlign: pw.TextAlign.center,
                            style: pw.TextStyle(fontSize: 4.8, fontWeight: pw.FontWeight.bold, letterSpacing: 0.3),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        }

        // Default 50mm x 50mm Hybrid (QR + 1D Code-128)
        return pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            pw.Container(
              color: PdfColors.black,
              padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 3.5),
              alignment: pw.Alignment.center,
              child: pw.Text(
                unitName,
                maxLines: 1,
                style: pw.TextStyle(
                  color: PdfColors.white,
                  fontSize: 6.8,
                  fontWeight: pw.FontWeight.bold,
                  letterSpacing: 0.6,
                ),
              ),
            ),
            pw.Expanded(
              child: pw.Padding(
                padding: const pw.EdgeInsets.fromLTRB(6, 5, 6, 4),
                child: pw.Column(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Row(
                      crossAxisAlignment: pw.CrossAxisAlignment.center,
                      children: [
                        pw.Expanded(
                          child: pw.Column(
                            crossAxisAlignment: pw.CrossAxisAlignment.start,
                            children: [
                              pw.Text(
                                _pdfSafe(asset.displayTag),
                                style: pw.TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: pw.FontWeight.bold,
                                  letterSpacing: 0.8,
                                ),
                              ),
                              if (options.showItemName) ...[
                                pw.SizedBox(height: 2),
                                pw.Text(
                                  _truncate(itemNamePdf, 26),
                                  maxLines: 2,
                                  style: pw.TextStyle(fontSize: 6.5, fontWeight: pw.FontWeight.bold),
                                ),
                              ],
                              if (options.showSerialNumber && serialPdf.isNotEmpty) ...[
                                pw.SizedBox(height: 1.5),
                                pw.Text(
                                  'S/N: ${_truncate(serialPdf, 16)}',
                                  maxLines: 1,
                                  style: const pw.TextStyle(fontSize: 5.5, color: PdfColors.grey800),
                                ),
                              ],
                              if (options.showCategory && categoryPdf.isNotEmpty) ...[
                                pw.SizedBox(height: 1.5),
                                pw.Text(
                                  categoryPdf,
                                  maxLines: 1,
                                  style: pw.TextStyle(fontSize: 5.2, fontWeight: pw.FontWeight.bold, color: PdfColors.grey700),
                                ),
                              ],
                            ],
                          ),
                        ),
                        pw.SizedBox(width: 4),
                        // Clean QR with quiet zone (no bordering box)
                        pw.Container(
                          padding: const pw.EdgeInsets.all(2.5),
                          color: PdfColors.white,
                          child: pw.BarcodeWidget(
                            barcode: qrBarcode,
                            data: scanValue,
                            width: 15.5 * PdfPageFormat.mm,
                            height: 15.5 * PdfPageFormat.mm,
                            drawText: false,
                          ),
                        ),
                      ],
                    ),
                    pw.Divider(height: 3, thickness: 0.6, color: PdfColors.grey700),
                    // 1D Code-128 with wide left/right quiet zones
                    pw.Padding(
                      padding: const pw.EdgeInsets.symmetric(horizontal: 6),
                      child: pw.Column(
                        children: [
                          pw.BarcodeWidget(
                            barcode: code128,
                            data: scanValue,
                            width: 34 * PdfPageFormat.mm,
                            height: 7.5 * PdfPageFormat.mm,
                            drawText: false,
                          ),
                          pw.SizedBox(height: 1.5),
                          pw.Text(
                            _pdfSafe(scanValue),
                            style: pw.TextStyle(
                              fontSize: 6,
                              fontWeight: pw.FontWeight.bold,
                              font: pw.Font.courierBold(),
                              letterSpacing: 0.8,
                            ),
                          ),
                        ],
                      ),
                    ),
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                      children: [
                        pw.Divider(height: 3, thickness: 0.7, color: PdfColors.black),
                        pw.Text(
                          footerPdf,
                          maxLines: 1,
                          textAlign: pw.TextAlign.center,
                          style: pw.TextStyle(fontSize: 4.7, fontWeight: pw.FontWeight.bold, letterSpacing: 0.3),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        );

      case IndustrialLabelFormat.kd582Mini:
      case IndustrialLabelFormat.compactHardware:
        return pw.Padding(
          padding: const pw.EdgeInsets.all(5),
          child: pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              pw.Container(
                padding: const pw.EdgeInsets.all(2),
                color: PdfColors.white,
                child: pw.BarcodeWidget(
                  barcode: qrBarcode,
                  data: scanValue,
                  width: 17 * PdfPageFormat.mm,
                  height: 17 * PdfPageFormat.mm,
                  drawText: false,
                ),
              ),
              pw.SizedBox(width: 6),
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          unitName,
                          maxLines: 1,
                          style: pw.TextStyle(fontSize: 5.5, fontWeight: pw.FontWeight.bold, letterSpacing: 0.4),
                        ),
                        pw.Divider(height: 3, thickness: 0.6, color: PdfColors.black),
                        pw.Text(
                          _pdfSafe(asset.displayTag),
                          style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, letterSpacing: 0.7),
                        ),
                        if (options.showItemName)
                          pw.Text(
                            _truncate(itemNamePdf, 22),
                            maxLines: 1,
                            style: pw.TextStyle(fontSize: 6.2, fontWeight: pw.FontWeight.bold),
                          ),
                        if (options.showSerialNumber && serialPdf.isNotEmpty)
                          pw.Text(
                            'S/N: ${_truncate(serialPdf, 16)}',
                            maxLines: 1,
                            style: const pw.TextStyle(fontSize: 5.2, color: PdfColors.grey800),
                          ),
                      ],
                    ),
                    pw.Text(
                      footerPdf,
                      maxLines: 1,
                      style: pw.TextStyle(fontSize: 4.3, fontWeight: pw.FontWeight.bold, color: PdfColors.grey800),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );

      case IndustrialLabelFormat.cableWrap:
        return pw.Padding(
          padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          child: pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              pw.BarcodeWidget(
                barcode: qrBarcode,
                data: scanValue,
                width: 11 * PdfPageFormat.mm,
                height: 11 * PdfPageFormat.mm,
                drawText: false,
              ),
              pw.SizedBox(width: 5),
              pw.Expanded(
                child: pw.Column(
                  mainAxisAlignment: pw.MainAxisAlignment.center,
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      _pdfSafe(asset.displayTag),
                      style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold),
                    ),
                    if (options.showItemName)
                      pw.Text(
                        _truncate(itemNamePdf, 16),
                        maxLines: 1,
                        style: const pw.TextStyle(fontSize: 5.5),
                      ),
                    pw.Text(
                      'MAGIQUE GROUP',
                      style: pw.TextStyle(fontSize: 4.5, fontWeight: pw.FontWeight.bold, color: PdfColors.grey700),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );

      case IndustrialLabelFormat.standardEquipment:
      case IndustrialLabelFormat.flightCaseMaster:
      case IndustrialLabelFormat.gatePassReceipt:
        final isLarge = format == IndustrialLabelFormat.flightCaseMaster;
        return pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            pw.Container(
              color: PdfColors.black,
              padding: pw.EdgeInsets.symmetric(horizontal: isLarge ? 10 : 6, vertical: isLarge ? 7 : 3.5),
              alignment: pw.Alignment.center,
              child: pw.Text(
                unitName,
                maxLines: 1,
                style: pw.TextStyle(
                  color: PdfColors.white,
                  fontSize: isLarge ? 12 : 7,
                  fontWeight: pw.FontWeight.bold,
                  letterSpacing: 0.8,
                ),
              ),
            ),
            pw.Expanded(
              child: pw.Padding(
                padding: pw.EdgeInsets.all(isLarge ? 12 : 6),
                child: pw.Column(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Row(
                      crossAxisAlignment: pw.CrossAxisAlignment.center,
                      children: [
                        pw.Expanded(
                          child: pw.Column(
                            crossAxisAlignment: pw.CrossAxisAlignment.start,
                            children: [
                              if (isLarge)
                                pw.Text(
                                  'FLIGHT CASE MASTER',
                                  style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: PdfColors.grey700),
                                ),
                              pw.Text(
                                _pdfSafe(asset.displayTag),
                                style: pw.TextStyle(
                                  fontSize: isLarge ? 26 : 13.5,
                                  fontWeight: pw.FontWeight.bold,
                                  letterSpacing: 1,
                                ),
                              ),
                              if (options.showItemName)
                                pw.Text(
                                  _truncate(itemNamePdf, isLarge ? 36 : 24),
                                  maxLines: 2,
                                  style: pw.TextStyle(fontSize: isLarge ? 11 : 6.8, fontWeight: pw.FontWeight.bold),
                                ),
                              if (options.showSerialNumber && serialPdf.isNotEmpty)
                                pw.Text(
                                  'S/N: $serialPdf',
                                  maxLines: 1,
                                  style: pw.TextStyle(fontSize: isLarge ? 9 : 5.5, color: PdfColors.grey800),
                                ),
                            ],
                          ),
                        ),
                        pw.SizedBox(width: 6),
                        pw.BarcodeWidget(
                          barcode: qrBarcode,
                          data: scanValue,
                          width: (isLarge ? 32 : 14) * PdfPageFormat.mm,
                          height: (isLarge ? 32 : 14) * PdfPageFormat.mm,
                          drawText: false,
                        ),
                      ],
                    ),
                    pw.Padding(
                      padding: pw.EdgeInsets.symmetric(horizontal: isLarge ? 12 : 6),
                      child: pw.Column(
                        children: [
                          pw.BarcodeWidget(
                            barcode: code128,
                            data: scanValue,
                            width: (isLarge ? 72 : 42) * PdfPageFormat.mm,
                            height: (isLarge ? 16 : 7.5) * PdfPageFormat.mm,
                            drawText: false,
                          ),
                          pw.SizedBox(height: 2),
                          pw.Text(
                            _pdfSafe(scanValue),
                            style: pw.TextStyle(
                              fontSize: isLarge ? 9 : 6,
                              fontWeight: pw.FontWeight.bold,
                              font: pw.Font.courierBold(),
                              letterSpacing: 1,
                            ),
                          ),
                        ],
                      ),
                    ),
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                      children: [
                        pw.Divider(height: 4, thickness: isLarge ? 1.2 : 0.7, color: PdfColors.black),
                        pw.Text(
                          footerPdf,
                          maxLines: 1,
                          textAlign: pw.TextAlign.center,
                          style: pw.TextStyle(
                            fontSize: isLarge ? 8 : 5,
                            fontWeight: pw.FontWeight.bold,
                            letterSpacing: 0.4,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
    }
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
  static void printThermalLabelWeb(
    AssetItem asset,
    IndustrialLabelFormat format, {
    AssetStickerOptions options = const AssetStickerOptions(),
  }) {
    printBatchThermalLabelsWeb([asset], format, options: options);
  }

  /// Triggers batch asset HTML label preview window for web printing
  static void printBatchThermalLabelsWeb(
    List<AssetItem> assets,
    IndustrialLabelFormat format, {
    AssetStickerOptions options = const AssetStickerOptions(),
  }) {
    final htmlContent = _generatePrintHtml(assets, format, options);
    _openPrintWindow(htmlContent);
  }

  /// Generates offline-capable HTML print payload with inline vector SVG QR & Code-128 barcodes
  /// and exact millimeter @page sizing.
  static String _generatePrintHtml(
    List<AssetItem> assets,
    IndustrialLabelFormat format,
    AssetStickerOptions options,
  ) {
    final qrBarcode = pw.Barcode.qrCode(errorCorrectLevel: pw.BarcodeQRCorrectionLevel.high);
    final code128 = pw.Barcode.code128();
    final isSquareHero = format == IndustrialLabelFormat.square50 && options.square50Mode == Square50LayoutMode.qrHero;

    final buffer = StringBuffer();
    buffer.writeln('<!DOCTYPE html>');
    buffer.writeln('<html><head><meta charset="utf-8">');
    buffer.writeln('<title>Magique Asset Stickers - ${format.label}</title>');
    buffer.writeln('<style>');
    buffer.writeln('@page { size: ${format.widthMm}mm ${format.heightMm}mm; margin: 0mm !important; }');
    buffer.writeln('* { box-sizing: border-box; margin: 0; padding: 0; }');
    buffer.writeln('html, body { width: ${format.widthMm}mm; height: ${format.heightMm}mm; margin: 0 !important; padding: 0 !important; font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, Arial, sans-serif; background: #fff; color: #000; -webkit-print-color-adjust: exact; print-color-adjust: exact; }');
    buffer.writeln('.label-page { width: ${format.widthMm}mm; height: ${format.heightMm}mm; page-break-after: always; break-inside: avoid; display: flex; flex-direction: column; overflow: hidden; background: #fff; }');
    buffer.writeln('.banner { background: #000; color: #fff; font-size: ${format == IndustrialLabelFormat.flightCaseMaster ? "11pt" : "6.8pt"}; font-weight: 900; letter-spacing: 0.6px; text-transform: uppercase; text-align: center; padding: 1.5mm 2mm; line-height: 1.1; }');
    buffer.writeln('.body { flex: 1; padding: 2mm 2.2mm 1.5mm; display: flex; flex-direction: column; justify-content: space-between; }');
    buffer.writeln('.hybrid-row { display: flex; justify-content: space-between; align-items: center; gap: 2mm; }');
    buffer.writeln('.hero-center { display: flex; flex-direction: column; align-items: center; text-align: center; gap: 1.5mm; }');
    buffer.writeln('.tag { font-size: ${format == IndustrialLabelFormat.flightCaseMaster ? "24pt" : "13.5pt"}; font-weight: 900; letter-spacing: 0.8px; line-height: 1.05; }');
    buffer.writeln('.name { font-size: 6.8pt; font-weight: 800; line-height: 1.15; margin-top: 0.8mm; }');
    buffer.writeln('.meta { font-size: 5.6pt; color: #222; margin-top: 0.5mm; }');
    buffer.writeln('.qr-wrap { background: #fff; padding: 1mm; display: flex; align-items: center; justify-content: center; }');
    buffer.writeln('.qr-wrap svg { width: 100%; height: 100%; display: block; }');
    buffer.writeln('.barcode-wrap { text-align: center; padding: 0 2.5mm; }');
    buffer.writeln('.barcode-wrap svg { width: 100%; height: ${format == IndustrialLabelFormat.flightCaseMaster ? "16mm" : "7.5mm"}; display: block; }');
    buffer.writeln('.barcode-text { font-size: 6pt; font-weight: 800; font-family: monospace; letter-spacing: 0.8px; margin-top: 0.5mm; }');
    buffer.writeln('.divider { border-top: 0.6px solid #444; width: 100%; }');
    buffer.writeln('.footer { border-top: 0.8px solid #000; padding-top: 0.8mm; font-size: 4.8pt; font-weight: 800; text-align: center; letter-spacing: 0.3px; }');
    buffer.writeln('</style></head><body>');

    for (final asset in assets) {
      final scanValue = options.scanPayloadFor(asset);
      final qrSvg = qrBarcode.toSvg(scanValue, width: 120, height: 120, drawText: false);
      final barSvg = code128.toSvg(scanValue, width: 220, height: 55, drawText: false);

      buffer.writeln('<div class="label-page">');
      if (format == IndustrialLabelFormat.kd582Mini || format == IndustrialLabelFormat.compactHardware) {
        buffer.writeln('<div class="body" style="flex-direction:row;align-items:center;gap:2mm;">');
        buffer.writeln('  <div class="qr-wrap" style="width:18mm;height:18mm;flex-shrink:0;">$qrSvg</div>');
        buffer.writeln('  <div style="flex:1;min-width:0;">');
        buffer.writeln('    <div style="font-size:5.5pt;font-weight:900;border-bottom:0.6px solid #000;padding-bottom:0.5mm;">${_escapeHtml(asset.businessUnitName.toUpperCase())}</div>');
        buffer.writeln('    <div class="tag" style="font-size:11.5pt;margin-top:0.8mm;">${_escapeHtml(asset.displayTag)}</div>');
        if (options.showItemName) {
          buffer.writeln('    <div class="name">${_escapeHtml(_truncate(asset.name, 22))}</div>');
        }
        if (options.showSerialNumber && asset.serialNumber.trim().isNotEmpty) {
          buffer.writeln('    <div class="meta">S/N: ${_escapeHtml(_truncate(asset.serialNumber, 16))}</div>');
        }
        buffer.writeln('    <div class="meta" style="font-size:4.4pt;font-weight:800;margin-top:1mm;">${_escapeHtml(options.footerText)}</div>');
        buffer.writeln('  </div>');
        buffer.writeln('</div>');
      } else {
        buffer.writeln('<div class="banner">${_escapeHtml(asset.businessUnitName.toUpperCase())}</div>');
        buffer.writeln('<div class="body">');
        if (isSquareHero) {
          buffer.writeln('  <div class="hero-center">');
          buffer.writeln('    <div class="qr-wrap" style="width:23mm;height:23mm;">$qrSvg</div>');
          buffer.writeln('    <div class="tag">${_escapeHtml(asset.displayTag)}</div>');
          if (options.showItemName) {
            buffer.writeln('    <div class="name">${_escapeHtml(_truncate(asset.name, 26))}</div>');
          }
          if (options.showSerialNumber && asset.serialNumber.trim().isNotEmpty) {
            buffer.writeln('    <div class="meta">S/N: ${_escapeHtml(_truncate(asset.serialNumber, 20))}</div>');
          }
          buffer.writeln('  </div>');
        } else {
          buffer.writeln('  <div class="hybrid-row">');
          buffer.writeln('    <div style="flex:1;min-width:0;">');
          buffer.writeln('      <div class="tag">${_escapeHtml(asset.displayTag)}</div>');
          if (options.showItemName) {
            buffer.writeln('      <div class="name">${_escapeHtml(_truncate(asset.name, 24))}</div>');
          }
          if (options.showSerialNumber && asset.serialNumber.trim().isNotEmpty) {
            buffer.writeln('      <div class="meta">S/N: ${_escapeHtml(_truncate(asset.serialNumber, 16))}</div>');
          }
          if (options.showCategory && asset.category.trim().isNotEmpty) {
            buffer.writeln('      <div class="meta" style="font-weight:700;">${_escapeHtml(asset.category.toUpperCase())}</div>');
          }
          buffer.writeln('    </div>');
          buffer.writeln('    <div class="qr-wrap" style="width:16.5mm;height:16.5mm;flex-shrink:0;">$qrSvg</div>');
          buffer.writeln('  </div>');
          buffer.writeln('  <div class="divider"></div>');
          buffer.writeln('  <div class="barcode-wrap">');
          buffer.writeln('    $barSvg');
          buffer.writeln('    <div class="barcode-text">${_escapeHtml(scanValue)}</div>');
          buffer.writeln('  </div>');
        }
        buffer.writeln('  <div class="footer">${_escapeHtml(options.footerText)}</div>');
        buffer.writeln('</div>');
      }
      buffer.writeln('</div>');
    }

    buffer.writeln('<script>window.onload = function() { window.print(); }</script>');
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
    return text
        .replaceAll('^', ' ')
        .replaceAll('~', ' ')
        .replaceAll('"', "'")
        .replaceAll('–', '-')
        .replaceAll('—', '-')
        .replaceAll('•', '-')
        .replaceAll('\n', ' ')
        .trim();
  }

  /// Strips non-Latin-1 punctuation unsupported by standard built-in PDF Helvetica font.
  static String _pdfSafe(String text) {
    return text
        .replaceAll('–', '-')
        .replaceAll('—', '-')
        .replaceAll('•', '|')
        .replaceAll('×', 'x')
        .replaceAll('\u2018', "'")
        .replaceAll('\u2019', "'")
        .replaceAll('\u201C', '"')
        .replaceAll('\u201D', '"')
        .trim();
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
class Code128Pattern {
  static const List<String> _patterns = [
    "212222", "222122", "222221", "121223", "121322", "131222", "122213", "122312", "132212", "221213",
    "221312", "231212", "112232", "122132", "122231", "113222", "123122", "123221", "223211", "221132",
    "221231", "213212", "223112", "312131", "311222", "321122", "321221", "312212", "322112", "322211",
    "212123", "212321", "232121", "111323", "131123", "131321", "112313", "132113", "132311", "211313",
    "231113", "231311", "112133", "112331", "132131", "113123", "113321", "133121", "313121", "211331",
    "231131", "213113", "213311", "213131", "311123", "311321", "331121", "312113", "312311", "332111",
    "314111", "221411", "431111", "111224", "111422", "121124", "121421", "141122", "141221", "112214",
    "112412", "122114", "122411", "142112", "142211", "241211", "221114", "413111", "241112", "134111",
    "111242", "121142", "121241", "114212", "124112", "124211", "411212", "421112", "421211", "212141",
    "214121", "412121", "111143", "111341", "131141", "114113", "114311", "411113", "411311", "113141",
    "114131", "311141", "411131", "211412", "211214", "211232", "2331112"
  ];

  static String encode(String text) {
    if (text.isEmpty) text = "MAGIQUE";
    final values = <int>[104];
    var checksum = 104;

    for (int i = 0; i < text.length; i++) {
      final code = text.codeUnitAt(i) - 32;
      final val = code.clamp(0, 95);
      values.add(val);
      checksum += val * (i + 1);
    }

    final checkChar = checksum % 103;
    values.add(checkChar);
    values.add(106);

    final patternStr = StringBuffer();
    for (final v in values) {
      if (v >= 0 && v < _patterns.length) {
        patternStr.write(_patterns[v]);
      }
    }
    return patternStr.toString();
  }
}

/// Real scannable Code-128 1D Barcode Canvas Painter using ISO-compliant barcode elements.
class Code128Painter extends CustomPainter {
  final String text;

  Code128Painter({required this.text});

  @override
  void paint(Canvas canvas, Size size) {
    final safeText = text.trim().isEmpty ? 'MQ-0001' : text.trim();
    final paint = Paint()
      ..color = Colors.black
      ..style = PaintingStyle.fill;

    try {
      final barcode = pw.Barcode.code128();
      final elements = barcode.make(
        safeText,
        width: size.width,
        height: size.height,
        drawText: false,
      );
      for (final elem in elements) {
        if (elem is pw.BarcodeBar && elem.black) {
          canvas.drawRect(
            Rect.fromLTWH(elem.left, elem.top, elem.width, elem.height),
            paint,
          );
        }
      }
    } catch (_) {
      // Safe fallback using Code128Pattern
      final pattern = Code128Pattern.encode(safeText);
      var totalUnits = 0;
      for (int i = 0; i < pattern.length; i++) {
        totalUnits += int.tryParse(pattern[i]) ?? 1;
      }
      final unitWidth = size.width / (totalUnits == 0 ? 1 : totalUnits);
      double x = 0;
      for (int i = 0; i < pattern.length; i++) {
        final w = (int.tryParse(pattern[i]) ?? 1) * unitWidth;
        if (i.isEven) {
          canvas.drawRect(Rect.fromLTWH(x, 0, w, size.height), paint);
        }
        x += w;
      }
    }
  }

  @override
  bool shouldRepaint(covariant Code128Painter oldDelegate) => oldDelegate.text != text;
}

/// Real scannable 2D QR Code Widget (ECC Level H) with a guaranteed pure white quiet zone.
class QrMatrixWidget extends StatelessWidget {
  final String data;
  final double size;
  final double quietZonePadding;

  const QrMatrixWidget({
    super.key,
    required this.data,
    this.size = 90,
    this.quietZonePadding = 6,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      color: Colors.white,
      padding: EdgeInsets.all(quietZonePadding),
      child: CustomPaint(
        painter: _RealQrPainter(data: data),
      ),
    );
  }
}

class _RealQrPainter extends CustomPainter {
  final String data;

  _RealQrPainter({required this.data});

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final safeData = data.trim().isEmpty ? 'MQ-0001' : data.trim();
    final blackPaint = Paint()
      ..color = Colors.black
      ..style = PaintingStyle.fill;

    try {
      final qr = pw.Barcode.qrCode(
        errorCorrectLevel: pw.BarcodeQRCorrectionLevel.high,
      );
      final elements = qr.make(
        safeData,
        width: size.width,
        height: size.height,
        drawText: false,
      );

      for (final elem in elements) {
        if (elem is pw.BarcodeBar && elem.black) {
          // Add tiny 0.2px overlap to prevent hairline sub-pixel gaps on scaled canvases
          canvas.drawRect(
            Rect.fromLTWH(elem.left, elem.top, elem.width + 0.2, elem.height + 0.2),
            blackPaint,
          );
        }
      }
    } catch (_) {
      // Leave quiet zone intact if malformed characters prevent QR matrix generation
    }
  }

  @override
  bool shouldRepaint(covariant _RealQrPainter oldDelegate) => oldDelegate.data != data;
}
