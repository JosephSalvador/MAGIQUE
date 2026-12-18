import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:magique_bar_ui/magique_bar_ui.dart';
import 'package:magique_core/core/models/bar_models.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_ui/magique_ui.dart';
import '../guest/guest_qr_hub_screen.dart';
import '../utils/bar_qr_pdf_printer.dart';

/// Standalone Bar Guest Database, Loyalty, QR Hub Settings & Promo Offers
/// (Completely separate from Invoice ClientProfile).
class BarGuestsOffersTab extends StatefulWidget {
  final BarWorkspaceSnapshot snapshot;
  final String? fallbackBusinessUnitId;
  final bool isSwahili;
  final bool canManageGuestsAndOffers;
  final Future<void> Function() onRefresh;
  final void Function(String message, {bool isError}) onNotify;

  const BarGuestsOffersTab({
    super.key,
    required this.snapshot,
    this.fallbackBusinessUnitId,
    required this.isSwahili,
    this.canManageGuestsAndOffers = false,
    required this.onRefresh,
    required this.onNotify,
  });

  @override
  State<BarGuestsOffersTab> createState() => _BarGuestsOffersTabState();
}

class _BarGuestsOffersTabState extends State<BarGuestsOffersTab> {
  List<BarGuestProfileModel> _guests = [];
  List<BarOfferVoucherModel> _vouchers = [];
  BarVenueGuestConfigModel? _config;
  bool _loading = true;
  String _segment = 'ALL'; // ALL | BDAY | VIP | INACTIVE
  String _search = '';

  String? get _buId => widget.snapshot.businessUnitId ?? widget.fallbackBusinessUnitId;

  @override
  void initState() {
    super.initState();
    _config = widget.snapshot.guestConfig;
    _loadData();
  }

  Future<void> _loadData() async {
    final buId = _buId;
    if (buId == null) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    if (mounted) setState(() => _loading = true);

    final nowMonth = DateTime.now().month;
    final cfgJson = await ApiService.fetchBarGuestConfig(buId);
    final guestRows = await ApiService.fetchBarGuests(
      businessUnitId: buId,
      search: _search.isEmpty ? null : _search,
      birthdayMonth: _segment == 'BDAY' ? nowMonth : null,
      inactiveDays: _segment == 'INACTIVE' ? 30 : null,
      optInOnly: false,
    );
    final voucherRows = await ApiService.fetchBarVouchers(buId);

    if (!mounted) return;
    setState(() {
      if (cfgJson != null) _config = BarVenueGuestConfigModel.fromJson(cfgJson);
      _guests = (guestRows ?? []).map(BarGuestProfileModel.fromJson).toList();
      if (_segment == 'VIP') {
        _guests = _guests.where((g) => g.totalSpentTzs >= 100000 || g.totalVisits >= 3).toList();
      }
      _vouchers = (voucherRows ?? []).map(BarOfferVoucherModel.fromJson).toList();
      _loading = false;
    });
  }

  Future<void> _openGuestConfigDialog() async {
    final buId = _buId;
    if (buId == null) return;
    final sw = widget.isSwahili;
    final cfg = _config;
    final nameCtrl = TextEditingController(text: cfg?.venueDisplayName ?? 'Magique Lounge');
    final wifiSsidCtrl = TextEditingController(text: cfg?.wifiSsid ?? '');
    final wifiPassCtrl = TextEditingController(text: cfg?.wifiPassword ?? '');
    final lipaCodeCtrl = TextEditingController(text: cfg?.lipaNambaCode ?? '');
    final lipaNameCtrl = TextEditingController(text: cfg?.lipaNambaName ?? '');
    final reviewUrlCtrl = TextEditingController(text: cfg?.googleReviewUrlOrEmpty ?? '');
    final rewardTitleCtrl = TextEditingController(text: cfg?.loyaltyRewardTitle ?? 'Free House Drink');
    int targetStamps = cfg?.loyaltyTargetStamps ?? 9;
    bool allowGuestOrdering = cfg?.allowGuestOrdering ?? false;
    int step = 0;
    String? errorMsg;
    bool submitting = false;

    await MagiqueFormPanel.show<void>(
      context: context,
      width: 540,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => MagiqueStepFormScaffold(
          title: sw ? 'Mipangilio ya QR & Wageni' : 'Guest QR Settings',
          subtitle: sw ? 'Sanidi jina la biashara, malipo na zawadi' : 'Configure venue, payments & loyalty',
          icon: Icons.qr_code_2_rounded,
          steps: sw ? const ['Biashara & Malipo', 'Zawadi & Wi-Fi', 'Tayari'] : const ['Venue & Pay', 'Rewards & Wi-Fi', 'Done'],
          currentStep: step,
          errorMessage: errorMsg,
          isSubmitting: submitting,
          submitLabel: sw ? 'Hifadhi Mipangilio' : 'Save Settings',
          onClose: () => Navigator.pop(ctx),
          onBack: () => setDlg(() {
            errorMsg = null;
            step = (step - 1).clamp(0, 2);
          }),
          onStepTap: (i) => setDlg(() {
            errorMsg = null;
            step = i;
          }),
          onNext: () {
            if (nameCtrl.text.trim().isEmpty) {
              setDlg(() => errorMsg = sw ? 'Weka jina la biashara.' : 'Enter venue name.');
              return;
            }
            setDlg(() {
              errorMsg = null;
              step = 1;
            });
          },
          onSubmit: () async {
            setDlg(() {
              submitting = true;
              errorMsg = null;
            });
            final res = await ApiService.upsertBarGuestConfig(
              businessUnitId: buId,
              venueDisplayName: nameCtrl.text,
              wifiSsid: wifiSsidCtrl.text,
              wifiPassword: wifiPassCtrl.text,
              lipaNambaCode: lipaCodeCtrl.text,
              lipaNambaName: lipaNameCtrl.text,
              googleReviewUrl: reviewUrlCtrl.text,
              loyaltyTargetStamps: targetStamps,
              loyaltyRewardTitle: rewardTitleCtrl.text,
              allowGuestOrdering: allowGuestOrdering,
            );
            setDlg(() => submitting = false);
            if (res['success'] == true) {
              await widget.onRefresh();
              await _loadData();
              setDlg(() => step = 2);
              widget.onNotify(sw ? 'Imehifadhiwa!' : 'Settings saved!');
            } else {
              setDlg(() => errorMsg = res['error']?.toString() ?? (sw ? 'Imeshindwa kuhifadhi' : 'Failed to save'));
            }
          },
          child: step == 0
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: nameCtrl,
                      decoration: InputDecoration(
                        labelText: sw ? 'Jina la Biashara / Ukumbi *' : 'Venue Name *',
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: lipaCodeCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Lipa Namba',
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: lipaNameCtrl,
                            decoration: InputDecoration(
                              labelText: sw ? 'Jina la Lipa' : 'Pay Name',
                              border: const OutlineInputBorder(),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        sw ? 'Ruhusu Oda kwa Simu (QR)' : 'Allow QR Phone Orders',
                        style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                      ),
                      value: allowGuestOrdering,
                      onChanged: (v) => setDlg(() => allowGuestOrdering = v),
                    ),
                  ],
                )
              : step == 1
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextField(
                          controller: rewardTitleCtrl,
                          decoration: InputDecoration(
                            labelText: sw ? 'Zawadi ya Uaminifu' : 'Loyalty Reward Title',
                            border: const OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 12),
                        MagiqueQuickStepper(
                          label: sw ? 'Idadi ya Stempu' : 'Stamp Target',
                          value: targetStamps,
                          min: 3,
                          max: 20,
                          presets: const [5, 6, 8, 9, 10, 12],
                          additivePresets: false,
                          onChanged: (v) => setDlg(() => targetStamps = v),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: wifiSsidCtrl,
                                decoration: InputDecoration(
                                  labelText: sw ? 'Jina la Wi-Fi' : 'Wi-Fi Name',
                                  border: const OutlineInputBorder(),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: TextField(
                                controller: wifiPassCtrl,
                                decoration: InputDecoration(
                                  labelText: sw ? 'Nywila ya Wi-Fi' : 'Wi-Fi Password',
                                  border: const OutlineInputBorder(),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: reviewUrlCtrl,
                          decoration: InputDecoration(
                            labelText: sw ? 'Link ya Google Review' : 'Google Review Link',
                            border: const OutlineInputBorder(),
                          ),
                        ),
                      ],
                    )
                  : MagiqueStepDoneView(
                      title: sw ? 'Mipangilio Imehifadhiwa!' : 'Settings Saved!',
                      summaryItems: [
                        MapEntry(sw ? 'Biashara' : 'Venue', nameCtrl.text.trim()),
                        MapEntry('Lipa Namba', lipaCodeCtrl.text.trim().isEmpty ? '—' : lipaCodeCtrl.text.trim()),
                        MapEntry(sw ? 'Stempu' : 'Stamps', '$targetStamps'),
                      ],
                    ),
        ),
      ),
    );

    nameCtrl.dispose();
    wifiSsidCtrl.dispose();
    wifiPassCtrl.dispose();
    lipaCodeCtrl.dispose();
    lipaNameCtrl.dispose();
    reviewUrlCtrl.dispose();
    rewardTitleCtrl.dispose();
  }

  Future<void> _openAddGuestDialog() async {
    final buId = _buId;
    if (buId == null) return;
    final sw = widget.isSwahili;
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    DateTime? birthdayDate;
    bool optIn = true;
    int step = 0;
    String? errorMsg;
    bool submitting = false;

    await MagiqueFormPanel.show<void>(
      context: context,
      width: 500,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => MagiqueStepFormScaffold(
          title: sw ? 'Sajili Mgeni Mpya' : 'Register Guest',
          subtitle: sw ? 'Ongeza mgeni kwenye mfumo wa uaminifu na ofa' : 'Add guest for loyalty & offers',
          icon: Icons.person_add_alt_1_rounded,
          steps: sw ? const ['Taarifa za Mgeni', 'Ofa & Siku ya Kuzaliwa', 'Tayari'] : const ['Guest Info', 'Offers & Birthday', 'Done'],
          currentStep: step,
          errorMessage: errorMsg,
          isSubmitting: submitting,
          submitLabel: sw ? 'Hifadhi Mgeni' : 'Save Guest',
          onClose: () => Navigator.pop(ctx),
          onBack: () => setDlg(() {
            errorMsg = null;
            step = (step - 1).clamp(0, 2);
          }),
          onStepTap: (i) => setDlg(() {
            errorMsg = null;
            step = i;
          }),
          onNext: () {
            if (nameCtrl.text.trim().isEmpty || phoneCtrl.text.trim().isEmpty) {
              setDlg(() => errorMsg = sw ? 'Weka jina na namba ya simu.' : 'Enter name and phone number.');
              return;
            }
            setDlg(() {
              errorMsg = null;
              step = 1;
            });
          },
          onSubmit: () async {
            setDlg(() {
              submitting = true;
              errorMsg = null;
            });
            final res = await ApiService.upsertBarGuest(
              businessUnitId: buId,
              fullName: nameCtrl.text,
              phoneNumber: phoneCtrl.text,
              email: emailCtrl.text,
              birthdayMonth: birthdayDate?.month,
              birthdayDay: birthdayDate?.day,
              marketingOptIn: optIn,
            );
            setDlg(() => submitting = false);
            if (res['success'] == true) {
              await _loadData();
              setDlg(() => step = 2);
              widget.onNotify(sw ? 'Mgeni amehifadhiwa!' : 'Guest saved!');
            } else {
              setDlg(() => errorMsg = res['error']?.toString() ?? (sw ? 'Imeshindwa' : 'Save failed'));
            }
          },
          child: step == 0
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: nameCtrl,
                      decoration: InputDecoration(
                        labelText: sw ? 'Jina Kamili *' : 'Full Name *',
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: phoneCtrl,
                      keyboardType: TextInputType.phone,
                      decoration: InputDecoration(
                        labelText: sw ? 'Namba ya Simu *' : 'Phone Number *',
                        border: const OutlineInputBorder(),
                      ),
                    ),
                  ],
                )
              : step == 1
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextField(
                          controller: emailCtrl,
                          keyboardType: TextInputType.emailAddress,
                          decoration: InputDecoration(
                            labelText: sw ? 'Barua Pepe (Hiari)' : 'Email (Optional)',
                            border: const OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 14),
                        ActionChip(
                          avatar: const Icon(Icons.cake_outlined, size: 16),
                          label: Text(
                            birthdayDate == null
                                ? (sw ? 'Chagua Siku ya Kuzaliwa (Hiari)' : 'Pick Birthday (Optional)')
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
                              setDlg(() => birthdayDate = picked);
                            }
                          },
                        ),
                        const SizedBox(height: 8),
                        SwitchListTile.adaptive(
                          contentPadding: EdgeInsets.zero,
                          title: Text(sw ? 'Pokea Ofa & Punguzo' : 'Receive Offers', style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                          value: optIn,
                          onChanged: (v) => setDlg(() => optIn = v),
                        ),
                      ],
                    )
                  : MagiqueStepDoneView(
                      title: sw ? 'Mgeni Amesajiliwa!' : 'Guest Registered!',
                      summaryItems: [
                        MapEntry(sw ? 'Jina' : 'Name', nameCtrl.text.trim()),
                        MapEntry(sw ? 'Simu' : 'Phone', phoneCtrl.text.trim()),
                      ],
                    ),
        ),
      ),
    );
    nameCtrl.dispose();
    phoneCtrl.dispose();
    emailCtrl.dispose();
  }

  Future<void> _createOfferForAudience({BarGuestProfileModel? singleGuest}) async {
    final buId = _buId;
    if (buId == null) return;
    final sw = widget.isSwahili;
    final titleCtrl = TextEditingController(
      text: singleGuest != null
          ? 'VIP: ${singleGuest.fullName}'
          : (_segment == 'BDAY' ? 'Birthday Treat' : 'Weekend Offer'),
    );
    final codeCtrl = TextEditingController();
    final valueCtrl = TextEditingController(text: '10000');
    String discountType = 'FixedTzs';

    int step = 0;
    String? errorMsg;
    bool submitting = false;
    String createdCode = '';

    await MagiqueFormPanel.show<void>(
      context: context,
      width: 500,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => MagiqueStepFormScaffold(
          title: sw ? 'Tengeneza Ofa / Vocha' : 'New Offer / Voucher',
          subtitle: sw ? 'Unda vocha ya punguzo kwa wageni' : 'Create discount voucher for guests',
          icon: Icons.local_offer_rounded,
          steps: sw ? const ['Taarifa za Ofa', 'Punguzo', 'Tayari'] : const ['Offer Info', 'Discount', 'Done'],
          currentStep: step,
          errorMessage: errorMsg,
          isSubmitting: submitting,
          submitLabel: sw ? 'Tengeneza Ofa' : 'Create Offer',
          onClose: () => Navigator.pop(ctx),
          onBack: () => setDlg(() {
            errorMsg = null;
            step = (step - 1).clamp(0, 2);
          }),
          onStepTap: (i) => setDlg(() {
            errorMsg = null;
            step = i;
          }),
          onNext: () {
            if (titleCtrl.text.trim().isEmpty) {
              setDlg(() => errorMsg = sw ? 'Weka jina la ofa.' : 'Enter offer title.');
              return;
            }
            setDlg(() {
              errorMsg = null;
              step = 1;
            });
          },
          onSubmit: () async {
            setDlg(() {
              submitting = true;
              errorMsg = null;
            });
            final res = await ApiService.createBarVoucher(
              businessUnitId: buId,
              barGuestProfileId: singleGuest?.id,
              voucherCode: codeCtrl.text,
              title: titleCtrl.text,
              discountType: discountType,
              discountValue: double.tryParse(valueCtrl.text.trim()) ?? 0,
            );
            setDlg(() => submitting = false);
            if (res['success'] == true) {
              createdCode = (res['data']?['voucherCode'] ?? '').toString();
              final msg = '${titleCtrl.text.trim()} @ ${_config?.venueDisplayName ?? "Lounge"} · Code: $createdCode';
              await Clipboard.setData(ClipboardData(text: msg));
              await _loadData();
              setDlg(() => step = 2);
              widget.onNotify(sw ? 'Vocha $createdCode imeundwa!' : 'Voucher $createdCode created!');
            } else {
              setDlg(() => errorMsg = res['error']?.toString() ?? (sw ? 'Imeshindwa' : 'Failed to create'));
            }
          },
          child: step == 0
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: titleCtrl,
                      decoration: InputDecoration(
                        labelText: sw ? 'Jina la Ofa *' : 'Offer Title *',
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: codeCtrl,
                      decoration: InputDecoration(
                        labelText: sw ? 'Kodi ya Vocha (Hiari - itatengenezwa yenyewe)' : 'Code (Optional - auto-generated)',
                        border: const OutlineInputBorder(),
                      ),
                    ),
                  ],
                )
              : step == 1
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        DropdownButtonFormField<String>(
                          value: discountType,
                          decoration: InputDecoration(
                            labelText: sw ? 'Aina ya Punguzo' : 'Discount Type',
                            border: const OutlineInputBorder(),
                          ),
                          items: [
                            DropdownMenuItem(value: 'FixedTzs', child: Text(sw ? 'Punguzo TZS' : 'TZS Off')),
                            DropdownMenuItem(value: 'PercentOff', child: Text(sw ? 'Asilimia %' : '% Off')),
                            DropdownMenuItem(value: 'FreeDrink', child: Text(sw ? 'Kinywaji Bure' : 'Free Drink')),
                          ],
                          onChanged: (v) {
                            if (v != null) setDlg(() => discountType = v);
                          },
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: valueCtrl,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: discountType == 'PercentOff' ? 'Asilimia (%)' : 'Kiasi (TZS)',
                            border: const OutlineInputBorder(),
                          ),
                        ),
                      ],
                    )
                  : MagiqueStepDoneView(
                      title: sw ? 'Vocha Imeundwa!' : 'Voucher Created!',
                      subtitle: sw ? 'Kodi imenakiliwa kwenye clipboard.' : 'Code copied to clipboard.',
                      summaryItems: [
                        MapEntry(sw ? 'Ofa' : 'Offer', titleCtrl.text.trim()),
                        MapEntry(sw ? 'Kodi' : 'Code', createdCode.isEmpty ? '—' : createdCode),
                      ],
                    ),
        ),
      ),
    );
    titleCtrl.dispose();
    codeCtrl.dispose();
    valueCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sw = widget.isSwahili;
    final cfg = _config;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. VENUE QR HUB & PRINT BAR
        BarClassic.card(
          padding: const EdgeInsets.all(16),
          child: Wrap(
            spacing: 12,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    cfg?.venueDisplayName ?? 'Magique Lounge',
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: BarClassic.ink),
                  ),
                  Text(
                    'Lipa: ${cfg?.lipaNambaCode ?? '—'} · ${sw ? 'Stempu' : 'Stamps'}: ${cfg?.loyaltyTargetStamps ?? 9}',
                    style: const TextStyle(fontSize: 12, color: BarClassic.muted),
                  ),
                ],
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (widget.canManageGuestsAndOffers)
                    OutlinedButton.icon(
                      onPressed: _openGuestConfigDialog,
                      icon: const Icon(Icons.settings_outlined, size: 16),
                      label: Text(sw ? 'Mipangilio' : 'Settings'),
                    ),
                  OutlinedButton.icon(
                    onPressed: () => BarQrPdfPrinter.printTableQrPack(snapshot: widget.snapshot, isSwahili: sw),
                    icon: const Icon(Icons.qr_code_2_rounded, size: 16),
                    label: Text(sw ? 'Chapa QR' : 'Print QR'),
                  ),
                  if (cfg != null && cfg.venueQrToken.isNotEmpty)
                    ElevatedButton.icon(
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => GuestQrHubScreen(qrToken: cfg.venueQrToken)),
                        );
                      },
                      icon: const Icon(Icons.phone_iphone_rounded, size: 16),
                      style: ElevatedButton.styleFrom(backgroundColor: AppColors.primaryBlue, foregroundColor: Colors.white),
                      label: Text(sw ? 'Ukurasa wa Mgeni' : 'Guest View'),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 2. AUDIENCE FILTERS & ACTIONS
        BarClassic.card(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      sw ? 'Wageni (${_guests.length})' : 'Guests (${_guests.length})',
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: BarClassic.ink),
                    ),
                  ),
                  if (widget.canManageGuestsAndOffers) ...[
                    OutlinedButton.icon(
                      onPressed: () => _createOfferForAudience(),
                      icon: const Icon(Icons.local_offer_outlined, size: 16),
                      label: Text(sw ? 'Ofa Mpya' : 'New Offer'),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton.icon(
                      onPressed: _openAddGuestDialog,
                      icon: const Icon(Icons.person_add_alt_1_rounded, size: 16),
                      style: ElevatedButton.styleFrom(backgroundColor: BarClassic.ink, foregroundColor: Colors.white),
                      label: Text(sw ? '+ Mgeni' : '+ Guest'),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final seg in [
                    ('ALL', sw ? 'Wote' : 'All'),
                    ('BDAY', sw ? 'Kuzaliwa' : 'Birthdays'),
                    ('VIP', 'VIP'),
                    ('INACTIVE', sw ? 'Hawajaja' : 'Inactive'),
                  ])
                    ChoiceChip(
                      label: Text(seg.$2, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
                      selected: _segment == seg.$1,
                      onSelected: (_) {
                        setState(() => _segment = seg.$1);
                        _loadData();
                      },
                    ),
                  SizedBox(
                    width: 220,
                    child: TextField(
                      onChanged: (v) {
                        _search = v;
                        _loadData();
                      },
                      decoration: InputDecoration(
                        hintText: sw ? 'Tafuta jina...' : 'Search guest...',
                        prefixIcon: const Icon(Icons.search_rounded, size: 16),
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              if (_loading)
                const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()))
              else if (_guests.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Center(
                    child: Text(
                      sw ? 'Hakuna wageni bado.' : 'No guests yet.',
                      style: const TextStyle(fontSize: 12.5, color: BarClassic.muted),
                    ),
                  ),
                )
              else
                Column(
                  children: _guests.map((g) {
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: BarClassic.subtleSurface,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: BarClassic.border),
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 18,
                            backgroundColor: AppColors.primaryBlueTint,
                            child: Text(
                              g.fullName.isNotEmpty ? g.fullName[0].toUpperCase() : 'G',
                              style: const TextStyle(fontWeight: FontWeight.w900, color: AppColors.primaryBlue),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 4,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    Text(
                                      '${g.fullName} · ${g.phoneNumber}',
                                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: BarClassic.ink),
                                    ),
                                    Builder(builder: (_) {
                                      final isVip = g.totalVisits >= 5 || g.totalSpentTzs >= 200000;
                                      final isRegular = !isVip && g.totalVisits >= 2;
                                      final label = isVip
                                          ? '👑 VIP'
                                          : isRegular
                                              ? (sw ? '⭐ Kawaida' : '⭐ Regular')
                                              : (sw ? '🆕 Mpya' : '🆕 New');
                                      final tone = isVip
                                          ? TrafficLightTone.amber
                                          : TrafficLightTone.green;
                                      return MagiqueStatusBadge.trafficLight(status: label, tone: tone);
                                    }),
                                    if (g.birthdayMonth == DateTime.now().month)
                                      MagiqueStatusBadge.trafficLight(
                                        status: sw ? '🎂 Kuzaliwa' : '🎂 Birthday',
                                        tone: TrafficLightTone.amber,
                                      ),
                                  ],
                                ),
                                Text(
                                  '${g.totalVisits} · ${BarClassic.tzs(g.totalSpentTzs)} · ${g.stampCount} ${sw ? 'stempu' : 'stamps'}'
                                  '${g.birthdayMonth != null ? ' · ${g.birthdayDay ?? 1}/${g.birthdayMonth}' : ''}',
                                  style: const TextStyle(fontSize: 11.5, color: BarClassic.muted),
                                ),
                              ],
                            ),
                          ),
                          OutlinedButton(
                            onPressed: () => _createOfferForAudience(singleGuest: g),
                            child: Text(sw ? 'Zawadi' : 'Gift'),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 3. ACTIVE VOUCHERS & RECENT FEEDBACK
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: BarClassic.card(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    BarClassic.sectionLabel(sw ? 'Vocha' : 'Vouchers'),
                    if (_vouchers.isEmpty)
                      Text(
                        sw ? 'Hakuna vocha bado.' : 'No vouchers yet.',
                        style: const TextStyle(fontSize: 12, color: BarClassic.muted),
                      )
                    else
                      ..._vouchers.take(8).map((v) => Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    '${v.voucherCode} · ${v.title}',
                                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                                  ),
                                ),
                                MagiqueStatusBadge.trafficLight(
                                  status: v.isRedeemed
                                      ? (sw ? 'Imetumika' : 'Used')
                                      : (sw ? 'Hai' : 'Active'),
                                  tone: v.isRedeemed ? TrafficLightTone.amber : TrafficLightTone.green,
                                ),
                              ],
                            ),
                          )),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: BarClassic.card(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    BarClassic.sectionLabel(sw ? 'Maoni' : 'Feedback'),
                    if (widget.snapshot.recentFeedback.isEmpty)
                      Text(
                        sw ? 'Hakuna maoni bado.' : 'No feedback yet.',
                        style: const TextStyle(fontSize: 12, color: BarClassic.muted),
                      )
                    else
                      ...widget.snapshot.recentFeedback.take(8).map((f) {
                        final emoji = f.rating == 3 ? '😊' : (f.rating == 2 ? '😐' : '😞');
                        final tone = f.rating == 3
                            ? TrafficLightTone.green
                            : (f.rating == 2 ? TrafficLightTone.amber : TrafficLightTone.red);
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(4),
                                decoration: BoxDecoration(
                                  color: tone.background,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(emoji, style: const TextStyle(fontSize: 16)),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  '${f.tableLabel ?? 'Guest'}: ${f.comment ?? (f.rating == 3 ? (sw ? 'Nzuri' : 'Great') : '—')}',
                                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                                ),
                              ),
                              if (!f.acknowledged)
                                TextButton(
                                  onPressed: () async {
                                    await ApiService.acknowledgeBarFeedback(f.id);
                                    await widget.onRefresh();
                                  },
                                  child: Text(sw ? 'Sawa' : 'Done'),
                                ),
                            ],
                          ),
                        );
                      }),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

extension on BarVenueGuestConfigModel {
  String get googleReviewUrlOrEmpty => googleReviewUrl ?? '';
}
