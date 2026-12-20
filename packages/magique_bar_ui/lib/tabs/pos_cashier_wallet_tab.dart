import 'package:flutter/material.dart';
import 'package:magique_bar_ui/bar_ui_kit.dart';

class PosCashierWalletTab extends StatefulWidget {
  const PosCashierWalletTab({Key? key}) : super(key: key);

  @override
  State<PosCashierWalletTab> createState() => _PosCashierWalletTabState();
}

class _PosCashierWalletTabState extends State<PosCashierWalletTab> {
  // ==== STATE ====
  int _activeTab = 0;
  String _selectedWaiterId = 'w-juma';

  // Settlement Form
  final _cashCtrl = TextEditingController();
  final _mobileCtrl = TextEditingController();
  final _signCtrl = TextEditingController();
  final _signPayerCtrl = TextEditingController();
  final _signNoteCtrl = TextEditingController();

  // Debtors Filter
  String _debtFilter = 'all'; // all, signed, waiter
  String _debtSearch = '';

  // Wallet Login
  _Waiter? _loggedInWaiter;
  final _walletPinCtrl = TextEditingController();
  String? _selectedWalletWaiterId;

  // ==== MOCK DATA ====
  late List<_Waiter> _waiters;
  late List<String> _knownPayers;
  late List<_Debt> _signedDebts;
  late List<_Transaction> _transactions;

  @override
  void initState() {
    super.initState();
    _initMockData();
    _cashCtrl.addListener(() => setState(() {}));
    _mobileCtrl.addListener(() => setState(() {}));
    _signCtrl.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _cashCtrl.dispose();
    _mobileCtrl.dispose();
    _signCtrl.dispose();
    _signPayerCtrl.dispose();
    _signNoteCtrl.dispose();
    _walletPinCtrl.dispose();
    super.dispose();
  }

  void _initMockData() {
    _waiters = [
      _Waiter(
        id: "w-juma",
        name: "Juma",
        pin: "1234",
        prevDebt: 15000,
        paidCash: 100000,
        paidMobile: 50000,
        paidSign: 0,
        orders: [
          _Order(id: "ODA-101", table: "Meza 3", items: "Samaki Sato Choma, Chips Yai, Safari Lager x2", time: "13:15", amount: 34000, status: "Imefungwa"),
          _Order(id: "ODA-105", table: "VIP 2", items: "Mbuzi Choma x2, K-Vant Ndogo, Serengeti Lite x4", time: "16:40", amount: 96000, status: "Imefungwa"),
          _Order(id: "ODA-112", table: "Garden 14", items: "Kuku Kienyeji Makange, Pilau Kuku x2, Soda x3", time: "19:20", amount: 68000, status: "Imefungwa"),
          _Order(id: "ODA-118", table: "Bar 4", items: "Safari Lager x4, Mishikaki x6", time: "20:55", amount: 22000, status: "Wazi"),
        ],
      ),
      _Waiter(
        id: "w-neema",
        name: "Neema",
        pin: "1234",
        prevDebt: 0,
        paidCash: 80000,
        paidMobile: 40000,
        paidSign: 35000,
        orders: [
          _Order(id: "ODA-102", table: "Meza 7", items: "Pilau Kuku x3, Juisi ya Embe x3", time: "14:05", amount: 54000, status: "Imefungwa"),
          _Order(id: "ODA-109", table: "VIP 1", items: "Samaki Sato Choma x2, Chips Yai x2, Serengeti Lite x6", time: "18:10", amount: 85000, status: "Imefungwa"),
          _Order(id: "ODA-115", table: "Meza 12", items: "Mbuzi Choma, Ugali, Safari Lager x4", time: "20:05", amount: 46000, status: "Imefungwa"),
        ],
      ),
      _Waiter(
        id: "w-amina",
        name: "Amina",
        pin: "1234",
        prevDebt: 0,
        paidCash: 0,
        paidMobile: 0,
        paidSign: 0,
        orders: [
          _Order(id: "ODA-104", table: "Garden 22", items: "Kuku Kienyeji, Chips Yai x2, Soda x2", time: "15:30", amount: 35000, status: "Imefungwa"),
          _Order(id: "ODA-114", table: "Meza 11", items: "Mbuzi Choma x2, Pilau Kuku, Safari Lager x4", time: "19:45", amount: 62000, status: "Imefungwa"),
        ],
      ),
    ];
    _selectedWalletWaiterId = _waiters.first.id;

    _knownPayers = ["Mzee Ally", "Bosi", "Kampuni ya Ujenzi", "Dkt. Mwambapa"];

    _signedDebts = [
      _Debt(id: "d-1", name: "Mzee Ally", note: "Meza VIP 1 - Samaki & Wine (Jana)", waiter: "Neema", amount: 85000, time: "Jana, 21:10", isSigned: true),
      _Debt(id: "d-2", name: "Kampuni ya Ujenzi", note: "Chakula cha mchana wageni wa ofisi", waiter: "Neema", amount: 35000, time: "Leo, 15:20", isSigned: true),
    ];

    _transactions = [
      _Transaction(time: "15:20", actor: "Neema", type: "Makabidhiano", cash: 80000, mobile: 40000, sign: 35000, note: "Sign: Kampuni ya Ujenzi"),
      _Transaction(time: "17:45", actor: "Juma", type: "Makabidhiano", cash: 100000, mobile: 50000, sign: 0, note: "Malipo ya awali"),
    ];
  }

  int get _debtBadgeCount {
    final signedCount = _signedDebts.where((d) => d.amount > 0).length;
    final waiterCount = _waiters.where((w) => w.balanceDue > 0).length;
    return signedCount + waiterCount;
  }

  @override
  Widget build(BuildContext context) {
    final palette = BarPosPalette.of(Theme.of(context).brightness == Brightness.dark);

    return Container(
      color: palette.canvas,
      child: Column(
        children: [
          _buildTopbar(palette),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: _buildActiveTab(palette),
            ),
          ),
        ],
      ),
    );
  }

  // ==== TOP BAR ====
  Widget _buildTopbar(BarPosPalette palette) {
    return Container(
      color: const Color(0xFF0F172A),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: Colors.green.shade600,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(color: Colors.green.shade900.withOpacity(0.5), blurRadius: 10, offset: const Offset(0, 4))
                  ],
                ),
                alignment: Alignment.center,
                child: const Text('🧾', style: TextStyle(fontSize: 22)),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Skrini ya Keshia & Wallet (POS)',
                    style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800, letterSpacing: -0.2),
                  ),
                  Row(
                    children: const [
                      Icon(Icons.circle, color: Colors.greenAccent, size: 8),
                      SizedBox(width: 6),
                      Text('Keshia: Asha • Leo', style: TextStyle(color: Color(0xFFCBD5E1), fontSize: 12)),
                    ],
                  ),
                ],
              )
            ],
          ),
          Container(
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
              color: const Color(0xFF1E293B),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFF334155)),
            ),
            child: Row(
              children: [
                _buildTabBtn('💵 Hesabu ya Wahudumu', 0),
                _buildTabBtn('📒 Daftari la Madeni', 1, badge: _debtBadgeCount),
                _buildTabBtn('📊 Ripoti', 2),
                _buildTabBtn('👛 Wallet ya Mhudumu', 3),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabBtn(String label, int index, {int badge = 0}) {
    final isActive = _activeTab == index;
    final activeColor = index == 3 ? Colors.blue.shade600 : Colors.green.shade600;

    return InkWell(
      onTap: () => setState(() => _activeTab = index),
      borderRadius: BorderRadius.circular(9),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: isActive ? activeColor : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
          boxShadow: isActive && index != 3
              ? [BoxShadow(color: activeColor.withOpacity(0.35), blurRadius: 6, offset: const Offset(0, 2))]
              : null,
        ),
        child: Row(
          children: [
            Text(
              label,
              style: TextStyle(
                color: isActive ? Colors.white : const Color(0xFFCBD5E1),
                fontSize: 13,
                fontWeight: FontWeight.bold,
              ),
            ),
            if (badge > 0) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                decoration: BoxDecoration(color: Colors.red.shade600, borderRadius: BorderRadius.circular(999)),
                child: Text('$badge', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
              ),
            ]
          ],
        ),
      ),
    );
  }

  Widget _buildActiveTab(BarPosPalette palette) {
    switch (_activeTab) {
      case 0:
        return _buildSettlementTab(palette);
      case 1:
        return _buildDebtorsTab(palette);
      case 2:
        return _buildReportsTab(palette);
      case 3:
        return _buildWalletTab(palette);
      default:
        return const SizedBox();
    }
  }

  // ==== 1. SETTLEMENT TAB ====
  Widget _buildSettlementTab(BarPosPalette palette) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Left: Waiter List
        Expanded(
          flex: 1,
          child: BarClassic.card(
            color: palette.surface,
            padding: EdgeInsets.zero,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  color: const Color(0xFF0F172A),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('👥 Orodha ya Wahudumu', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold)),
                      Text('Gusa kupokea malipo', style: TextStyle(color: Colors.blueGrey.shade400, fontSize: 12)),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView.separated(
                    padding: const EdgeInsets.all(10),
                    itemCount: _waiters.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, i) {
                      final w = _waiters[i];
                      final isSel = w.id == _selectedWaiterId;
                      final hasDebt = w.balanceDue > 0;
                      return InkWell(
                        onTap: () {
                          setState(() {
                            _selectedWaiterId = w.id;
                            _cashCtrl.clear();
                            _mobileCtrl.clear();
                            _signCtrl.clear();
                          });
                        },
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          decoration: BoxDecoration(
                            color: isSel ? const Color(0xFF0F172A) : palette.surface,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: isSel ? const Color(0xFF0F172A) : palette.subtleSurface, width: 2),
                            boxShadow: isSel ? [BoxShadow(color: Colors.black.withOpacity(0.2), blurRadius: 12, offset: const Offset(0, 4))] : null,
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Text(w.name, style: TextStyle(color: isSel ? Colors.white : palette.ink, fontSize: 15, fontWeight: FontWeight.bold)),
                                      const SizedBox(width: 8),
                                      BarClassic.tag(
                                        hasDebt ? 'Anadaiwa' : 'Kamili ✓',
                                        bg: hasDebt ? Colors.red.shade50 : Colors.green.shade50,
                                        fg: hasDebt ? Colors.red.shade700 : Colors.green.shade700,
                                        borderColor: hasDebt ? Colors.red.shade200 : Colors.green.shade200,
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Mauzo: ${BarClassic.tzs(w.salesToday)} • Amelipa: ${BarClassic.tzs(w.paidTotal)}',
                                    style: TextStyle(color: isSel ? Colors.blueGrey.shade300 : palette.muted, fontSize: 12),
                                  ),
                                ],
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text('Salio', style: TextStyle(color: isSel ? Colors.blueGrey.shade400 : palette.muted, fontSize: 11)),
                                  Text(
                                    BarClassic.tzs(w.balanceDue),
                                    style: TextStyle(
                                      color: hasDebt ? (isSel ? Colors.red.shade300 : Colors.red.shade600) : (isSel ? Colors.green.shade300 : Colors.green.shade600),
                                      fontSize: 15,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              )
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 16),
        // Right: Form
        Expanded(
          flex: 2,
          child: _buildSettlementForm(palette),
        ),
      ],
    );
  }

  Widget _buildSettlementForm(BarPosPalette palette) {
    final w = _waiters.firstWhere((e) => e.id == _selectedWaiterId);
    final hasDebt = w.balanceDue > 0;

    final cash = double.tryParse(_cashCtrl.text) ?? 0;
    final mobile = double.tryParse(_mobileCtrl.text) ?? 0;
    final sign = double.tryParse(_signCtrl.text) ?? 0;
    final entered = cash + mobile + sign;
    final rem = w.balanceDue - entered;

    return BarClassic.card(
      color: palette.surface,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
            color: palette.subtleSurface,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('MHUDUMU ALIYECHAGULIWA', style: TextStyle(color: palette.muted, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 0.5)),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Text(w.name, style: TextStyle(color: palette.ink, fontSize: 24, fontWeight: FontWeight.w800)),
                        const SizedBox(width: 10),
                        BarClassic.tag(
                          hasDebt ? 'Anadaiwa' : 'Amekamilisha ✓',
                          bg: hasDebt ? Colors.red.shade50 : Colors.green.shade50,
                          fg: hasDebt ? Colors.red.shade700 : Colors.green.shade700,
                          borderColor: hasDebt ? Colors.red.shade200 : Colors.green.shade200,
                        ),
                      ],
                    ),
                  ],
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text('SALIO LINALODAIWA', style: TextStyle(color: palette.muted, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 0.5)),
                    Text(
                      BarClassic.tzs(w.balanceDue),
                      style: TextStyle(color: hasDebt ? Colors.red.shade600 : Colors.green.shade600, fontSize: 26, fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          // 4 KPIs
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            color: palette.subtleSurface,
            child: Row(
              children: [
                _buildFormKpi('Mauzo ya Leo', BarClassic.tzs(w.salesToday), palette.ink, palette),
                _buildFormKpi('Amelipa Tayari', BarClassic.tzs(w.paidTotal), Colors.green.shade600, palette),
                _buildFormKpi('Deni la Nyuma', BarClassic.tzs(w.prevDebt), Colors.orange.shade600, palette),
                _buildFormKpi('Salio Linalodaiwa', BarClassic.tzs(w.balanceDue), Colors.red.shade600, palette),
              ],
            ),
          ),
          const Divider(height: 1),
          // Scrollable Form Body
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _buildInputBox(
                          label: '💵 Cash (TZS)',
                          controller: _cashCtrl,
                          onFillAll: () => _cashCtrl.text = w.balanceDue.toStringAsFixed(0),
                          btnLabel: 'Weka Zote',
                          btnColor: Colors.green.shade50,
                          btnTextColor: Colors.green.shade700,
                          palette: palette,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: _buildInputBox(
                          label: '📱 M-Pesa / Mixx (TZS)',
                          controller: _mobileCtrl,
                          onFillAll: () => _mobileCtrl.text = w.balanceDue.toStringAsFixed(0),
                          btnLabel: 'Weka Zote',
                          btnColor: Colors.blue.shade50,
                          btnTextColor: Colors.blue.shade700,
                          palette: palette,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  // Sign Box
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.amber.shade50,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.amber.shade200),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('✍️ Bili Iliyosainiwa (Sign / Mkopo)', style: TextStyle(color: Colors.orange.shade900, fontSize: 14, fontWeight: FontWeight.bold)),
                            Text('Kama mteja amesaini', style: TextStyle(color: Colors.orange.shade800, fontSize: 12)),
                          ],
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _signCtrl,
                          keyboardType: TextInputType.number,
                          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                          decoration: InputDecoration(
                            labelText: 'Kiasi cha Sign / Mkopo (TZS)',
                            filled: true,
                            fillColor: Colors.white,
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: palette.border)),
                          ),
                        ),
                        if (sign > 0) ...[
                          const SizedBox(height: 12),
                          const Divider(color: Colors.amber),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: DropdownButtonFormField<String>(
                                  decoration: InputDecoration(
                                    labelText: 'Nani Amesaini / Atalipa?',
                                    filled: true,
                                    fillColor: Colors.white,
                                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                                  ),
                                  items: [
                                    ..._knownPayers.map((p) => DropdownMenuItem(value: p, child: Text(p))),
                                    const DropdownMenuItem(value: '__NEW__', child: Text('+ Ongeza Mpya...')),
                                  ],
                                  onChanged: (val) {
                                    if (val == '__NEW__') {
                                      _signPayerCtrl.clear();
                                    } else {
                                      _signPayerCtrl.text = val ?? '';
                                    }
                                  },
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: TextField(
                                  controller: _signNoteCtrl,
                                  decoration: InputDecoration(
                                    labelText: 'Maelezo Mafupi (Mf. VIP 2)',
                                    filled: true,
                                    fillColor: Colors.white,
                                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (_signPayerCtrl.text.isEmpty || !_knownPayers.contains(_signPayerCtrl.text)) ...[
                            const SizedBox(height: 8),
                            TextField(
                              controller: _signPayerCtrl,
                              decoration: InputDecoration(
                                hintText: 'Andika jina jipya la mdaiwa...',
                                filled: true,
                                fillColor: Colors.white,
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                            ),
                          ],
                        ]
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  // Live Summary Dark Box
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0F172A),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      children: [
                        _buildSummaryRow('Salio Linalodaiwa:', BarClassic.tzs(w.balanceDue), Colors.white),
                        const SizedBox(height: 8),
                        _buildSummaryRow('Jumla Iliyoingizwa Sasa (Cash + Simu + Sign):', BarClassic.tzs(entered), Colors.greenAccent),
                        const SizedBox(height: 10),
                        const Divider(color: Color(0xFF334155), height: 1),
                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('SALIO LINALOBAKI (SHORTAGE):', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800)),
                            Text(
                              rem <= 0 ? (rem == 0 ? '0 TZS (Kamili ✓)' : 'Ziada ${BarClassic.tzs(rem.abs())}') : BarClassic.tzs(rem),
                              style: TextStyle(color: rem <= 0 ? Colors.greenAccent : Colors.redAccent, fontSize: 22, fontWeight: FontWeight.w800),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  // Action Buttons
                  Row(
                    children: [
                      ElevatedButton(
                        onPressed: () {
                          _cashCtrl.clear();
                          _mobileCtrl.clear();
                          _signCtrl.clear();
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: palette.border,
                          foregroundColor: palette.ink,
                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                        ),
                        child: const Text('Futa', style: TextStyle(fontWeight: FontWeight.bold)),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: (w.balanceDue <= 0 || entered <= 0) ? null : _processBulkPayment,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.green.shade600,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                          ),
                          child: const Text('✅ POKEA MALIPO', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _processBulkPayment() {
    final w = _waiters.firstWhere((e) => e.id == _selectedWaiterId);
    final cash = double.tryParse(_cashCtrl.text) ?? 0;
    final mobile = double.tryParse(_mobileCtrl.text) ?? 0;
    final sign = double.tryParse(_signCtrl.text) ?? 0;
    final totalEntered = cash + mobile + sign;

    if (totalEntered > w.balanceDue) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Kiasi kinazidi salio analodaiwa mhudumu!')));
      return;
    }

    String signPayer = _signPayerCtrl.text;
    String signNote = _signNoteCtrl.text;
    if (sign > 0) {
      if (signPayer.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Chagua au andika jina la mdaiwa aliyesaini!')));
        return;
      }
      if (!_knownPayers.contains(signPayer)) {
        _knownPayers.insert(0, signPayer);
      }
      if (signNote.isEmpty) signNote = "Bili iliyosainiwa";

      _signedDebts.insert(0, _Debt(
        id: "d-${DateTime.now().millisecondsSinceEpoch}",
        name: signPayer,
        note: signNote,
        waiter: w.name,
        amount: sign,
        time: "Leo, ${TimeOfDay.now().format(context)}",
        isSigned: true,
      ));
    }

    setState(() {
      w.paidCash += cash;
      w.paidMobile += mobile;
      w.paidSign += sign;

      _transactions.insert(0, _Transaction(
        time: TimeOfDay.now().format(context),
        actor: w.name,
        type: "Makabidhiano",
        cash: cash,
        mobile: mobile,
        sign: sign,
        note: sign > 0 ? "Sign: $signPayer ($signNote)" : "Malipo ya mhudumu",
      ));

      _cashCtrl.clear();
      _mobileCtrl.clear();
      _signCtrl.clear();
      _signPayerCtrl.clear();
      _signNoteCtrl.clear();
    });

    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Malipo ya ${BarClassic.tzs(totalEntered)} yamepokelewa!')));
  }

  Widget _buildFormKpi(String label, String value, Color valueColor, BarPosPalette palette) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label.toUpperCase(), style: TextStyle(color: palette.muted, fontSize: 11, fontWeight: FontWeight.bold)),
          const SizedBox(height: 2),
          Text(value, style: TextStyle(color: valueColor, fontSize: 16, fontWeight: FontWeight.w800)),
        ],
      ),
    );
  }

  Widget _buildInputBox({
    required String label,
    required TextEditingController controller,
    required VoidCallback onFillAll,
    required String btnLabel,
    required Color btnColor,
    required Color btnTextColor,
    required BarPosPalette palette,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.subtleSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(label, style: TextStyle(color: palette.ink, fontSize: 12, fontWeight: FontWeight.bold)),
              InkWell(
                onTap: onFillAll,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                  decoration: BoxDecoration(color: btnColor, borderRadius: BorderRadius.circular(8)),
                  child: Text(btnLabel, style: TextStyle(color: btnTextColor, fontSize: 12, fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            controller: controller,
            keyboardType: TextInputType.number,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            decoration: InputDecoration(
              hintText: '0',
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: palette.border)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryRow(String label, String value, Color valueColor) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(color: Color(0xFFCBD5E1), fontSize: 14)),
        Text(value, style: TextStyle(color: valueColor, fontSize: 16, fontWeight: FontWeight.bold)),
      ],
    );
  }

  // ==== 2. DEBTORS TAB ====
  Widget _buildDebtorsTab(BarPosPalette palette) {
    List<_Debt> allDebts = [];
    allDebts.addAll(_signedDebts.where((d) => d.amount > 0));
    for (var w in _waiters) {
      if (w.balanceDue > 0) {
        allDebts.add(_Debt(
          id: w.id,
          name: w.name,
          note: "Salio la mauzo ambalo halijakabidhiwa",
          waiter: w.name,
          amount: w.balanceDue,
          time: "Leo",
          isSigned: false,
        ));
      }
    }

    if (_debtFilter == 'signed') {
      allDebts = allDebts.where((d) => d.isSigned).toList();
    } else if (_debtFilter == 'waiter') {
      allDebts = allDebts.where((d) => !d.isSigned).toList();
    }

    if (_debtSearch.isNotEmpty) {
      allDebts = allDebts.where((d) => d.name.toLowerCase().contains(_debtSearch.toLowerCase())).toList();
    }

    final totalDebt = allDebts.fold(0.0, (sum, d) => sum + d.amount);

    return Column(
      children: [
        // Filter Bar
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: palette.border),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  _buildFilterPill('Zote (All)', 'all', palette),
                  const SizedBox(width: 8),
                  _buildFilterPill('Bili Zilizosainiwa (Sign)', 'signed', palette),
                  const SizedBox(width: 8),
                  _buildFilterPill('Salio la Wahudumu (Shortage)', 'waiter', palette),
                ],
              ),
              SizedBox(
                width: 300,
                child: TextField(
                  decoration: InputDecoration(
                    hintText: '🔍 Tafuta jina la mdaiwa...',
                    isDense: true,
                    filled: true,
                    fillColor: palette.subtleSurface,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: palette.border)),
                  ),
                  onChanged: (val) => setState(() => _debtSearch = val),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        // Table Card
        Expanded(
          child: BarClassic.card(
            color: palette.surface,
            padding: EdgeInsets.zero,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  color: const Color(0xFF0F172A),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('📒 Orodha ya Madeni Yote Yanayodaiwa', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold)),
                      Text(BarClassic.tzs(totalDebt), style: TextStyle(color: Colors.red.shade300, fontSize: 14, fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: DataTable(
                        headingRowColor: MaterialStateProperty.all(palette.subtleSurface),
                        columns: const [
                          DataColumn(label: Text('Jina la Mdaiwa')),
                          DataColumn(label: Text('Aina')),
                          DataColumn(label: Text('Maelezo / Chanzo')),
                          DataColumn(label: Text('Kiasi cha Deni'), numeric: true),
                          DataColumn(label: Text('Hatua'), numeric: true),
                        ],
                        rows: allDebts.map((d) {
                          return DataRow(
                            cells: [
                              DataCell(Text(d.name, style: const TextStyle(fontWeight: FontWeight.bold))),
                              DataCell(BarClassic.tag(
                                d.isSigned ? 'Sign / Mkopo' : 'Salio Mhudumu',
                                bg: d.isSigned ? Colors.orange.shade50 : Colors.red.shade50,
                                fg: d.isSigned ? Colors.orange.shade700 : Colors.red.shade700,
                                borderColor: d.isSigned ? Colors.orange.shade200 : Colors.red.shade200,
                              )),
                              DataCell(Text(d.note)),
                              DataCell(Text(BarClassic.tzs(d.amount), style: const TextStyle(fontWeight: FontWeight.bold))),
                              DataCell(ElevatedButton(
                                onPressed: () {
                                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Lipa deni la ${d.name}')));
                                },
                                style: ElevatedButton.styleFrom(backgroundColor: palette.ink, foregroundColor: palette.canvas),
                                child: const Text('Lipa'),
                              )),
                            ],
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFilterPill(String label, String value, BarPosPalette palette) {
    final isActive = _debtFilter == value;
    return InkWell(
      onTap: () => setState(() => _debtFilter = value),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isActive ? const Color(0xFF0F172A) : palette.subtleSurface,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isActive ? Colors.white : palette.muted,
            fontSize: 13,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }

  // ==== 3. REPORTS TAB ====
  Widget _buildReportsTab(BarPosPalette palette) {
    final totalSales = _waiters.fold(0.0, (s, w) => s + w.salesToday);
    final totalCash = _waiters.fold(0.0, (s, w) => s + w.paidCash);
    final totalMobile = _waiters.fold(0.0, (s, w) => s + w.paidMobile);
    final totalSign = _waiters.fold(0.0, (s, w) => s + w.paidSign);
    final totalShortage = _waiters.fold(0.0, (s, w) => s + w.balanceDue);

    return ListView(
      children: [
        // Action Bar
        BarClassic.card(
          color: palette.surface,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('📊 Ripoti ya Mauzo & Makabidhiano ya Leo', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  Text('Tarehe ya Leo', style: TextStyle(fontSize: 12, color: palette.muted)),
                ],
              ),
              Row(
                children: [
                  ElevatedButton.icon(
                    onPressed: () => _print('Thermal'),
                    icon: const Icon(Icons.print, size: 16),
                    label: const Text('Print 80mm'),
                    style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0F172A), foregroundColor: Colors.white),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    onPressed: () => _print('PDF'),
                    icon: const Icon(Icons.picture_as_pdf, size: 16),
                    label: const Text('Export PDF'),
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.blue.shade600, foregroundColor: Colors.white),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    onPressed: () => _print('Excel'),
                    icon: const Icon(Icons.table_chart, size: 16),
                    label: const Text('Export Excel'),
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.green.shade600, foregroundColor: Colors.white),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        // KPIs
        Row(
          children: [
            _buildReportKpi('Jumla ya Mauzo', BarClassic.tzs(totalSales), palette.ink, palette),
            const SizedBox(width: 12),
            _buildReportKpi('Cash Mkononi', BarClassic.tzs(totalCash), Colors.green.shade600, palette),
            const SizedBox(width: 12),
            _buildReportKpi('Malipo ya Simu', BarClassic.tzs(totalMobile), Colors.blue.shade600, palette),
            const SizedBox(width: 12),
            _buildReportKpi('Madeni (Sign)', BarClassic.tzs(totalSign), Colors.orange.shade600, palette),
            const SizedBox(width: 12),
            _buildReportKpi('Salio la Wahudumu', BarClassic.tzs(totalShortage), Colors.red.shade600, palette),
          ],
        ),
        const SizedBox(height: 16),
        // Tables
        _buildReportTableCard('1. Muhtasari wa Wahudumu (Leo)', DataTable(
          headingRowColor: MaterialStateProperty.all(palette.subtleSurface),
          columns: const [
            DataColumn(label: Text('Jina')),
            DataColumn(label: Text('Idadi ya Oda'), numeric: true),
            DataColumn(label: Text('Jumla ya Mauzo'), numeric: true),
            DataColumn(label: Text('Cash'), numeric: true),
            DataColumn(label: Text('Simu'), numeric: true),
            DataColumn(label: Text('Sign'), numeric: true),
            DataColumn(label: Text('Deni Lililobaki'), numeric: true),
          ],
          rows: _waiters.map((w) => DataRow(cells: [
            DataCell(Text(w.name, style: const TextStyle(fontWeight: FontWeight.bold))),
            DataCell(Text(w.orders.length.toString())),
            DataCell(Text(BarClassic.tzs(w.salesToday))),
            DataCell(Text(BarClassic.tzs(w.paidCash))),
            DataCell(Text(BarClassic.tzs(w.paidMobile))),
            DataCell(Text(BarClassic.tzs(w.paidSign))),
            DataCell(Text(BarClassic.tzs(w.balanceDue), style: TextStyle(color: w.balanceDue > 0 ? Colors.red : Colors.green))),
          ])).toList(),
        ), palette),
        const SizedBox(height: 16),
        _buildReportTableCard('2. Historia ya Makabidhiano & Malipo ya Leo', DataTable(
          headingRowColor: MaterialStateProperty.all(palette.subtleSurface),
          columns: const [
            DataColumn(label: Text('Muda')),
            DataColumn(label: Text('Mhusika')),
            DataColumn(label: Text('Aina')),
            DataColumn(label: Text('Cash'), numeric: true),
            DataColumn(label: Text('Simu'), numeric: true),
            DataColumn(label: Text('Sign'), numeric: true),
            DataColumn(label: Text('Jumla'), numeric: true),
          ],
          rows: _transactions.map((tx) => DataRow(cells: [
            DataCell(Text(tx.time)),
            DataCell(Text(tx.actor)),
            DataCell(Text(tx.type)),
            DataCell(Text(BarClassic.tzs(tx.cash))),
            DataCell(Text(BarClassic.tzs(tx.mobile))),
            DataCell(Text(BarClassic.tzs(tx.sign))),
            DataCell(Text(BarClassic.tzs(tx.cash + tx.mobile + tx.sign), style: const TextStyle(fontWeight: FontWeight.bold))),
          ])).toList(),
        ), palette),
      ],
    );
  }

  Widget _buildReportKpi(String label, String value, Color valueColor, BarPosPalette palette) {
    return Expanded(
      child: BarClassic.card(
        color: palette.surface,
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label.toUpperCase(), style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: palette.muted, letterSpacing: 0.3)),
            const SizedBox(height: 4),
            Text(value, style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: valueColor)),
          ],
        ),
      ),
    );
  }

  Widget _buildReportTableCard(String title, Widget table, BarPosPalette palette) {
    return BarClassic.card(
      color: palette.surface,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            color: palette.subtleSurface,
            child: Text(title, style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: palette.ink)),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: table,
          ),
        ],
      ),
    );
  }

  void _print(String type) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Generating $type report...')));
  }

  // ==== 4. WALLET TAB ====
  Widget _buildWalletTab(BarPosPalette palette) {
    if (_loggedInWaiter == null) {
      return Center(
        child: Container(
          width: 420,
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: palette.border),
            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 25, offset: const Offset(0, 10))],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(22),
                width: double.infinity,
                decoration: const BoxDecoration(
                  color: Color(0xFF0F172A),
                  borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
                ),
                child: Column(
                  children: [
                    const Text('👛', style: TextStyle(fontSize: 34)),
                    const SizedBox(height: 6),
                    const Text('Wallet ya Mhudumu', style: TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 2),
                    Text('Ingia kuona oda zako, makabidhiano na madeni', style: TextStyle(color: Colors.blueGrey.shade400, fontSize: 12)),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(color: Colors.blue.shade50, borderRadius: BorderRadius.circular(10), border: Border.all(color: Colors.blue.shade200)),
                      child: Text('🔑 PIN ya majaribio: 1234', textAlign: TextAlign.center, style: TextStyle(color: Colors.blue.shade800, fontSize: 13, fontWeight: FontWeight.bold)),
                    ),
                    const SizedBox(height: 14),
                    const Text('Chagua Jina Lako', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 6),
                    DropdownButtonFormField<String>(
                      value: _selectedWalletWaiterId,
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      items: _waiters.map((w) => DropdownMenuItem(value: w.id, child: Text(w.name))).toList(),
                      onChanged: (v) => setState(() => _selectedWalletWaiterId = v),
                    ),
                    const SizedBox(height: 14),
                    const Text('Ingiza PIN (Namba 4)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _walletPinCtrl,
                      obscureText: true,
                      keyboardType: TextInputType.number,
                      maxLength: 4,
                      style: const TextStyle(fontSize: 24, letterSpacing: 10, fontWeight: FontWeight.bold),
                      textAlign: TextAlign.center,
                      decoration: InputDecoration(
                        counterText: '',
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                    const SizedBox(height: 20),
                    ElevatedButton(
                      onPressed: () {
                        final w = _waiters.firstWhere((e) => e.id == _selectedWalletWaiterId);
                        if (_walletPinCtrl.text == w.pin) {
                          setState(() {
                            _loggedInWaiter = w;
                            _walletPinCtrl.clear();
                          });
                        } else {
                          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('PIN si sahihi!')));
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green.shade600,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                      ),
                      child: const Text('🔓 Ingia Kwenye Wallet', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    } else {
      // Wallet Dashboard View
      final w = _loggedInWaiter!;
      return ListView(
        children: [
          BarClassic.card(
            color: palette.surface,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    BarClassic.tag('Wallet Binafsi ya Mhudumu', bg: Colors.blue.shade50, fg: Colors.blue.shade700, borderColor: Colors.blue.shade200),
                    const SizedBox(height: 4),
                    Text(w.name, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: palette.ink)),
                  ],
                ),
                Row(
                  children: [
                    ElevatedButton.icon(
                      onPressed: () => _print('Thermal'),
                      icon: const Icon(Icons.print, size: 16),
                      label: const Text('Print Taarifa Yangu (80mm)'),
                      style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0F172A), foregroundColor: Colors.white),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton.icon(
                      onPressed: () => setState(() => _loggedInWaiter = null),
                      icon: const Icon(Icons.logout, size: 16),
                      label: const Text('Toka / Badili'),
                      style: ElevatedButton.styleFrom(backgroundColor: palette.subtleSurface, foregroundColor: palette.ink),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _buildReportKpi('Jumla ya Oda Zangu Leo', BarClassic.tzs(w.salesToday), palette.ink, palette),
              const SizedBox(width: 12),
              _buildReportKpi('Nimeshakabidhi Keshia', BarClassic.tzs(w.paidTotal), Colors.green.shade600, palette),
              const SizedBox(width: 12),
              _buildReportKpi('Deni la Nyuma', BarClassic.tzs(w.prevDebt), Colors.orange.shade600, palette),
              const SizedBox(width: 12),
              _buildReportKpi('Salio / Deni Linalonidai', BarClassic.tzs(w.balanceDue), Colors.red.shade600, palette),
            ],
          ),
          const SizedBox(height: 16),
          _buildReportTableCard('🍽️ Oda Zangu Zote (Leo)', DataTable(
            headingRowColor: MaterialStateProperty.all(palette.subtleSurface),
            columns: const [
              DataColumn(label: Text('Oda #')),
              DataColumn(label: Text('Meza')),
              DataColumn(label: Text('Vyakula / Vinywaji')),
              DataColumn(label: Text('Muda')),
              DataColumn(label: Text('Kiasi'), numeric: true),
              DataColumn(label: Text('Hali')),
            ],
            rows: w.orders.map((o) => DataRow(cells: [
              DataCell(Text(o.id)),
              DataCell(Text(o.table)),
              DataCell(Text(o.items)),
              DataCell(Text(o.time)),
              DataCell(Text(BarClassic.tzs(o.amount), style: const TextStyle(fontWeight: FontWeight.bold))),
              DataCell(BarClassic.tag(o.status, bg: o.status == 'Wazi' ? Colors.blue.shade50 : Colors.green.shade50, fg: o.status == 'Wazi' ? Colors.blue.shade700 : Colors.green.shade700)),
            ])).toList(),
          ), palette),
        ],
      );
    }
  }
}

// ==== INTERNAL MOCK MODELS ====
class _Waiter {
  final String id;
  final String name;
  final String pin;
  double prevDebt;
  double paidCash;
  double paidMobile;
  double paidSign;
  final List<_Order> orders;

  _Waiter({
    required this.id,
    required this.name,
    required this.pin,
    this.prevDebt = 0,
    this.paidCash = 0,
    this.paidMobile = 0,
    this.paidSign = 0,
    this.orders = const [],
  });

  double get salesToday => orders.fold(0, (sum, o) => sum + o.amount);
  double get paidTotal => paidCash + paidMobile + paidSign;
  double get totalOwed => salesToday + prevDebt;
  double get balanceDue => (totalOwed - paidTotal).clamp(0, double.infinity);
}

class _Order {
  final String id;
  final String table;
  final String items;
  final String time;
  final double amount;
  final String status;
  _Order({required this.id, required this.table, required this.items, required this.time, required this.amount, required this.status});
}

class _Debt {
  final String id;
  final String name;
  final String note;
  final String waiter;
  final double amount;
  final String time;
  final bool isSigned;
  _Debt({required this.id, required this.name, required this.note, required this.waiter, required this.amount, required this.time, required this.isSigned});
}

class _Transaction {
  final String time;
  final String actor;
  final String type;
  final double cash;
  final double mobile;
  final double sign;
  final String note;
  _Transaction({required this.time, required this.actor, required this.type, required this.cash, required this.mobile, required this.sign, required this.note});
}
