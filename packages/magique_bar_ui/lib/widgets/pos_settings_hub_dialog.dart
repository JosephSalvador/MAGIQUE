import 'package:flutter/material.dart';

/// Familiar 3x3 colored Settings hub matching MyPOS reference screenshot 06.png.
/// Opens directly using the authenticated session — never forces a second login.
class PosSettingsHubDialog extends StatelessWidget {
  final bool isSwahili;
  final bool canManageStock;
  final bool canManageStaff;
  final VoidCallback onAddExpenses;
  final VoidCallback onBilling;
  final VoidCallback onReceiveDebts;
  final VoidCallback onAdvancePayments;
  final VoidCallback onRecordStock;
  final VoidCallback onViewReports;
  final VoidCallback onPassword;
  final VoidCallback onDeliveries;
  final VoidCallback onSignOut;
  final VoidCallback onCashHandover;
  final VoidCallback onDeviceSettings;
  final VoidCallback onLiveView;
  final VoidCallback? onStaffSupport;

  const PosSettingsHubDialog({
    super.key,
    required this.isSwahili,
    required this.canManageStock,
    required this.canManageStaff,
    required this.onAddExpenses,
    required this.onBilling,
    required this.onReceiveDebts,
    required this.onAdvancePayments,
    required this.onRecordStock,
    required this.onViewReports,
    required this.onPassword,
    required this.onDeliveries,
    required this.onSignOut,
    required this.onCashHandover,
    required this.onDeviceSettings,
    required this.onLiveView,
    this.onStaffSupport,
  });

  static Future<void> show(
    BuildContext context, {
    required bool isSwahili,
    required bool canManageStock,
    required bool canManageStaff,
    required VoidCallback onAddExpenses,
    required VoidCallback onBilling,
    required VoidCallback onReceiveDebts,
    required VoidCallback onAdvancePayments,
    required VoidCallback onRecordStock,
    required VoidCallback onViewReports,
    required VoidCallback onPassword,
    required VoidCallback onDeliveries,
    required VoidCallback onSignOut,
    required VoidCallback onCashHandover,
    required VoidCallback onDeviceSettings,
    required VoidCallback onLiveView,
    VoidCallback? onStaffSupport,
  }) =>
      showDialog<void>(
        context: context,
        builder: (_) => PosSettingsHubDialog(
          isSwahili: isSwahili,
          canManageStock: canManageStock,
          canManageStaff: canManageStaff,
          onAddExpenses: onAddExpenses,
          onBilling: onBilling,
          onReceiveDebts: onReceiveDebts,
          onAdvancePayments: onAdvancePayments,
          onRecordStock: onRecordStock,
          onViewReports: onViewReports,
          onPassword: onPassword,
          onDeliveries: onDeliveries,
          onSignOut: onSignOut,
          onCashHandover: onCashHandover,
          onDeviceSettings: onDeviceSettings,
          onLiveView: onLiveView,
          onStaffSupport: onStaffSupport,
        ),
      );

  @override
  Widget build(BuildContext context) {
    final sw = isSwahili;
    void run(VoidCallback fn) {
      Navigator.pop(context);
      fn();
    }

    final tiles = <_HubTile>[
      _HubTile(
        label: sw ? 'Add Expenses\n(Matumizi)' : 'Add Expenses',
        icon: Icons.payments_outlined,
        color: const Color(0xFFF59E0B),
        onTap: () => run(onAddExpenses),
      ),
      _HubTile(
        label: sw ? 'Billing\n(Malipo / Bili)' : 'Billing',
        icon: Icons.receipt_long_rounded,
        color: const Color(0xFF4ADE80),
        onTap: () => run(onBilling),
      ),
      _HubTile(
        label: sw ? 'Pokea malipo\n(Bills)' : 'Receive bill payments',
        icon: Icons.account_balance_wallet_outlined,
        color: const Color(0xFFFECDD3),
        onTap: () => run(onReceiveDebts),
      ),
      _HubTile(
        label: sw ? 'Advance Payments\n(Prepaids)' : 'Advance Payments',
        icon: Icons.savings_outlined,
        color: const Color(0xFFA3E635),
        onTap: () => run(onAdvancePayments),
      ),
      if (canManageStock) _HubTile(
        label: sw ? 'Record Stock\n(Stoo / GRN)' : 'Record Stock',
        icon: Icons.inventory_2_outlined,
        color: const Color(0xFFDCFCE7),
        onTap: () => run(onRecordStock),
      ),
      _HubTile(
        label: sw ? 'View Reports\n(Ripoti)' : 'View Reports',
        icon: Icons.bar_chart_rounded,
        color: const Color(0xFFFACC15),
        onTap: () => run(onViewReports),
      ),
      if (canManageStaff) _HubTile(
        label: sw ? 'Password\n(Nenosiri/PIN)' : 'Password',
        icon: Icons.key_rounded,
        color: const Color(0xFF2DD4BF),
        onTap: () => run(onPassword),
      ),
      if (canManageStock) _HubTile(
        label: sw ? 'Deliveries\n(Mzigo/Transfer)' : 'Deliveries',
        icon: Icons.local_shipping_outlined,
        color: const Color(0xFFE2E8F0),
        onTap: () => run(onDeliveries),
      ),
      _HubTile(
        label: sw ? 'Sign Out\n(Funga hesabu)' : 'Sign Out',
        icon: Icons.event_available_rounded,
        color: const Color(0xFFC7D2FE),
        onTap: () => run(onSignOut),
      ),
    ];

    return Dialog(
      backgroundColor: const Color(0xFFE5E7EB),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 660),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Text(
                    sw ? 'Settings / Menyu Kuu' : 'Settings',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
                  ),
                  const Spacer(),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close, color: Color(0xFFB91C1C)),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              GridView.count(
                shrinkWrap: true,
                crossAxisCount: 3,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                childAspectRatio: 1.65,
                children: [
                  for (final t in tiles)
                    Material(
                      color: t.color,
                      borderRadius: BorderRadius.circular(6),
                      elevation: 2,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(6),
                        onTap: t.onTap,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(t.icon, size: 28, color: const Color(0xFF0F172A)),
                            const SizedBox(height: 6),
                            Text(
                              t.label,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF0F172A),
                                height: 1.15,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  FilledButton.tonalIcon(
                    onPressed: () => run(onCashHandover),
                    icon: const Icon(Icons.handshake_outlined, size: 18),
                    label: Text(sw ? 'Cash Handover' : 'Cash Handover'),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: () => run(onLiveView),
                    icon: const Icon(Icons.dashboard_outlined, size: 18),
                    label: Text(sw ? 'Live / Pending / Closed' : 'Live View'),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: () => run(onDeviceSettings),
                    icon: const Icon(Icons.print_outlined, size: 18),
                    label: Text(sw ? 'Printer / LAN / Lugha' : 'Printer / LAN / Language'),
                  ),
                  if (canManageStaff && onStaffSupport != null)
                    FilledButton.tonalIcon(
                      onPressed: () => run(onStaffSupport!),
                      icon: const Icon(Icons.manage_accounts_outlined, size: 18),
                      label: Text(sw ? 'Msaada wa Akaunti' : 'Staff Support'),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HubTile {
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  const _HubTile({required this.label, required this.icon, required this.color, required this.onTap});
}
