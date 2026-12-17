import 'package:flutter/material.dart';
import 'package:magique_core/core/models/invoice_models.dart';
import 'package:magique_hardware/services/hardware_scanner_service.dart';
import 'package:magique_core/core/state/invoice_state.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ui/core/theme/tokens/design_tokens.dart';
import 'package:magique_ui/core/utils/responsive.dart';
import 'package:magique_ui/shared/design_system/magique_ui_components.dart';
import 'package:magique_ui/shared/widgets/unsaved_changes_guard.dart';
import 'direct_receipt_print_dialog.dart';

/// Fast 30-Second Invoice Builder with Live Split Preview.
class InvoiceBuilderView extends StatefulWidget {
  final InvoiceState state;
  final VoidCallback? onInvoiceCreated;
  final Invoice? editingInvoice;
  final Invoice? duplicateFromInvoice;
  final ClientProfile? preselectedClient;

  const InvoiceBuilderView({
    super.key,
    required this.state,
    this.onInvoiceCreated,
    this.editingInvoice,
    this.duplicateFromInvoice,
    this.preselectedClient,
  });

  @override
  State<InvoiceBuilderView> createState() => _InvoiceBuilderViewState();
}

class _InvoiceBuilderViewState extends State<InvoiceBuilderView> {
  bool _isWalkInClient = false;
  bool _showMoreDetails = false;

  String? _selectedClientId;
  final TextEditingController _walkInNameController = TextEditingController();
  final TextEditingController _walkInTinController = TextEditingController();
  final TextEditingController _walkInAddressController = TextEditingController();

  final TextEditingController _notesController = TextEditingController();
  final TextEditingController _poNumberController = TextEditingController();
  final TextEditingController _barcodeGunController = TextEditingController();
  final TextEditingController _exchangeRateController = TextEditingController(text: '1.0');

  // Interactive Line-Item Composer Controllers
  final TextEditingController _itemDescController = TextEditingController();
  int _itemQty = 1;
  final TextEditingController _itemPriceController = TextEditingController();
  final TextEditingController _itemDiscountController = TextEditingController();
  bool _itemApplyVat = true;
  int? _editingLineIndex;

  String _currencyCode = 'TZS';
  late DateTime _dueDate;
  int _selectedTermDays = 14;
  final List<InvoiceLineItem> _items = [];

  bool get _isEditing => widget.editingInvoice != null;

  static const Map<String, double> _defaultFxRates = {
    'TZS': 1.0,
    'USD': 2650.0,
    'EUR': 2850.0,
    'GBP': 3350.0,
  };

  @override
  void initState() {
    super.initState();
    _dueDate = DateTime.now().add(const Duration(days: 14));
    _hydrateInitialContext();

    HardwareScannerService.instance.registerListener(
      'invoice_builder_scanner',
      _handleHardwareScan,
    );
  }

  void _hydrateInitialContext() {
    final seed = widget.editingInvoice ?? widget.duplicateFromInvoice;
    if (seed != null) {
      if (seed.registeredClient != null) {
        _isWalkInClient = false;
        _selectedClientId = seed.registeredClient!.id;
      } else {
        _isWalkInClient = true;
        _walkInNameController.text = seed.walkInClientName ?? '';
        _walkInTinController.text = seed.walkInClientTin ?? '';
        _walkInAddressController.text = seed.walkInClientAddress ?? '';
      }
      _currencyCode = seed.currencyCode;
      _exchangeRateController.text = seed.exchangeRate.toString();
      _poNumberController.text = seed.clientPoNumber ?? '';
      _notesController.text = seed.notes ?? '';
      _dueDate = widget.editingInvoice != null
          ? seed.dueDate
          : DateTime.now().add(const Duration(days: 14));
      _selectedTermDays = _dueDate.difference(DateTime.now()).inDays.clamp(0, 365);
      _items
        ..clear()
        ..addAll(seed.items.map((it) => it.copyWith()));
      return;
    }

    if (widget.preselectedClient != null) {
      _isWalkInClient = false;
      _selectedClientId = widget.preselectedClient!.id;
    } else if (widget.state.clients.isNotEmpty) {
      _selectedClientId = widget.state.clients.first.id;
    }
  }

  @override
  void didUpdateWidget(covariant InvoiceBuilderView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.editingInvoice?.id != oldWidget.editingInvoice?.id ||
        widget.duplicateFromInvoice?.id != oldWidget.duplicateFromInvoice?.id ||
        widget.preselectedClient?.id != oldWidget.preselectedClient?.id) {
      _hydrateInitialContext();
    }
  }

  @override
  void dispose() {
    HardwareScannerService.instance.unregisterListener('invoice_builder_scanner');
    _walkInNameController.dispose();
    _walkInTinController.dispose();
    _walkInAddressController.dispose();
    _notesController.dispose();
    _poNumberController.dispose();
    _barcodeGunController.dispose();
    _exchangeRateController.dispose();
    _itemDescController.dispose();
    _itemPriceController.dispose();
    _itemDiscountController.dispose();
    super.dispose();
  }

  void _handleHardwareScan(String barcode) {
    final sw = widget.state.appState.isSwahili;
    _addItemFromBarcode(barcode);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.qr_code_scanner, color: Colors.white, size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: Text(sw ? 'Imeongezwa: "$barcode"' : 'Added "$barcode"'),
            ),
          ],
        ),
        backgroundColor: AppColors.primaryBlue,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _addItemFromBarcode(String barcode) {
    final clean = barcode.trim();
    if (clean.isEmpty) return;
    final sw = widget.state.appState.isSwahili;

    setState(() {
      final existingIndex = _items.indexWhere(
        (i) => i.id == clean || i.description.contains(clean),
      );
      if (existingIndex >= 0) {
        final existing = _items[existingIndex];
        _items[existingIndex] = InvoiceLineItem(
          id: existing.id,
          description: existing.description,
          quantity: existing.quantity + 1,
          unitPrice: existing.unitPrice,
          applyVat: existing.applyVat,
        );
      } else {
        _items.add(
          InvoiceLineItem(
            id: clean,
            description: sw ? 'Bidhaa [$clean]' : 'Item [$clean]',
            quantity: 1,
            unitPrice: 250000,
            applyVat: true,
          ),
        );
      }
    });
  }

  void _addComposedLineItem() {
    final sw = widget.state.appState.isSwahili;
    final desc = _itemDescController.text.trim();
    final qty = _itemQty;
    final price = double.tryParse(
          _itemPriceController.text.trim().replaceAll(',', ''),
        ) ??
        0.0;
    final discount = double.tryParse(
          _itemDiscountController.text.trim().replaceAll(',', ''),
        ) ??
        0.0;

    if (desc.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            sw ? 'Andika jina la bidhaa' : 'Enter item name',
          ),
          backgroundColor: AppColors.warningAmber,
        ),
      );
      return;
    }

    final safeQty = qty.clamp(1, 99999);
    final safePrice = price < 0 ? 0.0 : price;
    final maxDiscount = safeQty * safePrice;
    final safeDiscount = discount.clamp(0.0, maxDiscount);

    setState(() {
      final newItem = InvoiceLineItem(
        id: _editingLineIndex != null
            ? _items[_editingLineIndex!].id
            : DateTime.now().microsecondsSinceEpoch.toString(),
        description: desc,
        quantity: safeQty,
        unitPrice: safePrice,
        applyVat: _itemApplyVat,
        discount: safeDiscount,
      );
      if (_editingLineIndex != null) {
        _items[_editingLineIndex!] = newItem;
        _editingLineIndex = null;
      } else {
        _items.add(newItem);
      }
      _itemDescController.clear();
      _itemQty = 1;
      _itemPriceController.clear();
      _itemDiscountController.clear();
    });
  }

  void _startEditingLineItem(int index) {
    final item = _items[index];
    setState(() {
      _editingLineIndex = index;
      _itemDescController.text = item.description;
      _itemQty = item.quantity;
      _itemPriceController.text = item.unitPrice.toStringAsFixed(0);
      _itemDiscountController.text = item.discount > 0 ? item.discount.toStringAsFixed(0) : '';
      _itemApplyVat = item.applyVat;
    });
  }

  void _cancelEditingLineItem() {
    setState(() {
      _editingLineIndex = null;
      _itemDescController.clear();
      _itemQty = 1;
      _itemPriceController.clear();
      _itemDiscountController.clear();
    });
  }

  void _addPresetItem(String description, double defaultPriceTzs) {
    final fxRate = double.tryParse(_exchangeRateController.text.trim()) ?? (_defaultFxRates[_currencyCode] ?? 1.0);
    setState(() {
      _items.add(
        InvoiceLineItem(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          description: description,
          quantity: 1,
          unitPrice: _currencyCode == 'TZS'
              ? defaultPriceTzs
              : (defaultPriceTzs / (fxRate > 0 ? fxRate : 2650.0)).roundToDouble(),
          applyVat: true,
        ),
      );
    });
  }

  void _updateItemQuantity(int index, int delta) {
    final item = _items[index];
    final nextQty = item.quantity + delta;
    setState(() {
      if (nextQty <= 0) {
        _items.removeAt(index);
        if (_editingLineIndex == index) _cancelEditingLineItem();
      } else {
        _items[index] = item.copyWith(quantity: nextQty);
      }
    });
  }

  void _toggleItemVat(int index) {
    final item = _items[index];
    setState(() {
      _items[index] = item.copyWith(applyVat: !item.applyVat);
    });
  }

  double get subtotal => _items.fold(0, (sum, i) => sum + i.subtotal);
  double get totalDiscount => _items.fold(0, (sum, i) => sum + i.effectiveDiscount);
  double get vatTotal => _items.fold(0, (sum, i) => sum + i.vatAmount);
  double get grandTotal => subtotal + vatTotal;
  double get _exchangeRate =>
      _currencyCode == 'TZS' ? 1.0 : (double.tryParse(_exchangeRateController.text.trim()) ?? (_defaultFxRates[_currencyCode] ?? 1.0));

  String _formatAmount(double amount) {
    return _currencyCode == 'TZS'
        ? formatTzs(amount)
        : '$_currencyCode ${amount.toStringAsFixed(2)}';
  }

  bool get _hasUnsavedChanges =>
      _items.isNotEmpty ||
      _walkInNameController.text.trim().isNotEmpty ||
      _notesController.text.trim().isNotEmpty ||
      _poNumberController.text.trim().isNotEmpty ||
      _itemDescController.text.trim().isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final isMobile = Responsive.isMobile(context);
    final sw = widget.state.appState.isSwahili;

    return MagiqueUnsavedChangesGuard(
      hasUnsavedChanges: _hasUnsavedChanges,
      isSwahili: sw,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
        // Context & Scanner Strip
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: AppColors.cardSurface,
            borderRadius: AppRadius.radiusLg,
            border: Border.all(color: AppColors.borderLight),
          ),
          child: Wrap(
            spacing: 12,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: AppColors.primaryBlueTint,
                      borderRadius: AppRadius.radiusMd,
                    ),
                    child: const Icon(
                      Icons.domain_rounded,
                      size: 16,
                      color: AppColors.primaryBlue,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Text(
                      widget.state.activeBusinessUnitName,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13.5,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
              MagiqueStatusBadge.trafficLight(
                status: sw ? 'Skani Tayari' : 'Scanner Ready',
                tone: TrafficLightTone.green,
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Editing Context Banner
        if (_isEditing) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.primaryBlueTint,
              borderRadius: AppRadius.radiusMd,
              border: Border.all(color: AppColors.primaryBlue.withValues(alpha: 0.35)),
            ),
            child: Row(
              children: [
                const Icon(Icons.edit_document, size: 18, color: AppColors.primaryBlue),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '${widget.editingInvoice!.invoiceNumber} · ${widget.editingInvoice!.formattedStatus}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 12.5,
                      color: AppColors.primaryBlueDark,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],

        // SPLIT COMPOSER: Steps 1-3 Left + Live Preview Right on Desktop
        LayoutBuilder(
          builder: (context, constraints) {
            final composer = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
        // STEP 01: CLIENT & DUE DATE
        Card(
          child: Padding(
            padding: EdgeInsets.all(isMobile ? 16 : 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 12,
                  runSpacing: 6,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _buildStepHeader(
                      stepNumber: '1',
                      title: sw ? 'Mteja & Muda' : 'Client & Due Date',
                    ),
                    if (!_isEditing)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            sw ? 'Mteja Mpya' : 'Walk-in',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          Switch(
                            value: _isWalkInClient,
                            onChanged: (val) => setState(() => _isWalkInClient = val),
                          ),
                        ],
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                if (!_isWalkInClient) ...[
                  if (widget.state.clients.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.subtleSurface,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppColors.borderLight),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.person_add_alt_1_rounded, size: 18, color: AppColors.primaryBlue),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              sw ? 'Hakuna wateja' : 'No saved clients',
                              style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                            ),
                          ),
                          if (!_isEditing)
                            TextButton(
                              onPressed: () => setState(() => _isWalkInClient = true),
                              style: TextButton.styleFrom(minimumSize: const Size(0, 48)),
                              child: Text(
                                sw ? 'Mteja Mpya' : 'Use Walk-in',
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                              ),
                            ),
                        ],
                      ),
                    )
                  else ...[
                    DropdownButtonFormField<String>(
                      value: widget.state.clients.any((c) => c.id == _selectedClientId)
                          ? _selectedClientId
                          : null,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: sw ? 'Chagua Mteja' : 'Select Client',
                        prefixIcon: const Icon(Icons.business_rounded, size: 18),
                      ),
                      items: widget.state.clients
                          .map((c) => DropdownMenuItem(
                                value: c.id,
                                child: Text(
                                  c.name,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ))
                          .toList(),
                      onChanged: _isEditing ? null : (val) => setState(() => _selectedClientId = val),
                    ),
                    _buildSelectedClientCreditBanner(sw),
                  ],
                ] else ...[
                  TextField(
                    controller: _walkInNameController,
                    enabled: !_isEditing,
                    decoration: InputDecoration(
                      labelText: sw ? 'Jina la Mteja *' : 'Client Name *',
                      prefixIcon: const Icon(Icons.person_outline_rounded, size: 18),
                    ),
                  ),
                ],
                const SizedBox(height: 12),

                // Quick Due-Day Preset Chips
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      sw ? 'Mwisho:' : 'Due:',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textMuted,
                      ),
                    ),
                    for (final days in [0, 7, 14, 30])
                      ChoiceChip(
                        showCheckmark: false,
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        label: Text(
                          days == 0
                              ? (sw ? 'Leo' : 'Today')
                              : (sw ? 'Siku $days' : '${days}d'),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: _selectedTermDays == days ? Colors.white : AppColors.textPrimary,
                          ),
                        ),
                        selected: _selectedTermDays == days,
                        selectedColor: AppColors.primaryBlue,
                        onSelected: (_) {
                          setState(() {
                            _selectedTermDays = days;
                            _dueDate = DateTime.now().add(Duration(days: days));
                          });
                        },
                      ),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: _dueDate,
                          firstDate: DateTime(2020),
                          lastDate: DateTime(2035),
                        );
                        if (picked != null && mounted) {
                          setState(() {
                            _dueDate = picked;
                            _selectedTermDays = picked.difference(DateTime.now()).inDays;
                          });
                        }
                      },
                      icon: const Icon(Icons.calendar_today_rounded, size: 14),
                      label: Text(
                        _dueDate.toString().split(' ')[0],
                        style: AppTypography.tabularStyle(fontSize: 12, fontWeight: FontWeight.w700),
                      ),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 44),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => setState(() => _showMoreDetails = !_showMoreDetails),
                    icon: Icon(
                      _showMoreDetails ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                      size: 18,
                    ),
                    label: Text(
                      sw ? 'Maelezo Zaidi' : 'More Details',
                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                    ),
                    style: TextButton.styleFrom(
                      minimumSize: const Size(0, 44),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                  ),
                ),

                if (_showMoreDetails) ...[
                  const SizedBox(height: 8),
                  if (_isWalkInClient) ...[
                    ResponsiveGrid(
                      desktopColumns: 2,
                      tabletColumns: 2,
                      mobileColumns: 1,
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        TextField(
                          controller: _walkInTinController,
                          enabled: !_isEditing,
                          decoration: InputDecoration(
                            labelText: sw ? 'TIN (Hiari)' : 'TIN (Optional)',
                          ),
                        ),
                        TextField(
                          controller: _walkInAddressController,
                          enabled: !_isEditing,
                          decoration: InputDecoration(
                            labelText: sw ? 'Anwani (Hiari)' : 'Address (Optional)',
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                  ],
                  ResponsiveGrid(
                    desktopColumns: _currencyCode != 'TZS' ? 3 : 2,
                    tabletColumns: 2,
                    mobileColumns: 1,
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      DropdownButtonFormField<String>(
                        value: _currencyCode,
                        decoration: InputDecoration(
                          labelText: sw ? 'Sarafu' : 'Currency',
                        ),
                        items: ['TZS', 'USD', 'EUR', 'GBP']
                            .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                            .toList(),
                        onChanged: _isEditing
                            ? null
                            : (val) {
                                final next = val ?? 'TZS';
                                setState(() {
                                  _currencyCode = next;
                                  _exchangeRateController.text =
                                      (_defaultFxRates[next] ?? 1.0).toStringAsFixed(next == 'TZS' ? 1 : 0);
                                });
                              },
                      ),
                      if (_currencyCode != 'TZS')
                        TextField(
                          controller: _exchangeRateController,
                          enabled: !_isEditing,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          style: AppTypography.tabularStyle(fontSize: 13),
                          decoration: InputDecoration(
                            labelText: sw ? 'Kiwango (1 $_currencyCode)' : 'FX Rate (1 $_currencyCode)',
                          ),
                          onChanged: (_) => setState(() {}),
                        ),
                      TextField(
                        controller: _poNumberController,
                        decoration: InputDecoration(
                          labelText: sw ? 'Namba ya PO' : 'PO #',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _notesController,
                    maxLines: 2,
                    decoration: InputDecoration(
                      labelText: sw ? 'Maelezo' : 'Notes',
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),

        // STEP 02: LINE ITEMS
        Card(
          child: Padding(
            padding: EdgeInsets.all(isMobile ? 16 : 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: _buildStepHeader(
                        stepNumber: '2',
                        title: sw ? 'Bidhaa & Huduma' : 'Items',
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: AppColors.subtleSurface,
                        borderRadius: AppRadius.radiusPill,
                        border: Border.all(color: AppColors.borderLight),
                      ),
                      child: Text(
                        '${_items.length} ${sw ? "vipengele" : "items"}',
                        style: AppTypography.tabularStyle(
                          color: AppColors.textSecondary,
                          fontWeight: FontWeight.w700,
                          fontSize: 11.5,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Quick Add Presets
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      sw ? 'Haraka:' : 'Quick Add:',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textMuted,
                      ),
                    ),
                    _presetChip(
                      label: '+ Media (1.5M)',
                      onTap: () => _addPresetItem('Media Production', 1500000),
                    ),
                    _presetChip(
                      label: sw ? '+ Sauti (2.5M)' : '+ Sound (2.5M)',
                      onTap: () => _addPresetItem('Sound & PA System', 2500000),
                    ),
                    _presetChip(
                      label: sw ? '+ Taa (1.2M)' : '+ Lights (1.2M)',
                      onTap: () => _addPresetItem('Stage Lighting', 1200000),
                    ),
                    _presetChip(
                      label: '+ VIP (850k)',
                      onTap: () => _addPresetItem('VIP Package', 850000),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Fast Item Composer
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: _editingLineIndex != null ? AppColors.primaryBlueTint.withValues(alpha: 0.45) : AppColors.subtleSurface,
                    borderRadius: AppRadius.radiusMd,
                    border: Border.all(
                      color: _editingLineIndex != null ? AppColors.primaryBlue.withValues(alpha: 0.45) : AppColors.borderLight,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ResponsiveGrid(
                        desktopColumns: 3,
                        tabletColumns: 2,
                        mobileColumns: 1,
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          TextField(
                            controller: _itemDescController,
                            style: const TextStyle(fontSize: 13),
                            decoration: InputDecoration(
                              labelText: sw ? 'Jina la Bidhaa *' : 'Item Name *',
                              hintText: sw ? 'mf. Kipaza Sauti' : 'e.g. Microphone',
                              isDense: true,
                              filled: true,
                              fillColor: Colors.white,
                            ),
                            onSubmitted: (_) => _addComposedLineItem(),
                          ),
                          TextField(
                            controller: _itemPriceController,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            style: AppTypography.tabularStyle(fontSize: 13),
                            decoration: InputDecoration(
                              labelText: '${sw ? "Bei" : "Price"} ($_currencyCode) *',
                              hintText: '250000',
                              isDense: true,
                              filled: true,
                              fillColor: Colors.white,
                            ),
                            onSubmitted: (_) => _addComposedLineItem(),
                          ),
                          MagiqueQuickStepper(
                            value: _itemQty,
                            min: 1,
                            label: sw ? 'Idadi' : 'Qty',
                            onChanged: (next) => setState(() => _itemQty = next),
                          ),
                        ],
                      ),
                      if (_showMoreDetails || _editingLineIndex != null) ...[
                        const SizedBox(height: 10),
                        TextField(
                          controller: _itemDiscountController,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          style: AppTypography.tabularStyle(fontSize: 13),
                          decoration: InputDecoration(
                            labelText: '${sw ? "Punguzo" : "Discount"} ($_currencyCode)',
                            hintText: '0',
                            isDense: true,
                            filled: true,
                            fillColor: Colors.white,
                          ),
                          onSubmitted: (_) => _addComposedLineItem(),
                        ),
                      ],
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 12,
                        runSpacing: 8,
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          InkWell(
                            onTap: () => setState(() => _itemApplyVat = !_itemApplyVat),
                            borderRadius: BorderRadius.circular(6),
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(minHeight: 44),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    _itemApplyVat
                                        ? Icons.check_box_rounded
                                        : Icons.check_box_outline_blank_rounded,
                                    size: 20,
                                    color: _itemApplyVat ? AppColors.primaryBlue : AppColors.textMuted,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    sw ? 'VAT 18%' : '18% VAT',
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (_editingLineIndex != null) ...[
                                TextButton(
                                  onPressed: _cancelEditingLineItem,
                                  style: TextButton.styleFrom(minimumSize: const Size(0, 48)),
                                  child: Text(sw ? 'Ghairi' : 'Cancel'),
                                ),
                                const SizedBox(width: 6),
                              ],
                              ElevatedButton.icon(
                                onPressed: _addComposedLineItem,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.primaryBlue,
                                  foregroundColor: Colors.white,
                                  minimumSize: const Size(0, 48),
                                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                ),
                                icon: Icon(_editingLineIndex != null ? Icons.check_rounded : Icons.add_rounded, size: 18),
                                label: Text(
                                  _editingLineIndex != null
                                      ? (sw ? 'Sasisha' : 'Update')
                                      : (sw ? 'Ongeza' : 'Add Item'),
                                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),

                // Barcode Gun Input Row
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.borderLight),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.barcode_reader, size: 18, color: AppColors.primaryBlue),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _barcodeGunController,
                          decoration: InputDecoration(
                            hintText: sw ? 'Skani stika...' : 'Scan barcode...',
                            hintStyle: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                            border: InputBorder.none,
                            isDense: true,
                          ),
                          onSubmitted: (val) {
                            if (val.trim().isNotEmpty) {
                              _addItemFromBarcode(val);
                              _barcodeGunController.clear();
                            }
                          },
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.add_circle_outline_rounded, color: AppColors.primaryBlue, size: 20),
                        onPressed: () {
                          if (_barcodeGunController.text.trim().isNotEmpty) {
                            _addItemFromBarcode(_barcodeGunController.text);
                            _barcodeGunController.clear();
                          }
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // Added Line Items List
                if (_items.isEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppColors.subtleSurface,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppColors.borderLight),
                    ),
                    child: Column(
                      children: [
                        const Icon(Icons.post_add_rounded, size: 28, color: AppColors.textMuted),
                        const SizedBox(height: 6),
                        Text(
                          sw ? 'Hakuna bidhaa' : 'No items yet',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 12.5,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  for (int idx = 0; idx < _items.length; idx++)
                    _buildEditableLineItemRow(idx, _items[idx], isMobile, sw),

                const Divider(height: 24),

                // Totals Summary Block
                Align(
                  alignment: Alignment.centerRight,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 340),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.subtleSurface,
                        borderRadius: AppRadius.radiusMd,
                        border: Border.all(color: AppColors.borderLight),
                      ),
                      child: Column(
                        children: [
                          if (totalDiscount > 0) ...[
                            _buildSummaryRow(
                              label: sw ? 'Punguzo:' : 'Discount:',
                              value: '-${_formatAmount(totalDiscount)}',
                            ),
                            const SizedBox(height: 6),
                          ],
                          _buildSummaryRow(
                            label: sw ? 'Jumla Ndogo:' : 'Subtotal:',
                            value: _formatAmount(subtotal),
                          ),
                          const SizedBox(height: 6),
                          _buildSummaryRow(
                            label: 'VAT (18%):',
                            value: _formatAmount(vatTotal),
                          ),
                          const Divider(height: 16),
                          _buildSummaryRow(
                            label: sw ? 'Jumla Kuu:' : 'Total:',
                            value: _formatAmount(grandTotal),
                            isGrandTotal: true,
                          ),
                          if (_currencyCode != 'TZS') ...[
                            const SizedBox(height: 6),
                            _buildSummaryRow(
                              label: 'TZS:',
                              value: formatTzs(grandTotal * _exchangeRate),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),

        // STEP 03: SAVE & SEND
        Card(
          child: Padding(
            padding: EdgeInsets.all(isMobile ? 16 : 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildStepHeader(
                  stepNumber: '3',
                  title: _isEditing
                      ? (sw ? 'Hifadhi' : 'Save Changes')
                      : (sw ? 'Hifadhi & Tuma' : 'Save & Send'),
                ),
                const SizedBox(height: 14),
                Align(
                  alignment: Alignment.centerRight,
                  child: Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    alignment: WrapAlignment.end,
                    children: _isEditing
                        ? [
                            OutlinedButton.icon(
                              onPressed: () => _saveEditedInvoice(publishDraft: false),
                              icon: const Icon(Icons.save_outlined, size: 16),
                              label: Text(sw ? 'Hifadhi' : 'Save'),
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(0, 48),
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                              ),
                            ),
                            if (widget.editingInvoice!.status == InvoiceStatus.draft)
                              ElevatedButton.icon(
                                onPressed: () => _saveEditedInvoice(publishDraft: true),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.primaryBlue,
                                  foregroundColor: Colors.white,
                                  minimumSize: const Size(0, 48),
                                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                                ),
                                icon: const Icon(Icons.send_rounded, size: 16),
                                label: Text(
                                  sw ? 'Toa Ankara' : 'Send Invoice',
                                  style: const TextStyle(fontWeight: FontWeight.w800),
                                ),
                              ),
                          ]
                        : [
                            OutlinedButton.icon(
                              onPressed: () => _issueDocument(DocumentType.taxInvoice, saveAsDraft: true),
                              icon: const Icon(Icons.edit_note_rounded, size: 16),
                              label: Text(sw ? 'Rasimu' : 'Save Draft'),
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(0, 48),
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                              ),
                            ),
                            OutlinedButton.icon(
                              onPressed: () => _issueDocument(DocumentType.quotation),
                              icon: const Icon(Icons.request_quote_outlined, size: 16),
                              label: Text(sw ? 'Nukuu' : 'Quote'),
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(0, 48),
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                              ),
                            ),
                            OutlinedButton.icon(
                              onPressed: () => _issueDocument(DocumentType.deliveryNote),
                              icon: const Icon(Icons.local_shipping_outlined, size: 16),
                              label: Text(sw ? 'Risiti ya Safari' : 'Delivery Note'),
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(0, 48),
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                              ),
                            ),
                            OutlinedButton.icon(
                              onPressed: () => _issueDocument(DocumentType.proForma),
                              icon: const Icon(Icons.description_outlined, size: 16),
                              label: const Text('Pro-Forma'),
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(0, 48),
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                              ),
                            ),
                            ElevatedButton.icon(
                              onPressed: () => _issueDocument(DocumentType.taxInvoice),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primaryBlue,
                                foregroundColor: Colors.white,
                                minimumSize: const Size(0, 48),
                                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                              ),
                              icon: const Icon(Icons.receipt_long_rounded, size: 16),
                              label: Text(
                                sw ? 'Toa Ankara' : 'Send Invoice',
                                style: const TextStyle(fontWeight: FontWeight.w800),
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
            );

            if (constraints.maxWidth >= 1020) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 6, child: composer),
                  const SizedBox(width: 16),
                  Expanded(flex: 4, child: _buildLiveDocumentPreview(sw)),
                ],
              );
            }
            return composer;
          },
        ),
      ],
      ),
    );
  }

  Widget _buildLiveDocumentPreview(bool sw) {
    final ClientProfile? regClient = (_selectedClientId != null && !_isWalkInClient)
        ? widget.state.clients.where((c) => c.id == _selectedClientId).firstOrNull
        : null;
    final billedName = _isWalkInClient
        ? (_walkInNameController.text.trim().isNotEmpty
            ? _walkInNameController.text.trim()
            : (sw ? 'Mteja wa Moja kwa Moja' : 'Walk-in Client'))
        : (regClient?.name ?? (sw ? 'Chagua Mteja' : 'Select Client'));
    final billedTin = _isWalkInClient
        ? _walkInTinController.text.trim()
        : (regClient?.tinNumber ?? '');

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.cardSurface,
        borderRadius: AppRadius.radiusLg,
        border: Border.all(color: AppColors.borderLight),
        boxShadow: AppShadows.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                sw ? 'MUONEKANO' : 'LIVE PREVIEW',
                style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.7,
                  color: AppColors.primaryBlue,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.subtleSurface,
                  borderRadius: AppRadius.radiusPill,
                  border: Border.all(color: AppColors.borderLight),
                ),
                child: Text(
                  _currencyCode,
                  style: AppTypography.tabularStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const Divider(height: 20, color: AppColors.borderLight),
          Text(
            widget.state.activeBusinessUnitName,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.subtleSurface,
              borderRadius: AppRadius.radiusMd,
              border: Border.all(color: AppColors.borderLight),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  sw ? 'KWA MTEJA' : 'BILL TO',
                  style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: AppColors.textMuted),
                ),
                const SizedBox(height: 2),
                Text(billedName, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                if (billedTin.isNotEmpty)
                  Text('TIN: $billedTin', style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                Text(
                  '${sw ? "Mwisho" : "Due"}: ${_dueDate.toString().split(" ")[0]}'
                  '${_poNumberController.text.trim().isNotEmpty ? " · PO: ${_poNumberController.text.trim()}" : ""}',
                  style: AppTypography.tabularStyle(fontSize: 11, color: AppColors.textMuted),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (_items.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 22),
              child: Center(
                child: Text(
                  sw ? 'Hakuna bidhaa' : 'No items added',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                ),
              ),
            )
          else
            for (final item in _items)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${item.quantity}× ${item.description}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      _formatAmount(item.total),
                      style: AppTypography.tabularStyle(fontSize: 12, fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
          const Divider(height: 22, color: AppColors.borderLight),
          _buildSummaryRow(label: sw ? 'Jumla Ndogo:' : 'Subtotal:', value: _formatAmount(subtotal)),
          const SizedBox(height: 4),
          _buildSummaryRow(label: 'VAT (18%):', value: _formatAmount(vatTotal)),
          const SizedBox(height: 6),
          _buildSummaryRow(
            label: sw ? 'JUMLA KUU:' : 'AMOUNT DUE:',
            value: _formatAmount(grandTotal),
            isGrandTotal: true,
          ),
        ],
      ),
    );
  }

  Widget _buildStepHeader({required String stepNumber, required String title}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
          decoration: BoxDecoration(
            color: AppColors.primaryBlueTint,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(
            stepNumber,
            style: AppTypography.tabularStyle(
              color: AppColors.primaryBlue,
              fontWeight: FontWeight.w900,
              fontSize: 12,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            title,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 15.5,
              color: AppColors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }

  Widget _presetChip({required String label, required VoidCallback onTap}) {
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadius.radiusPill,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: AppColors.primaryBlueTint.withValues(alpha: 0.65),
            borderRadius: AppRadius.radiusPill,
            border: Border.all(color: AppColors.primaryBlue.withValues(alpha: 0.25)),
          ),
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: AppColors.primaryBlueDark,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSelectedClientCreditBanner(bool sw) {
    final client = widget.state.clients.where((c) => c.id == _selectedClientId).firstOrNull;
    if (client == null || client.maxCreditLimit == null) return const SizedBox.shrink();

    final currentOutstanding = widget.state.outstandingBalanceForClient(client);
    final projected = currentOutstanding + grandTotal;
    final limit = client.maxCreditLimit!;
    final exceeds = projected > limit;
    final remaining = (limit - currentOutstanding).clamp(0.0, double.infinity);

    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: exceeds ? AppColors.dangerBg : AppColors.subtleSurface,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: exceeds ? AppColors.dangerRed.withValues(alpha: 0.45) : AppColors.borderLight,
          ),
        ),
        child: Row(
          children: [
            Icon(
              exceeds ? Icons.warning_amber_rounded : Icons.verified_user_outlined,
              size: 16,
              color: exceeds ? AppColors.dangerRed : AppColors.primaryBlue,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                exceeds
                    ? (sw
                        ? 'Kikomo cha mkopo (${formatTzs(limit)}) kimevukwa'
                        : 'Over credit limit (${formatTzs(limit)})')
                    : (sw
                        ? 'Mkopo uliobaki: ${formatTzs(remaining)}'
                        : 'Credit left: ${formatTzs(remaining)}'),
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: exceeds ? AppColors.dangerRed : AppColors.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEditableLineItemRow(
    int index,
    InvoiceLineItem item,
    bool isMobile,
    bool sw,
  ) {
    final unitPriceStr = _formatAmount(item.unitPrice);
    final totalStr = _formatAmount(item.total);
    final isBeingEdited = _editingLineIndex == index;

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: isBeingEdited ? AppColors.primaryBlueTint.withValues(alpha: 0.35) : Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isBeingEdited ? AppColors.primaryBlue : AppColors.borderLight,
        ),
      ),
      child: Wrap(
        spacing: 12,
        runSpacing: 8,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 160, maxWidth: 340),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.description,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  item.discount > 0
                      ? '$unitPriceStr · -${_formatAmount(item.effectiveDiscount)}'
                      : unitPriceStr,
                  style: AppTypography.tabularStyle(
                    fontSize: 11.5,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Touch-Friendly Quantity Stepper (- / Qty / +)
              Container(
                constraints: const BoxConstraints(minHeight: 44),
                decoration: BoxDecoration(
                  color: AppColors.subtleSurface,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.borderLight),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    InkWell(
                      onTap: () => _updateItemQuantity(index, -1),
                      borderRadius: BorderRadius.circular(8),
                      child: const SizedBox(
                        width: 44,
                        height: 44,
                        child: Icon(Icons.remove_rounded, size: 18, color: AppColors.textSecondary),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Text(
                        '${item.quantity}',
                        style: AppTypography.tabularStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    InkWell(
                      onTap: () => _updateItemQuantity(index, 1),
                      borderRadius: BorderRadius.circular(8),
                      child: const SizedBox(
                        width: 44,
                        height: 44,
                        child: Icon(Icons.add_rounded, size: 18, color: AppColors.primaryBlue),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),

              // VAT Toggle Pill
              InkWell(
                onTap: () => _toggleItemVat(index),
                borderRadius: BorderRadius.circular(6),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  decoration: BoxDecoration(
                    color: item.applyVat ? AppColors.primaryBlueTint : AppColors.subtleSurface,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: item.applyVat
                          ? AppColors.primaryBlue.withValues(alpha: 0.3)
                          : AppColors.borderLight,
                    ),
                  ),
                  child: Text(
                    item.applyVat ? '18% VAT' : (sw ? 'Bila VAT' : 'No VAT'),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: item.applyVat ? AppColors.primaryBlue : AppColors.textMuted,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),

              // Line Total
              Text(
                totalStr,
                style: AppTypography.tabularStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 13,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(width: 4),

              // Edit Item
              IconButton(
                icon: const Icon(Icons.edit_outlined, color: AppColors.primaryBlue, size: 18),
                visualDensity: VisualDensity.compact,
                tooltip: sw ? 'Hariri' : 'Edit',
                onPressed: () => _startEditingLineItem(index),
              ),

              // Remove Item
              IconButton(
                icon: const Icon(Icons.delete_outline_rounded, color: AppColors.dangerRed, size: 19),
                visualDensity: VisualDensity.compact,
                tooltip: sw ? 'Ondoa' : 'Remove',
                onPressed: () => setState(() {
                  _items.removeAt(index);
                  if (_editingLineIndex == index) _cancelEditingLineItem();
                }),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryRow({
    required String label,
    required String value,
    bool isGrandTotal = false,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: isGrandTotal ? 13 : 12,
            fontWeight: isGrandTotal ? FontWeight.w800 : FontWeight.w600,
            color: isGrandTotal ? AppColors.textPrimary : AppColors.textSecondary,
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.tabularStyle(
              fontSize: isGrandTotal ? 15 : 12.5,
              fontWeight: isGrandTotal ? FontWeight.w900 : FontWeight.w700,
              color: isGrandTotal ? AppColors.primaryBlue : AppColors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _saveEditedInvoice({required bool publishDraft}) async {
    final sw = widget.state.appState.isSwahili;
    if (_items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(sw ? 'Ongeza bidhaa' : 'Add an item')),
      );
      return;
    }

    final target = widget.editingInvoice!;
    await widget.state.updateInvoice(
      invoiceId: target.id,
      clientPoNumber: _poNumberController.text.trim().isNotEmpty ? _poNumberController.text.trim() : null,
      dueDate: _dueDate,
      notes: _notesController.text.trim(),
      items: List.from(_items),
      publishDraft: publishDraft,
    );

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          publishDraft
              ? (sw ? 'Imetumwa: ${target.invoiceNumber}' : 'Sent: ${target.invoiceNumber}')
              : (sw ? 'Imehifadhiwa: ${target.invoiceNumber}' : 'Saved: ${target.invoiceNumber}'),
        ),
        backgroundColor: AppColors.successGreen,
      ),
    );
    widget.onInvoiceCreated?.call();
  }

  void _issueDocument(DocumentType type, {bool saveAsDraft = false}) {
    final sw = widget.state.appState.isSwahili;
    if (_items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(sw ? 'Ongeza bidhaa' : 'Add an item')),
      );
      return;
    }

    ClientProfile? regClient;
    if (!_isWalkInClient && _selectedClientId != null) {
      regClient = widget.state.clients.where((c) => c.id == _selectedClientId).firstOrNull;
    }
    if (!_isWalkInClient && regClient == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(sw ? 'Chagua mteja' : 'Select a client')),
      );
      return;
    }
    if (_isWalkInClient && _walkInNameController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(sw ? 'Andika jina la mteja' : 'Enter client name')),
      );
      return;
    }

    try {
      final createdInvoice = widget.state.createInvoice(
        registeredClient: regClient,
        walkInName: _isWalkInClient ? _walkInNameController.text.trim() : null,
        walkInTin: _isWalkInClient ? _walkInTinController.text.trim() : null,
        walkInAddress: _isWalkInClient ? _walkInAddressController.text.trim() : null,
        items: List.from(_items),
        type: type,
        currencyCode: _currencyCode,
        exchangeRate: _exchangeRate,
        clientPoNumber: _poNumberController.text.trim().isNotEmpty ? _poNumberController.text.trim() : null,
        notes: _notesController.text.trim(),
        dueDate: _dueDate,
        saveAsDraft: saveAsDraft,
      );

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            saveAsDraft
                ? (sw ? 'Rasimu imehifadhiwa (${createdInvoice.invoiceNumber})' : 'Draft saved (${createdInvoice.invoiceNumber})')
                : (sw ? 'Imetolewa (${createdInvoice.invoiceNumber})' : 'Issued (${createdInvoice.invoiceNumber})'),
          ),
          backgroundColor: AppColors.successGreen,
          action: saveAsDraft
              ? null
              : SnackBarAction(
                  label: sw ? 'Chapisha Risiti' : 'Print Receipt',
                  textColor: Colors.white,
                  onPressed: () {
                    final bu = widget.state.appState.businessUnits
                        .where((b) => b.id == createdInvoice.businessUnitId)
                        .firstOrNull;
                    DirectReceiptPrintDialog.show(
                      context,
                      invoice: createdInvoice,
                      businessUnit: bu,
                      language: widget.state.appState.currentLanguage,
                    );
                  },
                ),
        ),
      );

      // Reset form
      setState(() {
        _items.clear();
        _walkInNameController.clear();
        _walkInTinController.clear();
        _walkInAddressController.clear();
        _notesController.clear();
        _poNumberController.clear();
      });

      widget.onInvoiceCreated?.call();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceAll('Exception: ', '')),
          backgroundColor: AppColors.dangerRed,
          duration: const Duration(seconds: 8),
        ),
      );
    }
  }
}
