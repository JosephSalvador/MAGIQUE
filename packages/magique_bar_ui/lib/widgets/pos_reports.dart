import 'package:flutter/material.dart';
import 'package:magique_core/core/models/bar_models.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_hardware/services/bar_bill.dart';

class PosReports extends StatelessWidget {
  const PosReports({super.key, required this.snapshot, required this.sw, required this.stock});
  final BarWorkspaceSnapshot snapshot;
  final bool sw;
  final bool stock;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      tooltip: stock ? (sw ? 'Ripoti ya stoo' : 'Stock report') : (sw ? 'Ripoti ya malipo' : 'Payment report'),
      icon: const Icon(Icons.summarize_outlined),
      itemBuilder: (_) => [
        PopupMenuItem(value: 'print', child: Text(sw ? 'Chapisha 80 mm' : 'Print 80 mm')),
        const PopupMenuItem(value: 'xlsx', child: Text('Excel')),
        const PopupMenuItem(value: 'pdf', child: Text('PDF')),
      ],
      onSelected: (format) async {
        try {
          if (stock) {
            await BarBill.report(sw ? 'Salio la Stoo' : 'Stock Balances',
              sw ? ['Bidhaa', 'Stoo Kuu', 'Kaunta'] : ['Product', 'Main store', 'Counter'], [
              for (final product in snapshot.products)
                [product.name, product.mainStoreFormatted, product.counterStockFormatted],
            ], format);
          } else {
            final venue = snapshot.businessUnitId;
            if (venue == null) return;
            final result = await ApiService.barControls(venue, action: 'cashier-report', body: {});
            if (result['rows'] is! List) throw StateError(result['error']?.toString() ?? 'Report unavailable');
            final payments = result['rows'] as List;
            final totals = <String, num>{};
            for (final payment in payments) {
              final method = payment['paymentMethod'].toString();
              totals.update(method, (total) => total + (payment['amount'] as num),
                ifAbsent: () => payment['amount'] as num);
            }
            await BarBill.report(sw ? 'Malipo ya Leo' : 'Today’s Payments',
              sw ? ['Oda', 'Njia', 'TZS'] : ['Order', 'Method', 'TZS'], [
              for (final row in payments)
                ['${row['number']}', '${row['paymentMethod']}', '${row['amount']}'],
              for (final total in totals.entries)
                [sw ? 'Jumla' : 'Subtotal', total.key, total.value.toStringAsFixed(2)],
              [sw ? 'Jumla yote' : 'Total', '',
                totals.values.fold<num>(0, (sum, amount) => sum + amount).toStringAsFixed(2)],
            ], format);
          }
        } catch (error) {
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.toString())));
          }
        }
      },
    );
  }
}
