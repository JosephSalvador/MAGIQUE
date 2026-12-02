import 'package:flutter/material.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ui/core/theme/tokens/design_tokens.dart';
import '../bar_ui_kit.dart';
import 'add_bar_product_dialog.dart';
import 'bar_setup_station_table_dialog.dart';

/// Actionable Venue Launchpad shown when a venue starts with zero stations & products.
/// Calls real PostgreSQL API endpoints to provision a starter Tanzania Bar & Lounge menu in one click.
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
      widget.onNotify(sw ? 'Kampuni haijachaguliwa.' : 'No active business unit found.', isError: true);
      return;
    }

    setState(() => _provisioning = true);
    try {
      // 1. Create 3 Counters
      final mainBarRes = await ApiService.createBarStation(
        businessUnitId: buId,
        code: 'STN-BAR',
        name: 'Main Bar (Beer & Soda)',
        stationType: 'LocalBeerAndSoda',
        tracksStock: true,
      );
      final spiritsBarRes = await ApiService.createBarStation(
        businessUnitId: buId,
        code: 'STN-SPIRITS',
        name: 'VIP Spirits & Wine',
        stationType: 'Spirits',
        tracksStock: true,
      );
      final jikoRes = await ApiService.createBarStation(
        businessUnitId: buId,
        code: 'STN-JIKO',
        name: 'Jiko & Grill',
        stationType: 'Kitchen',
        tracksStock: false,
        isIndependentSettlement: true,
      );

      final mainBarId = (mainBarRes['data'] as Map<String, dynamic>?)?['id']?.toString();
      final spiritsId = (spiritsBarRes['data'] as Map<String, dynamic>?)?['id']?.toString();
      final jikoId = (jikoRes['data'] as Map<String, dynamic>?)?['id']?.toString();

      // 2. Create 2 Zones + 10 Tables
      await ApiService.createBarZone(
        businessUnitId: buId,
        code: 'ZN-FLOOR',
        name: 'Main Floor',
        paymentMode: 'PayFirst',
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

      // 3. Create 8 authentic starter drinks & food with real opening store/counter stock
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
          'name': 'Jameson Irish Whiskey 750ml',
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
          'name': 'Chipsi Kuku & Salad',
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
        widget.onNotify(
          sw
              ? 'Menu ya Bar, Kaunta 3, Meza 10 na vinywaji 8 vimesajiliwa kikamilifu!'
              : 'Loaded 3 Counters, 10 Tables & 8 Lounge Menu Items into live database!',
        );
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
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: AppRadius.radiusLg,
        border: Border.all(color: AppColors.borderLight),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.primaryBlueTint,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.local_bar_rounded, color: AppColors.primaryBlue, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      sw ? 'Anzisha Baa & Menu Yako Kwa Sekunde' : 'Launch Your Bar & Lounge Workspace',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: BarClassic.ink),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      sw
                          ? 'Sajili kaunta, meza, na vinywaji vyako — au pakia orodha ya kuanzia ya baa za Tanzania papo hapo.'
                          : 'Set up your counters, tables, and beverage catalog — or load the ready-to-sell Tanzania Lounge starter kit.',
                      style: const TextStyle(fontSize: 12.5, color: BarClassic.muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              ElevatedButton.icon(
                onPressed: _provisioning ? null : _provisionTanzaniaStarterKit,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryBlue,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                icon: _provisioning
                    ? const SizedBox(
                        width: 15,
                        height: 15,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.bolt_rounded, size: 18),
                label: Text(
                  _provisioning
                      ? (sw ? 'Inapakia Menu & Kaunta...' : 'Setting up Lounge...')
                      : (sw ? 'Pakia Menu & Kaunta za Kuanzia (1-Click)' : 'Load Lounge Starter Kit (Counters + 8 Items)'),
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
              ),
              if (buId != null)
                OutlinedButton.icon(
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
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  ),
                  icon: const Icon(Icons.add_rounded, size: 17),
                  label: Text(sw ? 'Sajili Kinywaji Mwenyewe' : 'Add Custom Item', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                ),
              if (buId != null)
                OutlinedButton.icon(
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
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  ),
                  icon: const Icon(Icons.storefront_outlined, size: 17),
                  label: Text(sw ? 'Ongeza Kaunta & Meza' : 'Setup Counters & Tables', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
