import 'package:flutter/material.dart';
import 'package:magique_core/core/models/bar_models.dart';
import '../bar_ui_kit.dart';

/// Clean Table / Walk-In selector sheet
class PosTablePicker {
  static Future<void> show(
    BuildContext context, {
    required List<VenueZoneModel> zones,
    required String? selectedTableId,
    required bool isSwahili,
    required void Function(String? tableId, String label, String paymentMode) onSelected,
  }) async {
    final sw = isSwahili;
    final allTables = <Map<String, dynamic>>[
      {'id': null, 'label': 'Walk-In Counter', 'zone': 'Counter', 'mode': 'PayFirst'},
      ...zones.expand((z) => z.tables.map((t) => {
            'id': t.id,
            'label': t.label,
            'zone': z.name,
            'mode': z.paymentMode,
          })),
    ];

    await showModalBottomSheet(
      context: context,
      backgroundColor: BarClassic.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              sw ? 'Chagua Meza au Kaunta' : 'Select Service Table / Counter',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: allTables.map((t) {
                final isSelected = selectedTableId == t['id'];
                return InkWell(
                  onTap: () {
                    onSelected(t['id'] as String?, t['label'] as String, t['mode'] as String);
                    Navigator.pop(ctx);
                  },
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: isSelected ? BarClassic.ink : BarClassic.subtleSurface,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: isSelected ? BarClassic.ink : BarClassic.border),
                    ),
                    child: Text(
                      '${t['label']} (${t['zone']})',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: isSelected ? Colors.white : BarClassic.ink,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }
}
