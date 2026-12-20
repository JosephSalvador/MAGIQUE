import 'package:flutter/material.dart';
import 'package:magique_core/core/models/bar_models.dart' show shortOrder;
import 'package:flutter/services.dart';
import 'package:magique_bar_ui/magique_bar_ui.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ui/shared/design_system/magique_ui_components.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Public, zero-login Guest QR / NFC Table Hub.
/// Works both from a VIP Table QR (table-scoped) and General Venue QR (Regular floor).
/// Remembers active Order # locally so guests moving tables keep their live bill.
class GuestQrHubScreen extends StatefulWidget {
  final String qrToken;
  const GuestQrHubScreen({super.key, required this.qrToken});

  @override
  State<GuestQrHubScreen> createState() => _GuestQrHubScreenState();
}

class _GuestQrHubScreenState extends State<GuestQrHubScreen> {
  bool _loading = true;
  bool _sw = true; // Swahili/English instant toggle
  Map<String, dynamic>? _hub;
  String? _selectedCategory;
  List<Map<String, dynamic>> _foundBills = [];
  String? _savedOrderNumber;
  String? _savedOrderId;
  final Map<String, int> _guestCart = {};
  bool _submitting = false;
  String _menuSearch = '';
  String? _selectedTableLabel;

  @override
  void initState() {
    super.initState();
    _loadHub();
  }

  Future<void> _loadHub() async {
    if (_hub == null) setState(() => _loading = true);
    final prefs = await SharedPreferences.getInstance();
    _savedOrderNumber = prefs.getString('guest_last_order_number');
    _savedOrderId = prefs.getString('guest_last_order_id');

    final data = await ApiService.fetchPublicGuestHub(widget.qrToken);
    if (!mounted) return;
    setState(() {
      if (data != null) _hub = data;
      _loading = false;
    });

    if (_savedOrderNumber != null && _savedOrderNumber!.isNotEmpty) {
      final bills = await ApiService.lookupPublicGuestBill(widget.qrToken, _savedOrderNumber!);
      if (mounted && bills.isNotEmpty) {
        setState(() => _foundBills = bills);
      }
    }
  }

  void _toast(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: const TextStyle(fontWeight: FontWeight.w700)),
        backgroundColor: error ? AppColors.dangerRed : AppColors.successGreen,
      ),
    );
  }

  Future<void> _pingWaiter(String pingType) async {
    final ok = await ApiService.sendPublicGuestPing(
      widget.qrToken,
      pingType: pingType,
      orderId: _savedOrderId,
    );
    _toast(
      ok
          ? (pingType == 'RequestBill'
              ? (_sw ? 'Ombi la bili limetumwa.' : 'Bill requested.')
              : (_sw ? 'Mhudumu anakuja.' : 'Waiter coming.'))
          : (_sw ? 'Imeshindwa kutuma.' : 'Request failed.'),
      error: !ok,
    );
  }

  Future<void> _openBillSheet() async {
    final tableBills = ((_hub?['tableActiveBills'] as List<dynamic>?) ?? []).cast<Map<String, dynamic>>();
    final lookupCtrl = TextEditingController(text: _savedOrderNumber ?? '');

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          final billsToShow = _foundBills.isNotEmpty ? _foundBills : tableBills;
          final lipaCode = _hub?['lipaNambaCode']?.toString();
          final lipaName = _hub?['lipaNambaName']?.toString();

          return Padding(
            padding: EdgeInsets.fromLTRB(20, 18, 20, 24 + MediaQuery.viewInsetsOf(ctx).bottom),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.receipt_long_rounded, color: AppColors.primaryBlue),
                      const SizedBox(width: 8),
                      Text(
                        _sw ? 'Bili Yangu' : 'My Bill',
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: lookupCtrl,
                          decoration: InputDecoration(
                            hintText: _sw ? 'Oda # au Simu' : 'Order # or Phone',
                            isDense: true,
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        height: 48,
                        child: ElevatedButton(
                          onPressed: () async {
                            final results = await ApiService.lookupPublicGuestBill(widget.qrToken, lookupCtrl.text);
                            if (results.isNotEmpty) {
                              final prefs = await SharedPreferences.getInstance();
                              await prefs.setString('guest_last_order_number', results.first['orderNumber'].toString());
                              await prefs.setString('guest_last_order_id', results.first['orderId'].toString());
                            }
                            setSheet(() => _foundBills = results);
                            setState(() {});
                          },
                          style: ElevatedButton.styleFrom(backgroundColor: AppColors.primaryBlue, foregroundColor: Colors.white),
                          child: Text(_sw ? 'Tafuta' : 'Find'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  if (billsToShow.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(color: BarClassic.subtleSurface, borderRadius: BorderRadius.circular(10)),
                      child: Text(
                        _sw ? 'Hakuna bili.' : 'No open bill.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 13, color: BarClassic.muted),
                      ),
                    )
                  else
                    for (final b in billsToShow)
                      Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: BarClassic.subtleSurface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: BarClassic.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text('${shortOrder(b['receiptNumber'] ?? b['orderNumber'])} · ${b['tableOrTabLabel']}',
                                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800)),
                                MagiqueStatusBadge.trafficLight(
                                  status: (b['paymentStatus'] ?? '').toString(),
                                  tone: MagiqueStatusBadge.toneForStatus((b['paymentStatus'] ?? '').toString()),
                                ),
                              ],
                            ),
                            const Divider(height: 14),
                            for (final item in ((b['items'] as List<dynamic>?) ?? []))
                              Padding(
                                padding: const EdgeInsets.symmetric(vertical: 2),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text('${item['quantity']}x ${item['itemName']}', style: const TextStyle(fontSize: 12.5)),
                                    Text(BarClassic.tzs((item['lineTotalTzs'] as num?)?.toDouble() ?? 0),
                                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                                  ],
                                ),
                              ),
                            const Divider(height: 14),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(_sw ? 'BAKI' : 'BALANCE',
                                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900)),
                                Text(
                                  BarClassic.tzs((b['balanceDueTzs'] as num?)?.toDouble() ?? 0),
                                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: AppColors.primaryBlue),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                  if (lipaCode != null && lipaCode.isNotEmpty) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: TrafficLightTone.green.background,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: TrafficLightTone.green.foreground.withValues(alpha: 0.4)),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Lipa: $lipaCode ${lipaName != null ? '($lipaName)' : ''}',
                              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: TrafficLightTone.green.foreground),
                            ),
                          ),
                          TextButton(
                            onPressed: () {
                              Clipboard.setData(ClipboardData(text: lipaCode));
                              _toast(_sw ? 'Imekopiwa!' : 'Copied!');
                            },
                            child: Text(_sw ? 'Kopi' : 'Copy'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  SizedBox(
                    height: 48,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        _pingWaiter('RequestBill');
                      },
                      icon: const Icon(Icons.receipt_long_rounded),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryBlue,
                        foregroundColor: Colors.white,
                      ),
                      label: Text(_sw ? 'Lete Bili' : 'Call for Bill',
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    lookupCtrl.dispose();
  }

  Future<void> _openWifiSheet() async {
    final ssid = _hub?['wifiSsid']?.toString() ?? '';
    final pass = _hub?['wifiPassword']?.toString() ?? '';
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            Icon(Icons.wifi_rounded, color: TrafficLightTone.green.foreground),
            const SizedBox(width: 8),
            Text(_sw ? 'Wi-Fi Bure' : 'Free Wi-Fi'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${_sw ? 'Mtandao' : 'Network'}: ${ssid.isEmpty ? '—' : ssid}',
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Text('${_sw ? 'Nywila' : 'Password'}: ${pass.isEmpty ? '—' : pass}',
                style: const TextStyle(fontSize: 14)),
          ],
        ),
        actions: [
          if (pass.isNotEmpty)
            ElevatedButton(
              onPressed: () {
                Clipboard.setData(ClipboardData(text: pass));
                Navigator.pop(ctx);
                _toast(_sw ? 'Imekopiwa!' : 'Copied!');
              },
              child: Text(_sw ? 'Kopi' : 'Copy'),
            ),
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(_sw ? 'Funga' : 'Close')),
        ],
      ),
    );
  }

  Future<void> _openLoyaltySheet() async {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    DateTime? birthdayDate;
    bool optIn = true;
    Map<String, dynamic>? result;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(20, 18, 20, 24 + MediaQuery.viewInsetsOf(ctx).bottom),
          child: SingleChildScrollView(
            child: result != null
                ? _buildLoyaltyCardView(result!)
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.card_giftcard_rounded, color: TrafficLightTone.green.foreground),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _sw ? 'Kadi ya Zawadi' : 'Rewards Card',
                              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                            ),
                          ),
                          MagiqueStatusBadge.trafficLight(
                            status: '${_hub?['loyaltyTargetStamps'] ?? 9} ${_sw ? 'stempu' : 'stamps'}',
                            tone: TrafficLightTone.green,
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: nameCtrl,
                        decoration: InputDecoration(
                          labelText: _sw ? 'Jina Lako *' : 'Your Name *',
                          prefixIcon: const Icon(Icons.person_outline_rounded),
                          border: const OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: phoneCtrl,
                        keyboardType: TextInputType.phone,
                        decoration: InputDecoration(
                          labelText: _sw ? 'Namba ya Simu *' : 'Phone Number *',
                          prefixIcon: const Icon(Icons.phone_outlined),
                          border: const OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          ActionChip(
                            avatar: const Icon(Icons.cake_outlined, size: 16),
                            label: Text(
                              birthdayDate == null
                                  ? (_sw ? 'Kuzaliwa (Hiari)' : 'Birthday (Optional)')
                                  : '${birthdayDate!.day}/${birthdayDate!.month}',
                            ),
                            onPressed: () async {
                              final picked = await showDatePicker(
                                context: ctx,
                                initialDate: birthdayDate ?? DateTime(1995, 1, 1),
                                firstDate: DateTime(1940),
                                lastDate: DateTime.now(),
                              );
                              if (picked != null) {
                                setSheet(() => birthdayDate = picked);
                              }
                            },
                          ),
                          FilterChip(
                            label: Text(_sw ? 'Pokea Ofa' : 'Get Offers'),
                            selected: optIn,
                            onSelected: (v) => setSheet(() => optIn = v),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        height: 48,
                        child: ElevatedButton.icon(
                          icon: const Icon(Icons.check_circle_outline_rounded),
                          onPressed: () async {
                            final res = await ApiService.joinPublicGuestLoyalty(
                              widget.qrToken,
                              fullName: nameCtrl.text,
                              phoneNumber: phoneCtrl.text,
                              birthdayMonth: birthdayDate?.month,
                              birthdayDay: birthdayDate?.day,
                              marketingOptIn: optIn,
                            );
                            if (res['success'] == true) {
                              setSheet(() => result = res['data'] as Map<String, dynamic>);
                            } else {
                              _toast(res['error']?.toString() ?? (_sw ? 'Imeshindwa' : 'Could not join'), error: true);
                            }
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: TrafficLightTone.green.foreground,
                            foregroundColor: Colors.white,
                          ),
                          label: Text(
                            _sw ? 'Fungua Kadi' : 'Join / View Card',
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
    nameCtrl.dispose();
    phoneCtrl.dispose();
  }

  Widget _buildLoyaltyCardView(Map<String, dynamic> data) {
    final guest = (data['guest'] as Map<String, dynamic>?) ?? {};
    final target = (data['targetStamps'] as num?)?.toInt() ?? 9;
    final stamps = (guest['stampCount'] as num?)?.toInt() ?? 0;
    final vouchers = ((data['activeVouchers'] as List<dynamic>?) ?? []).cast<Map<String, dynamic>>();

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(guest['fullName']?.toString() ?? 'Guest', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
        Text('${stamps % target} / $target · ${data['rewardTitle'] ?? 'Reward'}',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: TrafficLightTone.green.foreground)),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (int i = 0; i < target; i++)
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: i < (stamps % target) ? TrafficLightTone.green.foreground : BarClassic.subtleSurface,
                  border: Border.all(
                    color: i < (stamps % target) ? TrafficLightTone.green.foreground : BarClassic.border,
                  ),
                ),
                child: Icon(
                  i < (stamps % target) ? Icons.check_rounded : Icons.local_bar_outlined,
                  size: 16,
                  color: i < (stamps % target) ? Colors.white : BarClassic.muted,
                ),
              ),
          ],
        ),
        if (vouchers.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(_sw ? 'Vocha Hai' : 'Active Vouchers', style: const TextStyle(fontWeight: FontWeight.w800)),
          for (final v in vouchers)
            Container(
              margin: const EdgeInsets.only(top: 6),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: TrafficLightTone.green.background, borderRadius: BorderRadius.circular(8)),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      '${v['voucherCode']} · ${v['title']}',
                      style: TextStyle(fontWeight: FontWeight.w800, color: TrafficLightTone.green.foreground),
                    ),
                  ),
                  MagiqueStatusBadge.trafficLight(
                    status: _sw ? 'Hai' : 'Active',
                    tone: TrafficLightTone.green,
                  ),
                ],
              ),
            ),
        ],
      ],
    );
  }

  Future<void> _openFeedbackSheet() async {
    int selectedRating = 3;
    final commentCtrl = TextEditingController();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(20, 18, 20, 24 + MediaQuery.viewInsetsOf(ctx).bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(_sw ? 'Toa Maoni' : 'Rate Visit',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  for (final item in [
                    (3, '😊', _sw ? 'Nzuri' : 'Great', TrafficLightTone.green),
                    (2, '😐', _sw ? 'Kawaida' : 'Okay', TrafficLightTone.amber),
                    (1, '😞', _sw ? 'Tatizo' : 'Issue', TrafficLightTone.red),
                  ])
                    InkWell(
                      onTap: () => setSheet(() => selectedRating = item.$1),
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        constraints: const BoxConstraints(minWidth: 76, minHeight: 68),
                        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                        decoration: BoxDecoration(
                          color: selectedRating == item.$1 ? item.$4.background : BarClassic.subtleSurface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: selectedRating == item.$1 ? item.$4.foreground : BarClassic.border,
                            width: selectedRating == item.$1 ? 2 : 1,
                          ),
                        ),
                        child: Column(
                          children: [
                            Text(item.$2, style: const TextStyle(fontSize: 30)),
                            const SizedBox(height: 4),
                            Text(
                              item.$3,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: selectedRating == item.$1 ? item.$4.foreground : BarClassic.ink,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: commentCtrl,
                maxLines: 2,
                decoration: InputDecoration(
                  hintText: _sw ? 'Maoni (hiari)' : 'Note (optional)',
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 48,
                child: ElevatedButton(
                  onPressed: () async {
                    final ok = await ApiService.submitPublicGuestFeedback(
                      widget.qrToken,
                      rating: selectedRating,
                      comment: commentCtrl.text,
                      orderNumber: _savedOrderNumber,
                    );
                    if (ctx.mounted) Navigator.pop(ctx);
                    _toast(
                      ok
                          ? (_sw ? 'Asante!' : 'Thank you!')
                          : (_sw ? 'Imeshindwa.' : 'Failed.'),
                      error: !ok,
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryBlue,
                    foregroundColor: Colors.white,
                  ),
                  child: Text(_sw ? 'Tuma' : 'Send', style: const TextStyle(fontWeight: FontWeight.w800)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    commentCtrl.dispose();
  }

  Future<String?> _pickUniversalTableSheet() async {
    final tables = ((_hub?['availableTables'] as List<dynamic>?) ?? [])
        .whereType<Map<String, dynamic>>()
        .toList();
    final customCtrl = TextEditingController();
    final chosen = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(20, 18, 20, 24 + MediaQuery.viewInsetsOf(ctx).bottom),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Icons.shopping_bag_outlined, color: AppColors.primaryBlue),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _sw ? 'Tuma Oda Yako' : 'Send Your Order',
                      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
                    ),
                  ),
                  IconButton(onPressed: () => Navigator.pop(ctx), icon: const Icon(Icons.close_rounded)),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                _sw
                    ? 'Unaweza kutuma oda moja kwa moja bila kuchagua meza, au ukipenda chagua meza / chumba (hiari).'
                    : 'Send your order directly without picking a table, or optionally tap your table / room below.',
                style: const TextStyle(fontSize: 12.5, color: BarClassic.muted),
              ),
              const SizedBox(height: 14),
              SizedBox(
                height: 48,
                child: ElevatedButton.icon(
                  onPressed: () => Navigator.pop(ctx, 'QR Guest'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryBlue,
                    foregroundColor: Colors.white,
                    elevation: 0,
                  ),
                  icon: const Icon(Icons.bolt_rounded, size: 18),
                  label: Text(
                    _sw ? 'Tuma Oda Moja kwa Moja (Bila Meza)' : 'Order Now (No Table Needed)',
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                _sw ? 'Hiari: Chagua Meza / Chumba au Jina lako' : 'Optional: Pick Table / Room or Name',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: BarClassic.muted),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ActionChip(
                    avatar: const Icon(Icons.takeout_dining_rounded, size: 16, color: AppColors.primaryBlue),
                    label: Text(
                      _sw ? 'Kaunta / Takeaway' : 'Counter / Takeaway',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    backgroundColor: AppColors.primaryBlueTint,
                    side: const BorderSide(color: AppColors.primaryBlue),
                    onPressed: () => Navigator.pop(ctx, 'Kaunta / Takeaway'),
                  ),
                  for (final t in tables)
                    ActionChip(
                      label: Text(
                        (t['tableLabel'] ?? '').toString(),
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      backgroundColor: BarClassic.subtleSurface,
                      side: const BorderSide(color: BarClassic.border),
                      onPressed: () => Navigator.pop(ctx, (t['tableLabel'] ?? '').toString()),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: customCtrl,
                      decoration: InputDecoration(
                        hintText: _sw ? 'Hiari: Andika jina lako au meza...' : 'Optional: Type your name or table...',
                        isDense: true,
                        border: const OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    height: 44,
                    child: OutlinedButton(
                      onPressed: () {
                        final v = customCtrl.text.trim();
                        Navigator.pop(ctx, v.isEmpty ? 'QR Guest' : v);
                      },
                      child: Text(_sw ? 'Tuma' : 'Send'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    customCtrl.dispose();
    return chosen;
  }

  Future<void> _submitGuestOrder() async {
    if (_guestCart.isEmpty || _submitting) return;

    final fixedTable = _hub?['tableLabel']?.toString();
    String? tabLabel = (fixedTable != null && fixedTable.trim().isNotEmpty) ? fixedTable : _selectedTableLabel;
    if (tabLabel == null || tabLabel.isEmpty) {
      final picked = await _pickUniversalTableSheet();
      if (picked == null || picked.isEmpty || !mounted) return;
      setState(() => _selectedTableLabel = picked);
      tabLabel = picked;
    }

    setState(() => _submitting = true);
    final items = _guestCart.entries
        .map((e) => {'barProductId': e.key, 'saleMode': 'WholeUnit', 'quantity': e.value})
        .toList();
    final res = await ApiService.submitPublicGuestOrder(
      widget.qrToken,
      activeOrderId: _savedOrderId,
      guestTabLabel: tabLabel,
      items: items,
    );
    if (!mounted) return;
    setState(() => _submitting = false);
    if (res['success'] == true && res['data'] is Map<String, dynamic>) {
      final bill = res['data'] as Map<String, dynamic>;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('guest_last_order_number', bill['orderNumber'].toString());
      await prefs.setString('guest_last_order_id', bill['orderId'].toString());
      setState(() {
        _guestCart.clear();
        _savedOrderNumber = bill['orderNumber'].toString();
        _savedOrderId = bill['orderId'].toString();
        _foundBills = [bill];
      });
      _toast(_sw ? 'Oda imetumwa! (${shortOrder(bill['receiptNumber'] ?? bill['orderNumber'])})' : 'Order sent! (${shortOrder(bill['receiptNumber'] ?? bill['orderNumber'])})');
    } else {
      _toast(res['error']?.toString() ?? (_sw ? 'Imeshindwa' : 'Order failed'), error: true);
    }
  }

  IconData _categoryIcon(String? category) {
    final lower = (category ?? '').toLowerCase();
    if (lower.contains('food') || lower.contains('chips') || lower.contains('grill')) {
      return Icons.restaurant_rounded;
    }
    if (lower.contains('soft') || lower.contains('soda') || lower.contains('juice')) {
      return Icons.local_cafe_rounded;
    }
    if (lower.contains('wine')) {
      return Icons.wine_bar_rounded;
    }
    return Icons.local_bar_rounded;
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_hub == null) {
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _sw ? 'QR haijatambuliwa au mtandao umekatika.' : 'QR not found or network error.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                ElevatedButton.icon(
                  onPressed: _loadHub,
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: Text(_sw ? 'Jaribu Tena' : 'Retry'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final venueName = (_hub!['venueDisplayName'] ?? 'Lounge').toString();
    final tableLabel = _hub!['tableLabel']?.toString();
    final allowOrder = _hub!['allowGuestOrdering'] == true;
    final menu = ((_hub!['menu'] as List<dynamic>?) ?? [])
        .cast<Map<String, dynamic>>()
        .where((m) => m['isInStock'] == true)
        .toList();

    final cats = <String>['All'];
    for (final m in menu) {
      final c = (m['category'] ?? '').toString();
      if (c.isNotEmpty && !cats.contains(c)) cats.add(c);
    }
    final filteredMenu = menu.where((m) {
      final catOk = _selectedCategory == null || _selectedCategory == 'All' || m['category'] == _selectedCategory;
      final q = _menuSearch.trim().toLowerCase();
      final searchOk = q.isEmpty || m['name'].toString().toLowerCase().contains(q);
      return catOk && searchOk;
    }).toList();
    final cartCount = _guestCart.values.fold<int>(0, (a, b) => a + b);
    final cartTotal = _guestCart.entries.fold<double>(0, (sum, e) {
      final item = menu.where((m) => m['id'].toString() == e.key).firstOrNull;
      final price = (item?['priceTzs'] as num?)?.toDouble() ?? 0;
      return sum + price * e.value;
    });

    return Scaffold(
      backgroundColor: BarClassic.subtleSurface,
      appBar: AppBar(
        backgroundColor: BarClassic.ink,
        foregroundColor: Colors.white,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(venueName, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
            if (tableLabel != null)
              Text('$tableLabel · ${_hub!['zoneName'] ?? ''}', style: const TextStyle(fontSize: 11.5, color: Colors.white70)),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => setState(() => _sw = !_sw),
            child: Text(_sw ? 'EN' : 'SW', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_foundBills.isNotEmpty) ...[
            InkWell(
              onTap: _openBillSheet,
              borderRadius: BorderRadius.circular(12),
              child: Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: AppColors.primaryBlueTint,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.primaryBlue.withValues(alpha: 0.35)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.receipt_long_rounded, color: AppColors.primaryBlue, size: 22),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _sw
                                ? 'Oda Yako: ${shortOrder(_foundBills.first['receiptNumber'] ?? _foundBills.first['orderNumber'])}'
                                : 'Your Order: ${shortOrder(_foundBills.first['receiptNumber'] ?? _foundBills.first['orderNumber'])}',
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: AppColors.primaryBlue),
                          ),
                          Text(
                            _sw
                                ? 'Jumla: ${BarClassic.tzs((_foundBills.first['totalAmountTzs'] as num?)?.toDouble() ?? 0)} · Gusa kuona'
                                : 'Total: ${BarClassic.tzs((_foundBills.first['totalAmountTzs'] as num?)?.toDouble() ?? 0)} · Tap to view',
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded, color: AppColors.primaryBlue),
                  ],
                ),
              ),
            ),
          ],
          // Big Everyday Guest Action Buttons (Visual icons + traffic-light colors)
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: 2.35,
            children: [
              _bigActionCard(
                Icons.notifications_active_rounded,
                _sw ? 'Ita Mhudumu' : 'Call Waiter',
                TrafficLightTone.amber.background,
                TrafficLightTone.amber.foreground,
                () => _pingWaiter('CallWaiter'),
              ),
              _bigActionCard(
                Icons.receipt_long_rounded,
                _sw ? 'Bili Yangu' : 'My Bill',
                AppColors.primaryBlueTint,
                AppColors.primaryBlue,
                _openBillSheet,
              ),
              _bigActionCard(
                Icons.wifi_rounded,
                _sw ? 'Wi-Fi Bure' : 'Free Wi-Fi',
                TrafficLightTone.green.background,
                TrafficLightTone.green.foreground,
                _openWifiSheet,
              ),
              _bigActionCard(
                Icons.card_giftcard_rounded,
                _sw ? 'Zawadi' : 'Rewards',
                TrafficLightTone.green.background,
                TrafficLightTone.green.foreground,
                _openLoyaltySheet,
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 48,
            child: OutlinedButton.icon(
              onPressed: _openFeedbackSheet,
              icon: const Text('😊 😐 😞', style: TextStyle(fontSize: 16)),
              label: Text(_sw ? 'Toa Maoni' : 'Rate Visit'),
            ),
          ),
          const SizedBox(height: 18),

          Text(_sw ? 'Menyu' : 'Menu',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          TextField(
            onChanged: (v) => setState(() => _menuSearch = v),
            decoration: InputDecoration(
              hintText: _sw ? 'Tafuta kinywaji au chakula...' : 'Search drink or food...',
              prefixIcon: const Icon(Icons.search_rounded, size: 20),
              isDense: true,
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: cats.map((c) {
                final active = (_selectedCategory == null && c == 'All') || _selectedCategory == c;
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(c == 'All' ? (_sw ? 'Zote' : 'All') : c),
                    selected: active,
                    onSelected: (_) => setState(() => _selectedCategory = c == 'All' ? null : c),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 10),
          if (!allowOrder)
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: TrafficLightTone.amber.background,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                _sw
                    ? 'Oda kwa QR hazijawashwa eneo hili. Muulize mhudumu kuagiza.'
                    : 'QR ordering is not enabled here. Please ask your waiter to order.',
                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
              ),
            ),
          for (final item in filteredMenu)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: BarClassic.border),
              ),
              child: Row(
                children: [
                  if (item['imageUrl'] != null && item['imageUrl'].toString().isNotEmpty)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.network(
                        item['imageUrl'].toString(),
                        width: 48,
                        height: 48,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => CircleAvatar(
                          radius: 24,
                          backgroundColor: AppColors.primaryBlueTint,
                          child: Icon(_categoryIcon(item['category']?.toString()), size: 26, color: AppColors.primaryBlue),
                        ),
                      ),
                    )
                  else
                    CircleAvatar(
                      radius: 24,
                      backgroundColor: AppColors.primaryBlueTint,
                      child: Icon(_categoryIcon(item['category']?.toString()), size: 26, color: AppColors.primaryBlue),
                    ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(item['name'].toString(), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
                        Text(
                          BarClassic.tzs((item['priceTzs'] as num?)?.toDouble() ?? 0),
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: AppColors.primaryBlue),
                        ),
                        if (item['allergenTags'] != null && item['allergenTags'].toString().isNotEmpty)
                          Text(item['allergenTags'].toString(), style: const TextStyle(fontSize: 11, color: BarClassic.muted)),
                      ],
                    ),
                  ),
                  if (allowOrder)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if ((_guestCart[item['id'].toString()] ?? 0) > 0) ...[
                          IconButton(
                            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                            onPressed: () {
                              final id = item['id'].toString();
                              setState(() {
                                final next = (_guestCart[id] ?? 0) - 1;
                                if (next <= 0) {
                                  _guestCart.remove(id);
                                } else {
                                  _guestCart[id] = next;
                                }
                              });
                            },
                            icon: const Icon(Icons.remove_circle_outline),
                          ),
                          Text('${_guestCart[item['id'].toString()]}', style: const TextStyle(fontWeight: FontWeight.w900)),
                        ],
                        IconButton(
                          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                          onPressed: () {
                            final id = item['id'].toString();
                            setState(() => _guestCart[id] = (_guestCart[id] ?? 0) + 1);
                          },
                          icon: const Icon(Icons.add_circle, color: AppColors.primaryBlue, size: 28),
                        ),
                      ],
                    ),
                ],
              ),
            ),
        ],
      ),
      bottomNavigationBar: _guestCart.isEmpty
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: SizedBox(
                  height: 50,
                  child: ElevatedButton.icon(
                    onPressed: _submitting ? null : _submitGuestOrder,
                    icon: const Icon(Icons.send_rounded),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: TrafficLightTone.green.foreground,
                      foregroundColor: Colors.white,
                    ),
                    label: Text(
                      _submitting
                          ? '...'
                          : (_sw
                              ? 'Agiza Sasa ($cartCount) · ${BarClassic.tzs(cartTotal)}'
                              : 'Order Now ($cartCount) · ${BarClassic.tzs(cartTotal)}'),
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
                    ),
                  ),
                ),
              ),
            ),
    );
  }

  Widget _bigActionCard(IconData icon, String label, Color bg, Color fg, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        constraints: const BoxConstraints(minHeight: 54),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: fg.withValues(alpha: 0.35)),
        ),
        child: Row(
          children: [
            Icon(icon, size: 24, color: fg),
            const SizedBox(width: 8),
            Expanded(
              child: Text(label, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: fg)),
            ),
          ],
        ),
      ),
    );
  }
}
