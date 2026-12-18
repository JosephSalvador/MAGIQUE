import 'package:flutter/material.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ui/core/theme/tokens/design_tokens.dart';
import '../bar_ui_kit.dart';
import 'add_bar_product_dialog.dart';
import 'bar_setup_station_table_dialog.dart';

/// Quick Bar Setup Card when a venue has zero stations & products.
class BarStarterSetupCard extends StatefulWidget {
  final String? businessUnitId;
  final bool isSwahili;
  final Future<void> Function() onRefresh;
  final void Function(String message, {bool isError}) onNotify;

  const BarStarterSetupCard({
    super.key,
    required this.businessUnitId,
    required this.isSwahili,
    required this.onRefresh,
    required this.onNotify,
  });

  @override
  State<BarStarterSetupCard> createState() => _BarStarterSetupCardState();
}

class _BarStarterSetupCardState extends State<BarStarterSetupCard> {
  bool _provisioning = false;

  Future<void> _provisionTanzaniaStarterKit() async {
    final buId = widget.businessUnitId;
    final sw = widget.isSwahili;
    if (buId == null || _provisioning) {
      widget.onNotify(sw ? 'Chagua kampuni' : 'Select company', isError: true);
      return;
    }

    setState(() => _provisioning = true);
    try {
      final mainBarRes = await ApiService.createBarStation(
        businessUnitId: buId,
        code: 'STN-BAR',
        name: 'Main Bar',
        stationType: 'LocalBeerAndSoda',
        tracksStock: true,
      );
      final spiritsBarRes = await ApiService.createBarStation(
        businessUnitId: buId,
        code: 'STN-SPIRITS',
        name: 'VIP Spirits',
        stationType: 'Spirits',
        tracksStock: true,
      );
      final jikoRes = await ApiService.createBarStation(
        businessUnitId: buId,
        code: 'STN-JIKO',
        name: 'Jiko',
        stationType: 'Kitchen',
        tracksStock: false,
        isIndependentSettlement: true,
      );

      final mainBarId = (mainBarRes['data'] as Map<String, dynamic>?)?['id']?.toString();
      final spiritsId = (spiritsBarRes['data'] as Map<String, dynamic>?)?['id']?.toString();
      final jikoId = (jikoRes['data'] as Map<String, dynamic>?)?['id']?.toString();

      await ApiService.createBarZone(
        businessUnitId: buId,
        code: 'ZN-FLOOR',
        name: 'Main Floor',
        paymentMode: 'OpenTab',
        tableCount: 6,
        tablePrefix: 'T',
      );
      await ApiService.createBarZone(
        businessUnitId: buId,
        code: 'ZN-VIP',
        name: 'VIP Lounge',
        paymentMode: 'OpenTab',
        maxTabLimitTzs: 1500000,
        tableCount: 4,
        tablePrefix: 'VIP',
      );

      final items = <Map<String, dynamic>>[
        {
          'code': 'BEER-SER-500',
          'name': 'Serengeti Lite 500ml',
          'category': 'Beer',
          'unitType': 'BTL',
          'volumeMl': 500,
          'cost': 2200.0,
          'price': 4000.0,
          'store': 96,
          'counter': 48,
          'stationId': mainBarId,
          'mode': 'CrateAndUnit',
          'crate': 24,
          'totSale': false,
          'totPrice': 0.0,
          'empties': true,
        },
        {
          'code': 'BEER-KILI-500',
          'name': 'Kilimanjaro Lager 500ml',
          'category': 'Beer',
          'unitType': 'BTL',
          'volumeMl': 500,
          'cost': 2200.0,
          'price': 4000.0,
          'store': 96,
          'counter': 48,
          'stationId': mainBarId,
          'mode': 'CrateAndUnit',
          'crate': 24,
          'totSale': false,
          'totPrice': 0.0,
          'empties': true,
        },
        {
          'code': 'BEER-CASTLE-375',
          'name': 'Castle Lite 375ml',
          'category': 'Beer',
          'unitType': 'BTL',
          'volumeMl': 375,
          'cost': 2400.0,
          'price': 4500.0,
          'store': 72,
          'counter': 24,
          'stationId': mainBarId,
          'mode': 'CrateAndUnit',
          'crate': 24,
          'totSale': false,
          'totPrice': 0.0,
          'empties': true,
        },
        {
          'code': 'SODA-COKE-350',
          'name': 'Coca-Cola 350ml',
          'category': 'SoftDrink',
          'unitType': 'BTL',
          'volumeMl': 350,
          'cost': 900.0,
          'price': 2000.0,
          'store': 72,
          'counter': 36,
          'stationId': mainBarId,
          'mode': 'CrateAndUnit',
          'crate': 24,
          'totSale': false,
          'totPrice': 0.0,
          'empties': true,
        },
        {
          'code': 'SPIR-HEN-700',
          'name': 'Hennessy VSOP 700ml',
          'category': 'Cognac',
          'unitType': 'BTL',
          'volumeMl': 700,
          'cost': 165000.0,
          'price': 280000.0,
          'store': 12,
          'counter': 4,
          'stationId': spiritsId ?? mainBarId,
          'mode': 'BottleAndTot',
          'crate': 6,
          'totSale': true,
          'totPrice': 15000.0,
          'empties': true,
        },
        {
          'code': 'WHK-JWB-750',
          'name': 'Johnnie Walker Black 750ml',
          'category': 'Whisky',
          'unitType': 'BTL',
          'volumeMl': 750,
          'cost': 92000.0,
          'price': 160000.0,
          'store': 12,
          'counter': 5,
          'stationId': spiritsId ?? mainBarId,
          'mode': 'BottleAndTot',
          'crate': 12,
          'totSale': true,
          'totPrice': 9000.0,
          'empties': true,
        },
        {
          'code': 'WHK-JAM-750',
          'name': 'Jameson 750ml',
          'category': 'Whisky',
          'unitType': 'BTL',
          'volumeMl': 750,
          'cost': 68000.0,
          'price': 120000.0,
          'store': 12,
          'counter': 5,
          'stationId': spiritsId ?? mainBarId,
          'mode': 'BottleAndTot',
          'crate': 12,
          'totSale': true,
          'totPrice': 7000.0,
          'empties': true,
        },
        {
          'code': 'FOOD-CHIPS-KUKU',
          'name': 'Chipsi Kuku',
          'category': 'Food',
          'unitType': 'PLATE',
          'volumeMl': 0,
          'cost': 7500.0,
          'price': 15000.0,
          'store': 0,
          'counter': 0,
          'stationId': jikoId ?? mainBarId,
          'mode': 'PortionOrService',
          'crate': 1,
          'totSale': false,
          'totPrice': 0.0,
          'empties': false,
        },
      ];

      for (final item in items) {
        await ApiService.createBarProduct(
          businessUnitId: buId,
          code: item['code'] as String,
          name: item['name'] as String,
          category: item['category'] as String,
          unitType: item['unitType'] as String,
          volumeMl: item['volumeMl'] as int,
          costPriceTzs: item['cost'] as double,
          priceTzs: item['price'] as double,
          totSellingPriceTzs: item['totPrice'] as double,
          initialMainStoreUnits: item['store'] as int,
          initialFrontBarUnits: item['counter'] as int,
          minReorderPoint: (item['totSale'] == true || item['mode'] == 'PortionOrService') ? 3 : 12,
          defaultStationId: item['stationId'] as String?,
          trackingMode: item['mode'] as String,
          unitsPerCrate: item['crate'] as int,
          totsPerBottle: 25,
          allowWholeBottleSale: true,
          allowTotSale: item['totSale'] as bool,
          requiresEmptyBottleReturn: item['empties'] as bool,
        );
      }

      await widget.onRefresh();
      if (mounted) {
        widget.onNotify(sw ? 'Menu imepakiwa' : 'Starter menu loaded');
      }
    } finally {
      if (mounted) setState(() => _provisioning = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sw = widget.isSwahili;
    final buId = widget.businessUnitId;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: AppRadius.radiusLg,
        border: Border.all(color: AppColors.borderLight),
        boxShadow: AppShadows.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.primaryBlueTint,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.local_bar_rounded, color: AppColors.primaryBlue, size: 26),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  sw ? 'Anzisha Stoo & Menyu' : 'Quick Venue Setup',
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: BarClassic.ink),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              SizedBox(
                height: 48,
                child: ElevatedButton.icon(
                  onPressed: _provisioning ? null : _provisionTanzaniaStarterKit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryBlue,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  icon: _provisioning
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Icon(Icons.bolt_rounded, size: 18),
                  label: Text(
                    _provisioning ? '...' : (sw ? 'Pakia Menu' : 'Load Menu'),
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              if (buId != null)
                SizedBox(
                  height: 48,
                  child: OutlinedButton.icon(
                    onPressed: _provisioning
                        ? null
                        : () => AddBarProductDialog.show(
                              context: context,
                              businessUnitId: buId,
                              stations: const [],
                              isSwahili: sw,
                              onSuccess: widget.onRefresh,
                              onNotify: widget.onNotify,
                            ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: BarClassic.ink,
                      side: const BorderSide(color: BarClassic.border),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                    ),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: Text(sw ? 'Ongeza Bidhaa' : 'Add Item', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                  ),
                ),
              if (buId != null)
                SizedBox(
                  height: 48,
                  child: OutlinedButton.icon(
                    onPressed: _provisioning
                        ? null
                        : () => BarSetupStationTableDialog.show(
                              context: context,
                              businessUnitId: buId,
                              isSwahili: sw,
                              onSuccess: widget.onRefresh,
                              onNotify: widget.onNotify,
                            ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: BarClassic.ink,
                      side: const BorderSide(color: BarClassic.border),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                    ),
                    icon: const Icon(Icons.storefront_outlined, size: 18),
                    label: Text(sw ? 'Weka Meza' : 'Setup Tables', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
