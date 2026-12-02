import 'package:flutter/material.dart';
import 'package:magique_core/core/models/app_models.dart';
import 'package:magique_hardware/services/industrial_label_service.dart';
import 'package:magique_ui/core/theme/app_theme.dart';

/// True-to-aspect-ratio physical thermal asset sticker preview.
/// Renders 1:1 visual parity with TSPL, ZPL II, and Vector PDF print outputs,
/// using real scannable ECC-H QR codes and ISO Code-128 barcodes with strict white quiet zones.
class AssetStickerPreview extends StatelessWidget {
  final String businessUnitName;
  final String displayTag;
  final String scanPayload;
  final String itemName;
  final String serialNumber;
  final String category;
  final IndustrialLabelFormat format;
  final AssetStickerOptions options;
  final bool showDimensionCallout;

  const AssetStickerPreview({
    super.key,
    required this.businessUnitName,
    required this.displayTag,
    required this.scanPayload,
    required this.itemName,
    required this.serialNumber,
    required this.category,
    this.format = IndustrialLabelFormat.square50,
    this.options = const AssetStickerOptions(),
    this.showDimensionCallout = true,
  });

  factory AssetStickerPreview.fromAsset({
    Key? key,
    required AssetItem asset,
    IndustrialLabelFormat format = IndustrialLabelFormat.square50,
    AssetStickerOptions options = const AssetStickerOptions(),
    bool showDimensionCallout = true,
  }) {
    return AssetStickerPreview(
      key: key,
      businessUnitName: asset.businessUnitName,
      displayTag: asset.displayTag,
      scanPayload: options.scanPayloadFor(asset),
      itemName: asset.name,
      serialNumber: asset.serialNumber,
      category: asset.category,
      format: format,
      options: options,
      showDimensionCallout: showDimensionCallout,
    );
  }

  Size _canvasSizeForFormat(IndustrialLabelFormat fmt) {
    // Scaled consistently in mm -> px for crisp on-screen inspection
    switch (fmt) {
      case IndustrialLabelFormat.square50:
        return const Size(310, 310); // Exact 1:1 square (50mm x 50mm)
      case IndustrialLabelFormat.kd582Mini:
        return const Size(326, 170); // 48mm x 25mm
      case IndustrialLabelFormat.compactHardware:
        return const Size(340, 170); // 50mm x 25mm
      case IndustrialLabelFormat.standardEquipment:
        return const Size(348, 240); // 58mm x 40mm
      case IndustrialLabelFormat.cableWrap:
        return const Size(290, 114); // 38mm x 15mm
      case IndustrialLabelFormat.flightCaseMaster:
        return const Size(300, 450); // 100mm x 150mm (2:3 vertical)
      case IndustrialLabelFormat.gatePassReceipt:
        return const Size(300, 380); // 80mm continuous slip
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = _canvasSizeForFormat(format);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showDimensionCallout) ...[
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.straighten_rounded, size: 13, color: AppColors.textMuted),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  '${format.widthMm.toInt()} mm × ${format.heightMm.toInt()} mm  •  ${format == IndustrialLabelFormat.square50 ? options.square50Mode.label : format.label}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textMuted,
                    letterSpacing: 0.2,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
        ],
        // Die-cut thermal sticker mat
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Container(
            width: size.width,
            height: size.height,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12), // ~2mm die-cut rounded corners
              border: Border.all(color: Colors.black26, width: 1.2),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x1F0F172A),
                  blurRadius: 20,
                  offset: Offset(0, 8),
                ),
              ],
            ),
            child: _buildStickerInterior(),
          ),
        ),
      ],
    );
  }

  Widget _buildStickerInterior() {
    switch (format) {
      case IndustrialLabelFormat.square50:
        if (options.square50Mode == Square50LayoutMode.qrHero) {
          return _buildSquare50QrHero();
        } else if (options.square50Mode == Square50LayoutMode.barcode1D) {
          return _buildSquare50Barcode1D();
        }
        return _buildSquare50Hybrid();
      case IndustrialLabelFormat.kd582Mini:
      case IndustrialLabelFormat.compactHardware:
        return _buildCompactQrSplit();
      case IndustrialLabelFormat.cableWrap:
        return _buildCableWrap();
      case IndustrialLabelFormat.standardEquipment:
        return _buildStandardEquipment();
      case IndustrialLabelFormat.flightCaseMaster:
      case IndustrialLabelFormat.gatePassReceipt:
        return _buildFlightCaseMaster();
    }
  }

  /// Primary 50mm × 50mm Hybrid Layout (QR + Code-128) — exact 1:1 with TSPL / ZPL / PDF.
  Widget _buildSquare50Hybrid() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Inverted Monochrome Brand Banner
        _buildTopBanner(fontSize: 11.5, verticalPadding: 7),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 11, 14, 9),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // Identity Left + High-ECC QR Right (clean white quiet zone, no black frame)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              displayTag,
                              style: const TextStyle(
                                color: Colors.black,
                                fontSize: 25,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1.2,
                                height: 1.05,
                              ),
                            ),
                          ),
                          if (options.showItemName) ...[
                            const SizedBox(height: 5),
                            Text(
                              itemName,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.black,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                height: 1.18,
                              ),
                            ),
                          ],
                          if (options.showSerialNumber && serialNumber.trim().isNotEmpty) ...[
                            const SizedBox(height: 3),
                            Text(
                              'S/N: $serialNumber',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.black87,
                                fontSize: 9.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                          if (options.showCategory && category.trim().isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                              decoration: BoxDecoration(
                                border: Border.all(color: Colors.black87, width: 0.9),
                                borderRadius: BorderRadius.circular(3),
                              ),
                              child: Text(
                                category.toUpperCase(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.black,
                                  fontSize: 8,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    QrMatrixWidget(
                      data: scanPayload,
                      size: 102,
                      quietZonePadding: 6,
                    ),
                  ],
                ),

                // Subtle separator
                const Divider(color: Colors.black38, height: 1, thickness: 0.8),

                // 1D Code-128 Barcode with wide left/right quiet zones (>=4mm equivalent)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        height: 42,
                        width: double.infinity,
                        child: CustomPaint(
                          painter: Code128Painter(text: scanPayload),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        scanPayload,
                        style: AppTheme.monospace.copyWith(
                          color: Colors.black,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),

                // Crisp English Ownership Footer
                _buildFooterLine(fontSize: 8.5),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// 50mm × 50mm QR Hero Layout (Rentman / Cheqroom clean high-visibility style).
  Widget _buildSquare50QrHero() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildTopBanner(fontSize: 11.5, verticalPadding: 7),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 9),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                QrMatrixWidget(
                  data: scanPayload,
                  size: 142,
                  quietZonePadding: 8,
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        displayTag,
                        style: const TextStyle(
                          color: Colors.black,
                          fontSize: 24,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.5,
                          height: 1.05,
                        ),
                      ),
                    ),
                    if (options.showItemName) ...[
                      const SizedBox(height: 3),
                      Text(
                        itemName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.black,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                    if (options.showSerialNumber && serialNumber.trim().isNotEmpty) ...[
                      const SizedBox(height: 1.5),
                      Text(
                        'S/N: $serialNumber',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.black87,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
                _buildFooterLine(fontSize: 8.5),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// 50mm × 50mm Linear Barcode 1D Layout (for 1D red laser scanners with zero QR interference).
  Widget _buildSquare50Barcode1D() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildTopBanner(fontSize: 11.5, verticalPadding: 7),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 9),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        displayTag,
                        style: const TextStyle(
                          color: Colors.black,
                          fontSize: 26,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.5,
                          height: 1.05,
                        ),
                      ),
                    ),
                    if (options.showItemName) ...[
                      const SizedBox(height: 3),
                      Text(
                        itemName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.black,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                    if (options.showSerialNumber && serialNumber.trim().isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        'S/N: $serialNumber',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.black87,
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        height: 52,
                        width: double.infinity,
                        child: CustomPaint(
                          painter: Code128Painter(text: scanPayload),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        scanPayload,
                        style: AppTheme.monospace.copyWith(
                          color: Colors.black,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.8,
                        ),
                      ),
                    ],
                  ),
                ),
                _buildFooterLine(fontSize: 8.5),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// 48×25mm & 50×25mm Compact Hardware (QR-left + crisp identity right).
  Widget _buildCompactQrSplit() {
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          QrMatrixWidget(
            data: scanPayload,
            size: 122,
            quietZonePadding: 6,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      businessUnitName.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.black,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.7,
                      ),
                    ),
                    const Divider(color: Colors.black, height: 8, thickness: 1.2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        displayTag,
                        style: const TextStyle(
                          color: Colors.black,
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.0,
                          height: 1.05,
                        ),
                      ),
                    ),
                    if (options.showItemName) ...[
                      const SizedBox(height: 4),
                      Text(
                        itemName,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.black,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          height: 1.15,
                        ),
                      ),
                    ],
                    if (options.showSerialNumber && serialNumber.trim().isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        'S/N: $serialNumber',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.black87, fontSize: 9, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ],
                ),
                Text(
                  options.footerText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.black87,
                    fontSize: 7.8,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.3,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 38×15mm Micro Cable Wrap Tag.
  Widget _buildCableWrap() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          QrMatrixWidget(
            data: scanPayload,
            size: 86,
            quietZonePadding: 4,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    displayTag,
                    style: const TextStyle(
                      color: Colors.black,
                      fontSize: 19,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.8,
                      height: 1,
                    ),
                  ),
                ),
                if (options.showItemName) ...[
                  const SizedBox(height: 4),
                  Text(
                    itemName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.black, fontSize: 10.5, fontWeight: FontWeight.w700),
                  ),
                ],
                const SizedBox(height: 3),
                const Text(
                  'PROPERTY OF MAGIQUE GROUP',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: Colors.black54, fontSize: 7.5, fontWeight: FontWeight.w800),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 58×40mm Standard Equipment Dual-Scan Tag.
  Widget _buildStandardEquipment() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildTopBanner(fontSize: 10.5, verticalPadding: 6),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            displayTag,
                            style: const TextStyle(
                              color: Colors.black,
                              fontSize: 23,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 1.2,
                              height: 1.05,
                            ),
                          ),
                          if (options.showItemName) ...[
                            const SizedBox(height: 3),
                            Text(
                              itemName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: Colors.black, fontSize: 11, fontWeight: FontWeight.w800),
                            ),
                          ],
                          if (options.showSerialNumber && serialNumber.trim().isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              'S/N: $serialNumber',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: Colors.black87, fontSize: 9.5, fontWeight: FontWeight.w600),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    QrMatrixWidget(data: scanPayload, size: 78, quietZonePadding: 5),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Column(
                    children: [
                      SizedBox(
                        height: 38,
                        width: double.infinity,
                        child: CustomPaint(painter: Code128Painter(text: scanPayload)),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        scanPayload,
                        style: AppTheme.monospace.copyWith(
                          color: Colors.black,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
                _buildFooterLine(fontSize: 8.2),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// 100×150mm Flight Case Road Master / 80mm Voucher.
  Widget _buildFlightCaseMaster() {
    final isVoucher = format == IndustrialLabelFormat.gatePassReceipt;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildTopBanner(fontSize: 13, verticalPadding: 10),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  children: [
                    Text(
                      isVoucher ? 'ASSET GATE PASS VOUCHER' : 'FLIGHT CASE MASTER',
                      style: const TextStyle(
                        color: Colors.black54,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.2,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      displayTag,
                      style: const TextStyle(
                        color: Colors.black,
                        fontSize: 32,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.8,
                        height: 1.05,
                      ),
                    ),
                  ],
                ),
                QrMatrixWidget(data: scanPayload, size: isVoucher ? 118 : 146, quietZonePadding: 8),
                Column(
                  children: [
                    const Divider(color: Colors.black38, height: 10, thickness: 1),
                    if (options.showItemName)
                      Text(
                        itemName,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.black, fontSize: 13, fontWeight: FontWeight.w900),
                      ),
                    if (options.showSerialNumber && serialNumber.trim().isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        'S/N: $serialNumber${options.showCategory ? "  •  ${category.toUpperCase()}" : ""}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.black87, fontSize: 10, fontWeight: FontWeight.w700),
                      ),
                    ],
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Column(
                    children: [
                      SizedBox(
                        height: 46,
                        width: double.infinity,
                        child: CustomPaint(painter: Code128Painter(text: scanPayload)),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        scanPayload,
                        style: AppTheme.monospace.copyWith(
                          color: Colors.black,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.5,
                        ),
                      ),
                    ],
                  ),
                ),
                _buildFooterLine(fontSize: 8.5),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTopBanner({required double fontSize, required double verticalPadding}) {
    return Container(
      color: Colors.black,
      padding: EdgeInsets.symmetric(horizontal: 10, vertical: verticalPadding),
      alignment: Alignment.center,
      child: Text(
        businessUnitName.toUpperCase(),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: Colors.white,
          fontSize: fontSize,
          fontWeight: FontWeight.w900,
          letterSpacing: 1.0,
        ),
      ),
    );
  }

  Widget _buildFooterLine({required double fontSize}) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Divider(color: Colors.black, height: 6, thickness: 1.1),
        Text(
          options.footerText,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Colors.black,
            fontSize: fontSize,
            fontWeight: FontWeight.w900,
            letterSpacing: 0.5,
          ),
        ),
      ],
    );
  }
}
