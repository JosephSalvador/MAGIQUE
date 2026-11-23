import 'package:flutter/material.dart';
import '../../../core/models/invoice_models.dart';
import '../../../core/services/hardware_scanner_service.dart';
import '../../../core/state/invoice_state.dart';
import '../../../core/theme/app_theme.dart';
import 'direct_receipt_print_dialog.dart';

class InvoiceBuilderView extends StatefulWidget {
  final InvoiceState state;

  const InvoiceBuilderView({super.key, required this.state});

  @override
  State<InvoiceBuilderView> createState() => _InvoiceBuilderViewState();
}

class _InvoiceBuilderViewState extends State<InvoiceBuilderView> {
  bool _isWalkInClient = false;

  String? _selectedClientId;
  final TextEditingController _walkInNameController = TextEditingController();
  final TextEditingController _walkInTinController = TextEditingController();
  final TextEditingController _walkInAddressController = TextEditingController();

  final TextEditingController _notesController = TextEditingController();
  final TextEditingController _poNumberController = TextEditingController();
  final TextEditingController _barcodeGunController = TextEditingController();

  String _currencyCode = 'TZS';

  final List<InvoiceLineItem> _items = [
    const InvoiceLineItem(
      id: 'item1',
      description: 'Consultation Fee / Initial Production Setup',
      quantity: 1,
      unitPrice: 500000,
      applyVat: true,
    )
  ];

  @override
  void initState() {
    super.initState();
    if (widget.state.clients.isNotEmpty) {
      _selectedClientId = widget.state.clients.first.id;
    }

    // Zero-Click Hardware Barcode Gun Listener
    HardwareScannerService.instance.registerListener('invoice_builder_scanner', _handleHardwareScan);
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
    super.dispose();
  }

  void _handleHardwareScan(String barcode) {
    _addItemFromBarcode(barcode);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.qr_code_scanner, color: Colors.white, size: 18),
            const SizedBox(width: 8),
            Text('Barcode Gun: Scanned item "$barcode" added to invoice!'),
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

    setState(() {
      final existingIndex = _items.indexWhere((i) => i.id == clean || i.description.contains(clean));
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
        _items.add(InvoiceLineItem(
          id: clean,
          description: 'Catalog Item [$clean]',
          quantity: 1,
          unitPrice: 250000,
          applyVat: true,
        ));
      }
    });
  }

  double get subtotal => _items.fold(0, (sum, i) => sum + i.subtotal);
  double get vatTotal => _items.fold(0, (sum, i) => sum + i.vatAmount);
  double get grandTotal => subtotal + vatTotal;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Issuing BU & Peripheral Hardware Scanner Status
        Card(
          color: AppColors.primaryBlueTint,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                const Icon(Icons.business, color: AppColors.primaryBlue),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Issuing Business Unit (Locked to Active Context)', style: TextStyle(fontSize: 11, color: AppColors.textMuted)),
                      Text(widget.state.activeBusinessUnitName, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppColors.successGreen),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.qr_code_scanner_rounded, size: 14, color: AppColors.successGreen),
                      SizedBox(width: 6),
                      Text('Barcode Gun Ready', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.successGreen)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        // Client Selection
        Card(
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Row(
                      children: [
                        Text('01', style: TextStyle(color: AppColors.primaryBlue, fontWeight: FontWeight.w800, fontSize: 14)),
                        SizedBox(width: 8),
                        Text('Client Selection', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                      ],
                    ),
                    Row(
                      children: [
                        const Text('Walk-in / One-Off Client', style: TextStyle(fontSize: 12)),
                        Switch(
                          value: _isWalkInClient,
                          onChanged: (val) => setState(() => _isWalkInClient = val),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                if (!_isWalkInClient) ...[
                  DropdownButtonFormField<String>(
                    value: _selectedClientId,
                    decoration: const InputDecoration(labelText: 'Select Registered Client'),
                    items: widget.state.clients.map((c) => DropdownMenuItem(value: c.id, child: Text(c.name))).toList(),
                    onChanged: (val) => setState(() => _selectedClientId = val),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          value: _currencyCode,
                          decoration: const InputDecoration(labelText: 'Currency'),
                          items: ['TZS', 'USD', 'EUR', 'GBP'].map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                          onChanged: (val) => setState(() => _currencyCode = val ?? 'TZS'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(child: TextField(controller: _poNumberController, decoration: const InputDecoration(labelText: 'Client PO Number (Optional)'))),
                    ],
                  ),
                ] else ...[
                  TextField(controller: _walkInNameController, decoration: const InputDecoration(labelText: 'Client Name')),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(child: TextField(controller: _walkInTinController, decoration: const InputDecoration(labelText: 'TIN / ID (Optional)'))),
                      const SizedBox(width: 12),
                      Expanded(child: TextField(controller: _walkInAddressController, decoration: const InputDecoration(labelText: 'Billing Address (Optional)'))),
                    ],
                  ),
                ]
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        // Line Items
        Card(
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Row(
                      children: [
                        Text('02', style: TextStyle(color: AppColors.primaryBlue, fontWeight: FontWeight.w800, fontSize: 14)),
                        SizedBox(width: 8),
                        Text('Line Items', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                      ],
                    ),
                    Text('${_items.length} items', style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
                  ],
                ),
                const SizedBox(height: 16),

                // Peripheral Barcode Gun Rapid Input Row
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: AppColors.subtleSurface,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.borderLight),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.barcode_reader, size: 20, color: AppColors.primaryBlue),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _barcodeGunController,
                          decoration: const InputDecoration(
                            hintText: 'Aim laser scanner gun at product/service barcode or type tag...',
                            hintStyle: TextStyle(fontSize: 12, color: AppColors.textMuted),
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
                        icon: const Icon(Icons.add_circle, color: AppColors.primaryBlue, size: 20),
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
                const SizedBox(height: 16),

                ..._items.map((item) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      children: [
                        Expanded(flex: 3, child: Text(item.description, style: const TextStyle(fontWeight: FontWeight.w600))),
                        Expanded(flex: 1, child: Text('${item.quantity} units')),
                        Expanded(flex: 2, child: Text(_currencyCode == 'TZS' ? formatTzs(item.unitPrice) : '$_currencyCode ${item.unitPrice.toStringAsFixed(2)}')),
                        Expanded(flex: 1, child: Text(item.applyVat ? '18% VAT' : 'No VAT')),
                        Expanded(flex: 2, child: Text(_currencyCode == 'TZS' ? formatTzs(item.total) : '$_currencyCode ${item.total.toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.w800), textAlign: TextAlign.right)),
                        IconButton(
                          icon: const Icon(Icons.delete, color: AppColors.dangerRed, size: 20),
                          onPressed: () {
                            setState(() => _items.remove(item));
                          },
                        )
                      ],
                    ),
                  );
                }),
                const Divider(),
                Align(
                  alignment: Alignment.centerRight,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 300),
                    child: Column(
                      children: [
                        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [const Text('Subtotal:'), Text(_currencyCode == 'TZS' ? formatTzs(subtotal) : '$_currencyCode ${subtotal.toStringAsFixed(2)}')]),
                        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [const Text('VAT (18%):'), Text(_currencyCode == 'TZS' ? formatTzs(vatTotal) : '$_currencyCode ${vatTotal.toStringAsFixed(2)}')]),
                        const Divider(),
                        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [const Text('Grand Total:', style: TextStyle(fontWeight: FontWeight.bold)), Text(_currencyCode == 'TZS' ? formatTzs(grandTotal) : '$_currencyCode ${grandTotal.toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16))]),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () {
                    setState(() {
                      _items.add(InvoiceLineItem(
                        id: DateTime.now().toString(),
                        description: 'Custom Service / Production Rental',
                        quantity: 1,
                        unitPrice: 1000000,
                        applyVat: true,
                      ));
                    });
                  },
                  icon: const Icon(Icons.add, size: 16),
                  label: const Text('Add Line Item'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        // Review and Issue
        Card(
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Text('03', style: TextStyle(color: AppColors.primaryBlue, fontWeight: FontWeight.w800, fontSize: 14)),
                    SizedBox(width: 8),
                    Text('Review & Issue', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                  ],
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _notesController,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'Notes / Terms & Conditions'),
                ),
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    OutlinedButton(
                      onPressed: () => _issueDocument(DocumentType.proForma),
                      child: const Text('Generate Pro-Forma'),
                    ),
                    const SizedBox(width: 12),
                    ElevatedButton(
                      onPressed: () => _issueDocument(DocumentType.taxInvoice),
                      child: const Row(
                        children: [
                          Icon(Icons.lock_outline, size: 16),
                          SizedBox(width: 6),
                          Text('Generate Locked Tax Invoice'),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  void _issueDocument(DocumentType type) {
    if (_items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Add at least one line item.')));
      return;
    }

    ClientProfile? regClient;
    if (!_isWalkInClient && _selectedClientId != null) {
      regClient = widget.state.clients.firstWhere((c) => c.id == _selectedClientId);
    } else if (_isWalkInClient && _walkInNameController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Walk-in client name is required.')));
      return;
    }

    try {
      final createdInvoice = widget.state.createInvoice(
        registeredClient: regClient,
        walkInName: _isWalkInClient ? _walkInNameController.text : null,
        walkInTin: _isWalkInClient ? _walkInTinController.text : null,
        walkInAddress: _isWalkInClient ? _walkInAddressController.text : null,
        items: List.from(_items),
        type: type,
        currencyCode: _currencyCode,
        clientPoNumber: _poNumberController.text.isNotEmpty ? _poNumberController.text : null,
        notes: _notesController.text,
      );

      // Offer immediate ESC/POS Thermal Receipt / Cash Drawer Kick
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('${type == DocumentType.proForma ? 'Pro-forma' : 'Tax Invoice'} (${createdInvoice.invoiceNumber}) generated!'),
        backgroundColor: AppColors.successGreen,
        action: SnackBarAction(
          label: 'Print POS Receipt',
          textColor: Colors.white,
          onPressed: () {
            DirectReceiptPrintDialog.show(context, invoice: createdInvoice);
          },
        ),
      ));

      // reset
      setState(() {
        _items.clear();
        _walkInNameController.clear();
        _walkInTinController.clear();
        _walkInAddressController.clear();
        _notesController.clear();
        _poNumberController.clear();
      });
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(e.toString().replaceAll('Exception: ', '')),
        backgroundColor: AppColors.dangerRed,
        duration: const Duration(seconds: 8),
      ));
    }
  }
}
