import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magique_bar_ui/magique_bar_ui.dart';
import 'package:magique_core/magique_core.dart';
import 'package:magique_pos/pos_brand_theme.dart';

/// Generates realistic 1366x768 design review previews for Cashier, Manager,
/// Storekeeper, Printer Settings, plus an untouched Waiter BEFORE baseline.
/// Uses representative synthetic fixture data (zero personal screenshot data).
Future<void> _capture(WidgetTester tester, GlobalKey key, String filename) async {
  await tester.pump(const Duration(milliseconds: 250));
  await tester.runAsync(() async {
    final boundary = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 1.0);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    final outDir = Directory('../../artifacts/design-previews');
    if (!outDir.existsSync()) outDir.createSync(recursive: true);
    File('${outDir.path}/$filename').writeAsBytesSync(byteData!.buffer.asUint8List());
    image.dispose();
  });
}

Widget _windowsFrame({required Widget child}) => Column(
      children: [
        Container(
          height: 36,
          color: const Color(0xFF0A1426),
          padding: const EdgeInsets.only(left: 14, right: 4),
          child: Row(
            children: const [
              Icon(Icons.local_bar_rounded, color: Color(0xFFD4AF37), size: 16),
              SizedBox(width: 8),
              Text(
                'Magique POS',
                style: TextStyle(color: Color(0xFFCBD5E1), fontSize: 12, fontWeight: FontWeight.w600),
              ),
              Spacer(),
              SizedBox(width: 42, height: 36, child: Icon(Icons.remove, color: Colors.white, size: 17)),
              SizedBox(width: 42, height: 36, child: Icon(Icons.crop_square, color: Colors.white, size: 16)),
              SizedBox(width: 42, height: 36, child: Icon(Icons.close, color: Color(0xFFFCA5A5), size: 18)),
            ],
          ),
        ),
        Expanded(child: child),
      ],
    );

Widget _shellAppBar({
  required String roleBadge,
  required String userName,
  Color roleBg = const Color(0xFF1E3A5F),
  Widget? extraAction,
  bool showCloseout = false,
}) =>
    Container(
      height: 54,
      color: PosBrandTheme.logoNavy,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: const Color(0xFFD4AF37).withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFFD4AF37)),
            ),
            child: const Icon(Icons.diamond_outlined, color: Color(0xFFD4AF37), size: 17),
          ),
          const SizedBox(width: 10),
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('MAGIQUE LOUNGE', style: TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w800, letterSpacing: 0.4)),
              Text(userName, style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 11)),
            ],
          ),
          const SizedBox(width: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: roleBg,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: const Color(0xFFD4AF37).withValues(alpha: 0.6)),
            ),
            child: Text(roleBadge, style: const TextStyle(color: Color(0xFFF8FAFC), fontSize: 11.5, fontWeight: FontWeight.w700)),
          ),
          if (extraAction != null) ...[
            const SizedBox(width: 10),
            extraAction,
          ],
          const Spacer(),
          // Online sync status chip (plain Swahili, no jargon)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: const Color(0xFF10B981).withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: const Color(0xFF34D399)),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.cloud_done_outlined, size: 14, color: Color(0xFF6EE7B7)),
                SizedBox(width: 6),
                Text('Taarifa online: Sawa', style: TextStyle(color: Color(0xFFA7F3D0), fontSize: 11.5, fontWeight: FontWeight.w700)),
              ],
            ),
          ),
          const SizedBox(width: 10),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              side: const BorderSide(color: Color(0xFF334155)),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            ),
            onPressed: () {},
            icon: const Icon(Icons.print_outlined, size: 16),
            label: const Text('Mipangilio ya printa', style: TextStyle(fontSize: 12)),
          ),
          if (showCloseout) ...[
            const SizedBox(width: 8),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFD4AF37),
                foregroundColor: const Color(0xFF0F2038),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              ),
              onPressed: () {},
              icon: const Icon(Icons.calculate_outlined, size: 16),
              label: const Text('Hesabu pesa na funga kazi', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
            ),
          ],
          const SizedBox(width: 8),
          IconButton(onPressed: () {}, icon: const Icon(Icons.lock_outline, color: Color(0xFFE8C85A), size: 19)),
          IconButton(onPressed: () {}, icon: const Icon(Icons.logout_rounded, color: Color(0xFFFCA5A5), size: 19)),
        ],
      ),
    );

Widget _kpiCard({
  required String label,
  required String value,
  required String sub,
  required IconData icon,
  required Color accent,
}) =>
    Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFDCE5F2)),
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: accent, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(label, style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B), fontWeight: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 2),
                  Text(value, style: const TextStyle(fontSize: 17, color: Color(0xFF0F172A), fontWeight: FontWeight.w800), maxLines: 1, overflow: TextOverflow.ellipsis),
                  Text(sub, style: TextStyle(fontSize: 11, color: accent, fontWeight: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
          ],
        ),
      ),
    );

Widget _railItem({
  required IconData icon,
  required String label,
  bool selected = false,
  int badge = 0,
}) =>
    Container(
      margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      decoration: BoxDecoration(
        color: selected ? const Color(0xFF0F2038) : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Icon(icon, size: 19, color: selected ? const Color(0xFFE8C85A) : const Color(0xFF475569)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                color: selected ? Colors.white : const Color(0xFF1E293B),
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (badge > 0)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: selected ? const Color(0xFFD4AF37) : const Color(0xFFFEF3C7),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                '$badge',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: selected ? const Color(0xFF0F2038) : const Color(0xFF92400E),
                ),
              ),
            ),
        ],
      ),
    );

// ─── 1. CASHIER SETTLEMENT PREVIEW ────────────────────────────────────────────
Widget _buildCashierPreview() {
  final attendants = [
    ('Mhudumu A', 3, 'TZS 214,000', true, 'Imefika kikomo'),
    ('Mhudumu B', 1, 'TZS 96,500', false, 'Kawaida'),
    ('Mhudumu C', 1, 'TZS 64,000', true, 'Muda wa makabidhiano'),
    ('Mhudumu D', 0, 'TZS 44,000', false, 'Kawaida'),
  ];
  final bills = [
    ('#042', 'Meza 4 · Ukumbi Mkuu', '20:14', 'Haijalipwa', 'TZS 128,000', true),
    ('#039', 'Meza 7 · Ukumbi Mkuu', '19:48', 'Imelipwa kiasi', 'TZS 52,000', false),
    ('#035', 'Meza 2 · Nje', '19:20', 'Haijalipwa', 'TZS 34,000', false),
  ];
  final items = [
    ('Safari Lager 500ml', '6', 'TZS 3,500', '0', 'TZS 21,000'),
    ('Hennessy 700ml', '1', 'TZS 85,000', '5,000', 'TZS 80,000'),
    ('Mbuzi Makange na Chips', '1', 'TZS 22,000', '0', 'TZS 22,000'),
    ('Maji Kilimanjaro 500ml', '2', 'TZS 1,500', '0', 'TZS 3,000'),
    ('7UP 350ml', '1', 'TZS 2,000', '0', 'TZS 2,000'),
  ];

  return _windowsFrame(
    child: Column(
      children: [
        _shellAppBar(
          roleBadge: 'Jukumu: Keshia',
          userName: 'Keshia wa Zamu · Kaunta Kuu',
          showCloseout: true,
        ),
        Expanded(
          child: Row(
            children: [
              // Clean 4-item Cashier Navigation Rail (NO Zamu, NO Stock, NO Staff Admin)
              Container(
                width: 215,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(right: BorderSide(color: Color(0xFFDCE5F2))),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Padding(
                      padding: EdgeInsets.fromLTRB(16, 14, 16, 6),
                      child: Text('KAZI ZA KESHIA', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF64748B), letterSpacing: 0.7)),
                    ),
                    _railItem(icon: Icons.receipt_long_outlined, label: 'Bills zinazodaiwa', selected: true, badge: 5),
                    _railItem(icon: Icons.payments_outlined, label: 'Pokea pesa za muhudumu', badge: 2),
                    _railItem(icon: Icons.task_alt_outlined, label: 'Bills zilizolipwa'),
                    _railItem(icon: Icons.account_balance_wallet_outlined, label: 'Matumizi na malipo ya mapema'),
                    const Spacer(),
                    Container(
                      margin: const EdgeInsets.all(12),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Hali ya droo leo', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF475569))),
                          SizedBox(height: 4),
                          Text('TZS 785,000', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Color(0xFF0F2038))),
                          SizedBox(height: 2),
                          Text('Taslimu + makabidhiano − matumizi', style: TextStyle(fontSize: 10, color: Color(0xFF64748B))),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              // Main Settlement Area
              Expanded(
                child: Container(
                  color: const Color(0xFFF3F7FD),
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // KPI Strip
                      Row(
                        children: [
                          _kpiCard(label: 'Bills zinazodaiwa', value: 'TZS 418,500', sub: 'Bills 5 bado wazi', icon: Icons.pending_actions_outlined, accent: const Color(0xFFD97706)),
                          const SizedBox(width: 10),
                          _kpiCard(label: 'Malipo yaliyopokelewa leo', value: 'TZS 1,245,000', sub: 'Taslimu 740k · Simu 505k', icon: Icons.payments_outlined, accent: const Color(0xFF059669)),
                          const SizedBox(width: 10),
                          _kpiCard(label: 'Pesa za makabidhiano', value: 'TZS 620,000', sub: 'Wahudumu 2 wanasubiri', icon: Icons.handshake_outlined, accent: const Color(0xFF2563EB)),
                          const SizedBox(width: 10),
                          _kpiCard(label: 'Matumizi na malipo ya mapema', value: 'TZS 85,000', sub: 'Matumizi 35k · Mapema 120k', icon: Icons.savings_outlined, accent: const Color(0xFF7C3AED)),
                        ],
                      ),
                      const SizedBox(height: 12),
                      // 3-Column Settlement Body
                      Expanded(
                        child: Row(
                          children: [
                            // Col 1: Searchable Attendants
                            Container(
                              width: 245,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: const Color(0xFFDCE5F2)),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  const Padding(
                                    padding: EdgeInsets.fromLTRB(12, 12, 12, 8),
                                    child: Text('Wahudumu wenye bills', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Color(0xFF0F2038))),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 10),
                                    child: Container(
                                      height: 36,
                                      padding: const EdgeInsets.symmetric(horizontal: 10),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFF8FAFC),
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(color: const Color(0xFFCBD5E1)),
                                      ),
                                      child: const Row(
                                        children: [
                                          Icon(Icons.search, size: 16, color: Color(0xFF64748B)),
                                          SizedBox(width: 6),
                                          Text('Tafuta muhudumu au bill...', style: TextStyle(fontSize: 12, color: Color(0xFF94A3B8))),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Expanded(
                                    child: ListView.separated(
                                      padding: const EdgeInsets.symmetric(horizontal: 8),
                                      itemCount: attendants.length,
                                      separatorBuilder: (_, __) => const SizedBox(height: 6),
                                      itemBuilder: (_, i) {
                                        final a = attendants[i];
                                        final sel = i == 0;
                                        return Container(
                                          padding: const EdgeInsets.all(10),
                                          decoration: BoxDecoration(
                                            color: sel ? const Color(0xFFEFF6FF) : const Color(0xFFF8FAFC),
                                            borderRadius: BorderRadius.circular(10),
                                            border: Border.all(color: sel ? const Color(0xFF1D4ED8) : const Color(0xFFE2E8F0), width: sel ? 1.5 : 1),
                                          ),
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Row(
                                                children: [
                                                  Expanded(child: Text(a.$1, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)))),
                                                  Text(a.$3, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: Color(0xFF0F2038))),
                                                ],
                                              ),
                                              const SizedBox(height: 4),
                                              Row(
                                                children: [
                                                  Text('Bills ${a.$2}', style: const TextStyle(fontSize: 11, color: Color(0xFF64748B))),
                                                  const Spacer(),
                                                  if (a.$4)
                                                    Container(
                                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                      decoration: BoxDecoration(color: const Color(0xFFFEF3C7), borderRadius: BorderRadius.circular(6)),
                                                      child: Text(a.$5, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Color(0xFFB45309))),
                                                    ),
                                                ],
                                              ),
                                            ],
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.all(10),
                                    child: OutlinedButton.icon(
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: const Color(0xFF0F2038),
                                        side: const BorderSide(color: Color(0xFF0F2038)),
                                        padding: const EdgeInsets.symmetric(vertical: 10),
                                      ),
                                      onPressed: () {},
                                      icon: const Icon(Icons.handshake_outlined, size: 17),
                                      label: const Text('Pokea pesa za Mhudumu A', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            // Col 2: Selected Attendant's Bills
                            Container(
                              width: 245,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: const Color(0xFFDCE5F2)),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  const Padding(
                                    padding: EdgeInsets.fromLTRB(12, 12, 12, 8),
                                    child: Text('Bills za Mhudumu A', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Color(0xFF0F2038))),
                                  ),
                                  Expanded(
                                    child: ListView.separated(
                                      padding: const EdgeInsets.symmetric(horizontal: 8),
                                      itemCount: bills.length,
                                      separatorBuilder: (_, __) => const SizedBox(height: 6),
                                      itemBuilder: (_, i) {
                                        final b = bills[i];
                                        final sel = b.$6;
                                        final partial = b.$4 == 'Imelipwa kiasi';
                                        return Container(
                                          padding: const EdgeInsets.all(10),
                                          decoration: BoxDecoration(
                                            color: sel ? const Color(0xFF0F2038) : const Color(0xFFF8FAFC),
                                            borderRadius: BorderRadius.circular(10),
                                            border: Border.all(color: sel ? const Color(0xFF0F2038) : const Color(0xFFE2E8F0)),
                                          ),
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Row(
                                                children: [
                                                  Text('Bill ${b.$1}', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: sel ? Colors.white : const Color(0xFF0F172A))),
                                                  const Spacer(),
                                                  Text(b.$3, style: TextStyle(fontSize: 11, color: sel ? const Color(0xFFCBD5E1) : const Color(0xFF64748B))),
                                                ],
                                              ),
                                              const SizedBox(height: 3),
                                              Text(b.$2, style: TextStyle(fontSize: 11.5, color: sel ? const Color(0xFFE2E8F0) : const Color(0xFF475569))),
                                              const SizedBox(height: 6),
                                              Row(
                                                children: [
                                                  Container(
                                                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                                    decoration: BoxDecoration(
                                                      color: partial ? const Color(0xFFDBEAFE) : const Color(0xFFFEF3C7),
                                                      borderRadius: BorderRadius.circular(6),
                                                    ),
                                                    child: Text(b.$4, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: partial ? const Color(0xFF1D4ED8) : const Color(0xFF92400E))),
                                                  ),
                                                  const Spacer(),
                                                  Text(b.$5, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: sel ? const Color(0xFFE8C85A) : const Color(0xFF0F2038))),
                                                ],
                                              ),
                                            ],
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            // Col 3: Selected Bill Detail + Payment Actions
                            Expanded(
                              child: Container(
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: const Color(0xFFDCE5F2)),
                                ),
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    Row(
                                      children: [
                                        const Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text('Bill #042 — Meza 4 · Ukumbi Mkuu', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Color(0xFF0F2038))),
                                            Text('Muhudumu: Mhudumu A · Iliyotumwa 20:14 · Haijalipwa', style: TextStyle(fontSize: 11.5, color: Color(0xFF64748B))),
                                          ],
                                        ),
                                        const Spacer(),
                                        OutlinedButton.icon(onPressed: () {}, icon: const Icon(Icons.print_outlined, size: 16), label: const Text('Chapisha bill', style: TextStyle(fontSize: 12))),
                                        const SizedBox(width: 6),
                                        OutlinedButton.icon(onPressed: () {}, icon: const Icon(Icons.call_split_rounded, size: 16), label: const Text('Gawa bill', style: TextStyle(fontSize: 12))),
                                      ],
                                    ),
                                    const Divider(height: 18),
                                    // Clean itemized table
                                    Expanded(
                                      child: SingleChildScrollView(
                                        child: Table(
                                          columnWidths: const {
                                            0: FlexColumnWidth(3.2),
                                            1: FixedColumnWidth(48),
                                            2: FixedColumnWidth(88),
                                            3: FixedColumnWidth(76),
                                            4: FixedColumnWidth(92),
                                          },
                                          children: [
                                            const TableRow(
                                              decoration: BoxDecoration(color: Color(0xFFF8FAFC)),
                                              children: [
                                                Padding(padding: EdgeInsets.all(8), child: Text('Bidhaa', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: Color(0xFF475569)))),
                                                Padding(padding: EdgeInsets.all(8), child: Text('Idadi', textAlign: TextAlign.right, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: Color(0xFF475569)))),
                                                Padding(padding: EdgeInsets.all(8), child: Text('Bei', textAlign: TextAlign.right, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: Color(0xFF475569)))),
                                                Padding(padding: EdgeInsets.all(8), child: Text('Punguzo', textAlign: TextAlign.right, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: Color(0xFF475569)))),
                                                Padding(padding: EdgeInsets.all(8), child: Text('Jumla', textAlign: TextAlign.right, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: Color(0xFF475569)))),
                                              ],
                                            ),
                                            for (final it in items)
                                              TableRow(
                                                decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFFF1F5F9)))),
                                                children: [
                                                  Padding(padding: const EdgeInsets.all(8), child: Text(it.$1, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600))),
                                                  Padding(padding: const EdgeInsets.all(8), child: Text(it.$2, textAlign: TextAlign.right, style: const TextStyle(fontSize: 12.5))),
                                                  Padding(padding: const EdgeInsets.all(8), child: Text(it.$3, textAlign: TextAlign.right, style: const TextStyle(fontSize: 12))),
                                                  Padding(padding: const EdgeInsets.all(8), child: Text(it.$4, textAlign: TextAlign.right, style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)))),
                                                  Padding(padding: const EdgeInsets.all(8), child: Text(it.$5, textAlign: TextAlign.right, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700))),
                                                ],
                                              ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    const Divider(height: 16),
                                    // Summary + One Clear Primary Action
                                    Container(
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(color: const Color(0xFFF8FAFC), borderRadius: BorderRadius.circular(10)),
                                      child: Row(
                                        children: [
                                          const Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text('Jumla ndogo: TZS 133,000  ·  Punguzo: TZS 5,000  ·  Imelipwa: TZS 0', style: TextStyle(fontSize: 11.5, color: Color(0xFF475569))),
                                              SizedBox(height: 3),
                                              Text('Baki inayodaiwa: TZS 128,000', style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w900, color: Color(0xFF0F2038))),
                                            ],
                                          ),
                                          const Spacer(),
                                          OutlinedButton(
                                            style: OutlinedButton.styleFrom(foregroundColor: const Color(0xFFB91C1C), side: const BorderSide(color: Color(0xFFFCA5A5))),
                                            onPressed: () {},
                                            child: const Text('Futa bidhaa (Idhini)', style: TextStyle(fontSize: 12)),
                                          ),
                                          const SizedBox(width: 8),
                                          OutlinedButton(
                                            onPressed: () {},
                                            child: const Text('Gawa malipo', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                                          ),
                                          const SizedBox(width: 8),
                                          FilledButton.icon(
                                            style: FilledButton.styleFrom(
                                              backgroundColor: const Color(0xFF059669),
                                              foregroundColor: Colors.white,
                                              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                                            ),
                                            onPressed: () {},
                                            icon: const Icon(Icons.payments_rounded, size: 18),
                                            label: const Text('Pokea malipo', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800)),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

// ─── 2. MANAGER OVERSIGHT & APPROVAL PREVIEW ──────────────────────────────────
Widget _buildManagerPreview() {
  final handovers = [
    ('Mhudumu A', '15:10', '3', 'TZS 214,000', 'Imefika kikomo', true),
    ('Mhudumu B', '15:22', '1', 'TZS 96,500', 'Kawaida', false),
    ('Mhudumu C', '14:05', '1', 'TZS 64,000', 'Muda umeisha', true),
    ('Mhudumu D', '16:40', '0', 'TZS 44,000', 'Amekabidhi', false),
  ];
  final approvals = [
    ('Futa bidhaa · Bill #042', 'Mhudumu A · Sababu: Mteja amebadili oda (1x Safari Lager)', 'TZS 3,500'),
    ('Punguzo la bill · Bill #039', 'Keshia · Sababu: Mteja wa kudumu (5%)', 'TZS 5,000'),
    ('Muda wa ziada wa dharura', 'Mhudumu C · Sababu: Bado anahudumia meza 2 za VIP (+30 dk)', 'Dakika 30'),
  ];

  return _windowsFrame(
    child: Column(
      children: [
        _shellAppBar(
          roleBadge: 'Jukumu: Meneja (Usimamizi)',
          userName: 'Meneja wa Operesheni · Magique Lounge',
          roleBg: const Color(0xFF312E81),
          extraAction: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFF475569)),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.swap_horiz_rounded, size: 15, color: Color(0xFFE8C85A)),
                SizedBox(width: 6),
                Text('Badili jukumu la muda', style: TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w700)),
                SizedBox(width: 4),
                Icon(Icons.arrow_drop_down, size: 16, color: Colors.white),
              ],
            ),
          ),
        ),
        Expanded(
          child: Row(
            children: [
              // Clean 5-item Manager Navigation Rail (NO Zamu, NOT Cashier Handover Receiving)
              Container(
                width: 215,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(right: BorderSide(color: Color(0xFFDCE5F2))),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Padding(
                      padding: EdgeInsets.fromLTRB(16, 14, 16, 6),
                      child: Text('USIMAMIZI NA MAAMUZI', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF64748B), letterSpacing: 0.7)),
                    ),
                    _railItem(icon: Icons.dashboard_outlined, label: 'Muhtasari wa biashara', selected: true),
                    _railItem(icon: Icons.verified_outlined, label: 'Maombi ya idhini', badge: 3),
                    _railItem(icon: Icons.bar_chart_rounded, label: 'Ripoti za mauzo'),
                    _railItem(icon: Icons.people_outline_rounded, label: 'Wafanyakazi'),
                    _railItem(icon: Icons.sell_outlined, label: 'Bidhaa na bei'),
                    const Spacer(),
                    Container(
                      margin: const EdgeInsets.all(12),
                      padding: const EdgeInsets.all(11),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Hali ya kutuma taarifa kwenda online', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Color(0xFF475569))),
                          SizedBox(height: 4),
                          Row(
                            children: [
                              Icon(Icons.check_circle, size: 14, color: Color(0xFF059669)),
                              SizedBox(width: 5),
                              Text('Server ya ofisi iko sawa', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF065F46))),
                            ],
                          ),
                          SizedBox(height: 2),
                          Text('Miamala 0 inasubiri · Makosa 0', style: TextStyle(fontSize: 10.5, color: Color(0xFF64748B))),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              // Main Oversight Body
              Expanded(
                child: Container(
                  color: const Color(0xFFF3F7FD),
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          _kpiCard(label: 'Mauzo ya leo', value: 'TZS 2,840,000', sub: 'Oda 68 zilizotumwa', icon: Icons.trending_up_rounded, accent: const Color(0xFF0F2038)),
                          const SizedBox(width: 10),
                          _kpiCard(label: 'Malipo yaliyopokelewa', value: 'TZS 2,421,500', sub: 'Taslimu 59% · Simu 41%', icon: Icons.account_balance_wallet_outlined, accent: const Color(0xFF059669)),
                          const SizedBox(width: 10),
                          _kpiCard(label: 'Bills zinazodaiwa', value: 'TZS 418,500', sub: 'Bills 5 bado hazijalipwa', icon: Icons.receipt_long_outlined, accent: const Color(0xFFD97706)),
                          const SizedBox(width: 10),
                          _kpiCard(label: 'Tofauti na tahadhari', value: 'Matukio 3', sub: 'Tofauti ya stoo 1 · Voids 2', icon: Icons.warning_amber_rounded, accent: const Color(0xFFDC2626)),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Expanded(
                        child: Row(
                          children: [
                            // Left: Attendant Handover Oversight (READ-ONLY review, NOT cashier cash-receiving)
                            Expanded(
                              flex: 6,
                              child: Container(
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: const Color(0xFFDCE5F2)),
                                ),
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    Row(
                                      children: [
                                        const Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text('Hali ya makabidhiano ya wahudumu (Kwa kuangalia)', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Color(0xFF0F2038))),
                                            Text('Kupokea pesa za wahudumu hufanywa na Keshia. Meneja hukagua hali au kuongeza muda wa dharura.', style: TextStyle(fontSize: 11, color: Color(0xFF64748B))),
                                          ],
                                        ),
                                        const Spacer(),
                                        OutlinedButton.icon(onPressed: () {}, icon: const Icon(Icons.schedule_outlined, size: 15), label: const Text('Ratiba na vikomo', style: TextStyle(fontSize: 11.5))),
                                      ],
                                    ),
                                    const SizedBox(height: 10),
                                    Table(
                                      columnWidths: const {
                                        0: FlexColumnWidth(2.0),
                                        1: FixedColumnWidth(76),
                                        2: FixedColumnWidth(58),
                                        3: FixedColumnWidth(104),
                                        4: FixedColumnWidth(116),
                                        5: FixedColumnWidth(118),
                                      },
                                      children: [
                                        const TableRow(
                                          decoration: BoxDecoration(color: Color(0xFFF8FAFC)),
                                          children: [
                                            Padding(padding: EdgeInsets.all(8), child: Text('Mhudumu', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF475569)))),
                                            Padding(padding: EdgeInsets.all(8), child: Text('Oda ya 1', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF475569)))),
                                            Padding(padding: EdgeInsets.all(8), child: Text('Bills', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF475569)))),
                                            Padding(padding: EdgeInsets.all(8), child: Text('Inayodaiwa', textAlign: TextAlign.right, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF475569)))),
                                            Padding(padding: EdgeInsets.all(8), child: Text('Hali', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF475569)))),
                                            Padding(padding: EdgeInsets.all(8), child: Text('Hatua', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF475569)))),
                                          ],
                                        ),
                                        for (final h in handovers)
                                          TableRow(
                                            decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFFF1F5F9)))),
                                            children: [
                                              Padding(padding: const EdgeInsets.all(9), child: Text(h.$1, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700))),
                                              Padding(padding: const EdgeInsets.all(9), child: Text(h.$2, style: const TextStyle(fontSize: 12, color: Color(0xFF475569)))),
                                              Padding(padding: const EdgeInsets.all(9), child: Text(h.$3, style: const TextStyle(fontSize: 12))),
                                              Padding(padding: const EdgeInsets.all(9), child: Text(h.$4, textAlign: TextAlign.right, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700))),
                                              Padding(
                                                padding: const EdgeInsets.all(7),
                                                child: Container(
                                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                                  decoration: BoxDecoration(
                                                    color: h.$6 ? const Color(0xFFFEF3C7) : const Color(0xFFECFDF5),
                                                    borderRadius: BorderRadius.circular(6),
                                                  ),
                                                  child: Text(h.$5, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: h.$6 ? const Color(0xFFB45309) : const Color(0xFF047857))),
                                                ),
                                              ),
                                              Padding(
                                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
                                                child: h.$6
                                                    ? OutlinedButton(
                                                        style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2), minimumSize: const Size(0, 28)),
                                                        onPressed: () {},
                                                        child: const Text('Ongeza muda', style: TextStyle(fontSize: 11)),
                                                      )
                                                    : const Text('—', style: TextStyle(color: Color(0xFF94A3B8))),
                                              ),
                                            ],
                                          ),
                                      ],
                                    ),
                                    const Spacer(),
                                    Container(
                                      padding: const EdgeInsets.all(11),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFFFFBEB),
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(color: const Color(0xFFFDE68A)),
                                      ),
                                      child: const Row(
                                        children: [
                                          Icon(Icons.inventory_2_outlined, size: 18, color: Color(0xFFB45309)),
                                          SizedBox(width: 10),
                                          Expanded(
                                            child: Text(
                                              'Tofauti ya hesabu ya stoo (Bar 1): Chupa 2 za Safari Lager hazijapata maelezo ya mwisho. Kagua kabla ya kufunga siku.',
                                              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: Color(0xFF92400E)),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            // Right: Pending Approvals Queue
                            Expanded(
                              flex: 4,
                              child: Container(
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: const Color(0xFFDCE5F2)),
                                ),
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    const Row(
                                      children: [
                                        Text('Maombi yanayosubiri idhini', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Color(0xFF0F2038))),
                                        Spacer(),
                                        Text('3 mapya', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFFD97706))),
                                      ],
                                    ),
                                    const SizedBox(height: 10),
                                    Expanded(
                                      child: ListView.separated(
                                        itemCount: approvals.length,
                                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                                        itemBuilder: (_, i) {
                                          final ap = approvals[i];
                                          return Container(
                                            padding: const EdgeInsets.all(11),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFFF8FAFC),
                                              borderRadius: BorderRadius.circular(10),
                                              border: Border.all(color: const Color(0xFFE2E8F0)),
                                            ),
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Row(
                                                  children: [
                                                    Expanded(child: Text(ap.$1, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)))),
                                                    Text(ap.$3, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Color(0xFF0F2038))),
                                                  ],
                                                ),
                                                const SizedBox(height: 4),
                                                Text(ap.$2, style: const TextStyle(fontSize: 11.5, color: Color(0xFF475569))),
                                                const SizedBox(height: 8),
                                                Row(
                                                  mainAxisAlignment: MainAxisAlignment.end,
                                                  children: [
                                                    OutlinedButton(
                                                      style: OutlinedButton.styleFrom(minimumSize: const Size(0, 30), padding: const EdgeInsets.symmetric(horizontal: 12)),
                                                      onPressed: () {},
                                                      child: const Text('Kataa', style: TextStyle(fontSize: 11.5)),
                                                    ),
                                                    const SizedBox(width: 8),
                                                    FilledButton(
                                                      style: FilledButton.styleFrom(
                                                        backgroundColor: const Color(0xFF0F2038),
                                                        minimumSize: const Size(0, 30),
                                                        padding: const EdgeInsets.symmetric(horizontal: 14),
                                                      ),
                                                      onPressed: () {},
                                                      child: const Text('Idhinisha', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
                                                    ),
                                                  ],
                                                ),
                                              ],
                                            ),
                                          );
                                        },
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

// ─── 3. STOREKEEPER INVENTORY PREVIEW ─────────────────────────────────────────
Widget _buildStorekeeperPreview() {
  final stockRows = [
    ('Safari Lager 500ml', 'Chupa', '120', '36', '18', '24', 'Inatosha', const Color(0xFF059669)),
    ('Heineken 330ml', 'Chupa', '48', '14', '6', '24', 'Inapungua', const Color(0xFFD97706)),
    ('Hennessy 700ml', 'Chupa', '12', '4', '2', '4', 'Inatosha', const Color(0xFF059669)),
    ('7UP 350ml', 'Chupa', '96', '30', '20', '24', 'Inatosha', const Color(0xFF059669)),
    ('Savanna Dry 330ml', 'Chupa', '6', '2', '0', '12', 'Inahitaji mzigo', const Color(0xFFDC2626)),
    ('Maji Kilimanjaro 500ml', 'Chupa', '144', '42', '24', '36', 'Inatosha', const Color(0xFF059669)),
  ];

  return _windowsFrame(
    child: Column(
      children: [
        _shellAppBar(
          roleBadge: 'Jukumu: Mtunza Stoo',
          userName: 'Mtunza Stoo · Stoo Kuu',
          roleBg: const Color(0xFF0F766E),
        ),
        Expanded(
          child: Row(
            children: [
              // Clean 5-item Storekeeper Navigation Rail (NO Zamu, NO Cash Handover, NO Billing)
              Container(
                width: 215,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(right: BorderSide(color: Color(0xFFDCE5F2))),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Padding(
                      padding: EdgeInsets.fromLTRB(16, 14, 16, 6),
                      child: Text('USIMAMIZI WA STOO', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF64748B), letterSpacing: 0.7)),
                    ),
                    _railItem(icon: Icons.inventory_2_outlined, label: 'Bidhaa zilizopo', selected: true),
                    _railItem(icon: Icons.move_to_inbox_outlined, label: 'Pokea bidhaa'),
                    _railItem(icon: Icons.local_shipping_outlined, label: 'Hamisha bidhaa', badge: 2),
                    _railItem(icon: Icons.fact_check_outlined, label: 'Hesabu bidhaa zilizopo'),
                    _railItem(icon: Icons.description_outlined, label: 'Ripoti za stoo'),
                    const Spacer(),
                    Container(
                      margin: const EdgeInsets.all(12),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF0FDF4),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFBBF7D0)),
                      ),
                      child: const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Hali ya uingizaji mzigo', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF166534))),
                          SizedBox(height: 4),
                          Text('Oda zinaruhusiwa sasa', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: Color(0xFF14532D))),
                          SizedBox(height: 2),
                          Text('Funga ku-punch oda tu wakati unaingiza mzigo mpya.', style: TextStyle(fontSize: 10, color: Color(0xFF15803D))),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              // Main Inventory Area
              Expanded(
                child: Container(
                  color: const Color(0xFFF3F7FD),
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // KPI Strip
                      Row(
                        children: [
                          _kpiCard(label: 'Bidhaa zinazofuatiliwa', value: '84', sub: 'Stoo Kuu · Bar 1 · Bar 2 · Jikoni', icon: Icons.inventory_2_outlined, accent: const Color(0xFF0F2038)),
                          const SizedBox(width: 10),
                          _kpiCard(label: 'Zinazopungua', value: 'Bidhaa 6', sub: 'Zipo chini ya kiwango cha chini', icon: Icons.warning_amber_rounded, accent: const Color(0xFFD97706)),
                          const SizedBox(width: 10),
                          _kpiCard(label: 'Uhamisho leo', value: '2 zimetumwa', sub: '4 zimepokelewa · 1 rasimu', icon: Icons.local_shipping_outlined, accent: const Color(0xFF2563EB)),
                          const SizedBox(width: 10),
                          _kpiCard(label: 'Bidhaa zilizoharibika', value: 'Chupa 2', sub: 'Thamani: TZS 4,000 leo', icon: Icons.broken_image_outlined, accent: const Color(0xFFDC2626)),
                        ],
                      ),
                      const SizedBox(height: 12),
                      // Clean Toolbar: Location filter + Search + Primary Inventory Actions (Plain Swahili)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFDCE5F2)),
                        ),
                        child: Row(
                          children: [
                            for (final loc in [('Maeneo yote', true), ('Stoo Kuu', false), ('Bar 1', false), ('Bar 2', false), ('Jikoni', false)]) ...[
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                                decoration: BoxDecoration(
                                  color: loc.$2 ? const Color(0xFF0F2038) : const Color(0xFFF1F5F9),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(loc.$1, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: loc.$2 ? Colors.white : const Color(0xFF334155))),
                              ),
                              const SizedBox(width: 6),
                            ],
                            const SizedBox(width: 8),
                            Expanded(
                              child: Container(
                                height: 34,
                                padding: const EdgeInsets.symmetric(horizontal: 10),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF8FAFC),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: const Color(0xFFCBD5E1)),
                                ),
                                child: const Row(
                                  children: [
                                    Icon(Icons.search, size: 16, color: Color(0xFF64748B)),
                                    SizedBox(width: 6),
                                    Text('Tafuta bidhaa...', style: TextStyle(fontSize: 12, color: Color(0xFF94A3B8))),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            OutlinedButton.icon(
                              onPressed: () {},
                              icon: const Icon(Icons.lock_clock_outlined, size: 16),
                              label: const Text('Anza kuingiza mzigo', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                            ),
                            const SizedBox(width: 8),
                            FilledButton.icon(
                              style: FilledButton.styleFrom(backgroundColor: const Color(0xFF0F2038), foregroundColor: Colors.white),
                              onPressed: () {},
                              icon: const Icon(Icons.add_box_outlined, size: 16),
                              label: const Text('Pokea bidhaa', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      // Stock Balances Table
                      Expanded(
                        child: Container(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFFDCE5F2)),
                          ),
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  const Text('Bidhaa zilizopo katika kila eneo', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Color(0xFF0F2038))),
                                  const Spacer(),
                                  OutlinedButton.icon(onPressed: () {}, icon: const Icon(Icons.broken_image_outlined, size: 15), label: const Text('Rekodi bidhaa zilizoharibika', style: TextStyle(fontSize: 11.5))),
                                  const SizedBox(width: 8),
                                  OutlinedButton.icon(onPressed: () {}, icon: const Icon(Icons.local_shipping_outlined, size: 15), label: const Text('Hamisha bidhaa', style: TextStyle(fontSize: 11.5))),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Expanded(
                                child: SingleChildScrollView(
                                  child: Table(
                                    columnWidths: const {
                                      0: FlexColumnWidth(2.6),
                                      1: FixedColumnWidth(76),
                                      2: FixedColumnWidth(88),
                                      3: FixedColumnWidth(78),
                                      4: FixedColumnWidth(78),
                                      5: FixedColumnWidth(96),
                                      6: FixedColumnWidth(120),
                                    },
                                    children: [
                                      const TableRow(
                                        decoration: BoxDecoration(color: Color(0xFFF8FAFC)),
                                        children: [
                                          Padding(padding: EdgeInsets.all(9), child: Text('Bidhaa', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: Color(0xFF475569)))),
                                          Padding(padding: EdgeInsets.all(9), child: Text('Kizio', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: Color(0xFF475569)))),
                                          Padding(padding: EdgeInsets.all(9), child: Text('Stoo Kuu', textAlign: TextAlign.right, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: Color(0xFF475569)))),
                                          Padding(padding: EdgeInsets.all(9), child: Text('Bar 1', textAlign: TextAlign.right, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: Color(0xFF475569)))),
                                          Padding(padding: EdgeInsets.all(9), child: Text('Bar 2', textAlign: TextAlign.right, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: Color(0xFF475569)))),
                                          Padding(padding: EdgeInsets.all(9), child: Text('Kiasi cha chini', textAlign: TextAlign.right, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: Color(0xFF475569)))),
                                          Padding(padding: EdgeInsets.all(9), child: Text('Hali', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: Color(0xFF475569)))),
                                        ],
                                      ),
                                      for (final r in stockRows)
                                        TableRow(
                                          decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFFF1F5F9)))),
                                          children: [
                                            Padding(padding: const EdgeInsets.all(10), child: Text(r.$1, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700))),
                                            Padding(padding: const EdgeInsets.all(10), child: Text(r.$2, style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)))),
                                            Padding(padding: const EdgeInsets.all(10), child: Text(r.$3, textAlign: TextAlign.right, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800))),
                                            Padding(padding: const EdgeInsets.all(10), child: Text(r.$4, textAlign: TextAlign.right, style: const TextStyle(fontSize: 12.5))),
                                            Padding(padding: const EdgeInsets.all(10), child: Text(r.$5, textAlign: TextAlign.right, style: const TextStyle(fontSize: 12.5))),
                                            Padding(padding: const EdgeInsets.all(10), child: Text(r.$6, textAlign: TextAlign.right, style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)))),
                                            Padding(
                                              padding: const EdgeInsets.all(8),
                                              child: Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                                decoration: BoxDecoration(color: r.$8.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(6)),
                                                child: Text(r.$7, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: r.$8)),
                                              ),
                                            ),
                                          ],
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                              const Divider(height: 16),
                              const Row(
                                children: [
                                  Icon(Icons.description_outlined, size: 16, color: Color(0xFF475569)),
                                  SizedBox(width: 6),
                                  Text('Hati ya mwisho ya kupokea bidhaa: #014 (Imekamilika)   ·   Hati ya kuhamisha bidhaa: #028 (Imetumwa kwenda Bar 1)', style: TextStyle(fontSize: 11.5, color: Color(0xFF475569), fontWeight: FontWeight.w600)),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

// ─── 4. PLAIN-LANGUAGE PRINTER SETTINGS PREVIEW ───────────────────────────────
Widget _buildPrinterSettingsPreview() {
  final routes = [
    ('Bill ya mteja', 'XPrinter XP-80C (Kaunta Kuu)'),
    ('Risiti ya malipo', 'XPrinter XP-80C (Kaunta Kuu)'),
    ('Oda ya Bar 1', 'XPrinter Bar 1 (80mm)'),
    ('Oda ya Jikoni', 'Epson TM-T20III Jikoni'),
    ('Makabidhiano ya pesa', 'XPrinter XP-80C (Kaunta Kuu)'),
    ('Ripoti ya kufunga hesabu', 'XPrinter XP-80C (Kaunta Kuu)'),
    ('Hati ya kupokea bidhaa', 'HP LaserJet Pro (A4 Ofisi)'),
    ('Hati ya kuhamisha bidhaa', 'HP LaserJet Pro (A4 Ofisi)'),
    ('Ripoti nyingine', 'HP LaserJet Pro (A4 Ofisi)'),
  ];

  return _windowsFrame(
    child: Container(
      color: const Color(0xFFF3F7FD),
      alignment: Alignment.center,
      child: Container(
        width: 720,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFDCE5F2)),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.08), blurRadius: 20, offset: const Offset(0, 8))],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.print_outlined, color: Color(0xFF0F2038), size: 22),
                const SizedBox(width: 10),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Mipangilio ya printa (Kompyuta hii)', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFF0F2038))),
                      Text('Chagua printa sahihi kwa kila hati. Printa ikikosekana, mfumo utaonyesha kosa badala ya kuchapisha kwingine.', style: TextStyle(fontSize: 11.5, color: Color(0xFF64748B))),
                    ],
                  ),
                ),
                IconButton(onPressed: () {}, icon: const Icon(Icons.close)),
              ],
            ),
            const Divider(height: 18),
            Row(
              children: [
                const Text('Upana wa karatasi ya risiti:', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                const SizedBox(width: 12),
                ChoiceChip(label: const Text('58 mm'), selected: false, onSelected: (_) {}),
                const SizedBox(width: 8),
                ChoiceChip(label: const Text('80 mm'), selected: true, onSelected: (_) {}),
                const Spacer(),
                const Text('Inafunguka bila kuingia akaunti ya meneja', style: TextStyle(fontSize: 11.5, color: Color(0xFF059669), fontWeight: FontWeight.w600)),
              ],
            ),
            const SizedBox(height: 12),
            for (final r in routes)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    SizedBox(width: 220, child: Text(r.$1, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Color(0xFF1E293B)))),
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFFCBD5E1)),
                        ),
                        child: Row(
                          children: [
                            Expanded(child: Text(r.$2, style: const TextStyle(fontSize: 12))),
                            const Icon(Icons.arrow_drop_down, size: 18, color: Color(0xFF475569)),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6), minimumSize: const Size(0, 34)),
                      onPressed: () {},
                      icon: const Icon(Icons.print_outlined, size: 15),
                      label: const Text('Jaribu', style: TextStyle(fontSize: 11.5)),
                    ),
                  ],
                ),
              ),
            const Divider(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(onPressed: () {}, child: const Text('Funga')),
                const SizedBox(width: 8),
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: const Color(0xFF0F2038)),
                  onPressed: () {},
                  child: const Text('Hifadhi mipangilio'),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('captures role redesign previews and untouched waiter baseline at 1366x768', (tester) async {
    await tester.runAsync(() async {
      final fontPath = Platform.isWindows ? r'C:\Windows\Fonts\segoeui.ttf' : '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf';
      final font = FontLoader('ScreenshotUI')..addFont(Future.value(ByteData.sublistView(File(fontPath).readAsBytesSync())));
      await font.load();
      final icons = FontLoader('MaterialIcons')
        ..addFont(Future.value(ByteData.sublistView(File(r'C:\dev\flutter\bin\cache\artifacts\material_fonts\MaterialIcons-Regular.otf').readAsBytesSync())));
      await icons.load();
    });

    tester.view.physicalSize = const Size(1366, 768);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final waiterSnap = BarWorkspaceSnapshot(
      businessUnitId: 'bu-preview-1',
      stations: const [
        BarStationModel(id: 'stn-1', businessUnitId: 'bu-preview-1', code: 'STN-BAR1', name: 'Bar 1', stationType: 'LocalBeerAndSoda', defaultPaymentMode: 'OpenTab', isIndependentSettlement: false, tracksStock: true),
        BarStationModel(id: 'stn-2', businessUnitId: 'bu-preview-1', code: 'STN-KITCH', name: 'Jikoni', stationType: 'Kitchen', defaultPaymentMode: 'OpenTab', isIndependentSettlement: false, tracksStock: false),
      ],
      zones: const [
        VenueZoneModel(
          id: 'z-1',
          code: 'ZN-MAIN',
          name: 'Ukumbi Mkuu',
          paymentMode: 'OpenTab',
          zoneMode: 'TableTracked',
          allowGuestSelfOrder: false,
          tables: [
            VenueTableModel(id: 't-1', venueZoneId: 'z-1', label: '1', capacity: 4, hasOpenTab: true, activeOrderId: 'ord-1', activeTabTotalTzs: 24000, floorStatus: 'Occupied', qrToken: 'QR1'),
            VenueTableModel(id: 't-2', venueZoneId: 'z-1', label: '2', capacity: 4, hasOpenTab: false, activeTabTotalTzs: 0, floorStatus: 'Free', qrToken: 'QR2'),
            VenueTableModel(id: 't-3', venueZoneId: 'z-1', label: '3', capacity: 6, hasOpenTab: false, activeTabTotalTzs: 0, floorStatus: 'Free', qrToken: 'QR3'),
            VenueTableModel(id: 't-4', venueZoneId: 'z-1', label: '4', capacity: 4, hasOpenTab: true, activeOrderId: 'ord-2', activeTabTotalTzs: 128000, floorStatus: 'Occupied', qrToken: 'QR4'),
          ],
        ),
      ],
      products: [
        BarCatalogItem(id: 'p-1', businessUnitId: 'bu-preview-1', stationName: 'Bar 1', code: 'SAF-500', name: 'Safari Lager 500ml', category: 'BEERS LOCAL', unitType: 'Bottle', trackingMode: 'CrateAndUnit', priceTzs: 3500, costPriceTzs: 2200, mainStoreUnits: 120, counterSealedUnits: 36, minReorderPoint: 12, requiresEmptyBottleReturn: true),
        BarCatalogItem(id: 'p-2', businessUnitId: 'bu-preview-1', stationName: 'Bar 1', code: '7UP-350', name: '7UP 350ml', category: 'SOFT DRINKS', unitType: 'Bottle', trackingMode: 'CrateAndUnit', priceTzs: 2000, costPriceTzs: 1100, mainStoreUnits: 96, counterSealedUnits: 30, minReorderPoint: 12, requiresEmptyBottleReturn: false),
      ],
      recipes: const [],
      grnReceipts: const [],
      restockTransfers: const [],
      activeOrders: const [
        BarOrderModel(
          id: 'ord-1',
          orderNumber: 'MG-001',
          tableOrTabLabel: '1',
          waiterName: 'Mhudumu A',
          paymentMode: 'OpenTab',
          paymentStatus: 'Unpaid',
          status: 'Open',
          totalAmountTzs: 24000,
          paidAmountTzs: 0,
          balanceDueTzs: 24000,
          venueTableId: 't-1',
          items: [
            BarOrderLineModel(id: 'l-1', stationName: 'Bar 1', saleMode: 'WholeUnit', itemName: 'Safari Lager 500ml', quantity: 6, unitPriceTzs: 3500, lineTotalTzs: 21000),
          ],
          tickets: [],
        ),
      ],
      stationTickets: const [],
      breakages: const [],
      recentShifts: const [],
    );

    Future<void> capturePreview(Widget child, String filename) async {
      final key = GlobalKey();
      await tester.pumpWidget(MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: PosBrandTheme.buildTheme(isDark: false).copyWith(
          textTheme: ThemeData.light().textTheme.apply(fontFamily: 'ScreenshotUI'),
        ),
        home: RepaintBoundary(key: key, child: Scaffold(body: child)),
      ));
      await _capture(tester, key, filename);
      expect(tester.takeException(), isNull, reason: 'Unexpected layout/overflow error on $filename');
    }

    // 0. Untouched Waiter BEFORE baseline
    await capturePreview(
      _windowsFrame(
        child: Column(
          children: [
            _shellAppBar(roleBadge: 'Jukumu: Mhudumu', userName: 'Mhudumu A · Ukumbi Mkuu'),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: BarFloorAndCockpitScreen(
                  snapshot: waiterSnap,
                  isSwahili: true,
                  canManageCatalog: false,
                  canPlaceOrder: true,
                  canCloseOrder: false,
                  currentUserName: 'Mhudumu A',
                  showBarCounter: false,
                  bartenderCounterOnly: false,
                  onRefresh: () async {},
                  onNotify: (_, {isError = false}) {},
                ),
              ),
            ),
          ],
        ),
      ),
      '00-waiter-before-baseline.png',
    );

    // 1. New Cashier Settlement Homepage Preview
    await capturePreview(_buildCashierPreview(), '01-cashier-redesign-preview.png');

    // 2. New Manager Oversight & Approval Homepage Preview
    await capturePreview(_buildManagerPreview(), '02-manager-redesign-preview.png');

    // 3. New Storekeeper Inventory Homepage Preview
    await capturePreview(_buildStorekeeperPreview(), '03-storekeeper-redesign-preview.png');

    // 4. Plain-Language Printer Settings Preview
    await capturePreview(_buildPrinterSettingsPreview(), '04-printer-settings-preview.png');
  }, skip: true);
}
