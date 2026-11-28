import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import '../../../core/models/invoice_models.dart';
import '../../../core/state/invoice_state.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/tokens/design_tokens.dart';
import '../../../core/utils/responsive.dart';
import '../../../shared/design_system/magique_ui_components.dart';
import '../services/pdf_invoice_service.dart';

class ClientDatabaseView extends StatefulWidget {
  final InvoiceState state;

  const ClientDatabaseView({super.key, required this.state});

  @override
  State<ClientDatabaseView> createState() => _ClientDatabaseViewState();
}

class _ClientDatabaseViewState extends State<ClientDatabaseView> {
  @override
  Widget build(BuildContext context) {
    final clients = widget.state.clients;

    return MagiqueDataTable<ClientProfile>(
      items: clients,
      itemId: (c) => c.id,
      title: 'Corporate Client Database',
      subtitle: 'Corporate accounts, billing addresses, and historical statements',
      availablePageSizes: const [10, 20, 50],
      initialPageSize: 10,
      initialSortColumnIndex: 0,
      initialSortAscending: true,
      searchHint: 'Search client name, TIN, address...',
      searchMatcher: (c, q) {
        return c.name.toLowerCase().contains(q) ||
            (c.tinNumber != null && c.tinNumber!.toLowerCase().contains(q)) ||
            c.billingAddress.toLowerCase().contains(q) ||
            (c.contactPerson != null && c.contactPerson!.toLowerCase().contains(q));
      },
      onRowTap: (c) => _showClientStatement(c),
      toolbarActions: [
        ElevatedButton.icon(
          onPressed: () => _showAddClientDialog(context),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primaryBlue,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            visualDensity: VisualDensity.compact,
          ),
          icon: const Icon(Icons.add_rounded, size: 16),
          label: const Text('Add Client', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
        ),
      ],
      mobileCardBuilder: (context, client) => Container(
        padding: AppSpacing.paddingBase,
        decoration: BoxDecoration(
          color: AppColors.cardSurface,
          borderRadius: AppRadius.radiusLg,
          border: Border.all(color: AppColors.borderLight),
          boxShadow: AppShadows.card,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    client.name,
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: () => _showClientStatement(client),
                  icon: const Icon(Icons.picture_as_pdf, size: 13),
                  label: const Text('Statement', style: TextStyle(fontSize: 11)),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    visualDensity: VisualDensity.compact,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'TIN: ${client.tinNumber ?? "N/A"} · ${client.contactPerson ?? "General Contact"}',
              style: const TextStyle(color: AppColors.textSecondary, fontSize: 11.5),
            ),
            const SizedBox(height: 2),
            Text(
              client.billingAddress,
              style: const TextStyle(color: AppColors.textMuted, fontSize: 11),
            ),
          ],
        ),
      ),
      columns: [
        MagiqueTableColumn<ClientProfile>(
          id: 'name',
          label: 'CLIENT NAME',
          sortable: true,
          comparator: (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
          cellBuilder: (context, client) => Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                client.name,
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5, color: AppColors.textPrimary),
              ),
              if (client.contactPerson != null)
                Text(
                  client.contactPerson!,
                  style: const TextStyle(fontSize: 10.5, color: AppColors.textMuted),
                ),
            ],
          ),
        ),
        MagiqueTableColumn<ClientProfile>(
          id: 'tin',
          label: 'TIN NUMBER',
          sortable: true,
          comparator: (a, b) => (a.tinNumber ?? '').compareTo(b.tinNumber ?? ''),
          cellBuilder: (context, client) => Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            decoration: BoxDecoration(
              color: AppColors.subtleSurface,
              borderRadius: AppRadius.radiusXs,
              border: Border.all(color: AppColors.borderLight),
            ),
            child: Text(
              client.tinNumber ?? 'N/A',
              style: AppTypography.tabularStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: client.tinNumber != null ? AppColors.textPrimary : AppColors.textMuted,
              ),
            ),
          ),
        ),
        MagiqueTableColumn<ClientProfile>(
          id: 'address',
          label: 'ADDRESS',
          sortable: true,
          comparator: (a, b) => a.billingAddress.compareTo(b.billingAddress),
          cellBuilder: (context, client) => Text(
            client.billingAddress,
            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
          ),
        ),
        MagiqueTableColumn<ClientProfile>(
          id: 'email',
          label: 'CONTACT / EMAIL',
          cellBuilder: (context, client) => Text(
            client.email ?? client.contactPerson ?? '—',
            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
          ),
        ),
        MagiqueTableColumn<ClientProfile>(
          id: 'actions',
          label: 'ACTIONS',
          isActionColumn: true,
          cellBuilder: (context, client) => MagiqueRowActionMenu<ClientProfile>(
            item: client,
            primaryAction: OutlinedButton.icon(
              onPressed: () => _showClientStatement(client),
              icon: const Icon(Icons.picture_as_pdf, size: 13),
              label: const Text('Statement', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                visualDensity: VisualDensity.compact,
              ),
            ),
            actions: [
              MagiqueRowAction<ClientProfile>(
                label: 'Generate Statement PDF',
                icon: Icons.picture_as_pdf_outlined,
                color: AppColors.primaryBlue,
                onTap: (c) => _showClientStatement(c),
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _showClientStatement(ClientProfile client) async {
    try {
      final pdfBytes = await PdfInvoiceService.generateClientStatementPdf(
        client,
        widget.state.invoices,
        DateTime.now().subtract(const Duration(days: 90)),
        DateTime.now(),
      );
      await Printing.layoutPdf(onLayout: (format) async => pdfBytes);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error generating statement: $e')),
        );
      }
    }
  }

  void _showAddClientDialog(BuildContext context) {
    final nameCtrl = TextEditingController();
    final tinCtrl = TextEditingController();
    final addrCtrl = TextEditingController();
    final contactCtrl = TextEditingController();
    final emailCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        insetPadding: Responsive.dialogInsetPadding(ctx),
        title: const Text('Register Corporate Client', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
        content: SizedBox(
          width: Responsive.dialogWidth(ctx, maxWidth: 440),
          child: SingleChildScrollView(
            child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Client Company Name *'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: tinCtrl,
                decoration: const InputDecoration(labelText: 'TIN / Registration Number'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: addrCtrl,
                decoration: const InputDecoration(labelText: 'Billing Address *'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: contactCtrl,
                decoration: const InputDecoration(labelText: 'Contact Person'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: emailCtrl,
                decoration: const InputDecoration(labelText: 'Billing Email'),
              ),
            ],
          ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              if (nameCtrl.text.trim().isNotEmpty) {
                final newClient = ClientProfile(
                  id: 'client-${DateTime.now().millisecondsSinceEpoch}',
                  name: nameCtrl.text.trim(),
                  tinNumber: tinCtrl.text.trim().isEmpty ? null : tinCtrl.text.trim(),
                  billingAddress: addrCtrl.text.trim().isEmpty ? 'Dar es Salaam' : addrCtrl.text.trim(),
                  contactPerson: contactCtrl.text.trim().isEmpty ? null : contactCtrl.text.trim(),
                  email: emailCtrl.text.trim().isEmpty ? null : emailCtrl.text.trim(),
                );
                widget.state.addClient(newClient);
                Navigator.pop(ctx);
                setState(() {});
              }
            },
            child: const Text('Save Client'),
          ),
        ],
      ),
    );
  }
}
