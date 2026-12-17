import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import 'package:magique_billing_ui/magique_billing_ui.dart';
import 'package:magique_core/core/models/invoice_models.dart';
import 'package:magique_core/core/models/paged_response.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_core/core/state/invoice_state.dart';
import 'package:magique_core/core/state/server_paged_controller.dart';
import 'package:magique_ui/magique_ui.dart';
import 'invoice_detail_drawer.dart';

class ClientDatabaseView extends StatefulWidget {
  final InvoiceState state;
  final ValueChanged<ClientProfile>? onCreateInvoiceForClient;

  const ClientDatabaseView({
    super.key,
    required this.state,
    this.onCreateInvoiceForClient,
  });

  @override
  State<ClientDatabaseView> createState() => _ClientDatabaseViewState();
}

class _ClientDatabaseViewState extends State<ClientDatabaseView> {
  late final ServerPagedController<ClientProfile> _pagedController;

  bool get _hasLiveAuth =>
      ApiService.authToken != null && ApiService.authToken!.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _pagedController = ServerPagedController<ClientProfile>(
      initialPageSize: 10,
      initialSortBy: 'name',
      initialSortAscending: true,
      fetcher: ({
        required int page,
        required int pageSize,
        required String search,
        String? sortBy,
        required String sortDir,
      }) async {
        final raw = await ApiService.fetchPagedClients(
          page: page,
          pageSize: pageSize,
          search: search,
          sortBy: sortBy,
          sortDir: sortDir,
        );
        if (raw == null) return null;
        return PagedResponse<ClientProfile>.fromJson(raw, widget.state.clientFromApiJson);
      },
    )..addListener(_onPagedUpdated);

    if (_hasLiveAuth) {
      _pagedController.loadPage(page: 1);
    }
  }

  void _onPagedUpdated() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _pagedController.removeListener(_onPagedUpdated);
    _pagedController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sw = widget.state.appState.isSwahili;
    final clients = widget.state.clients;
    final useServer = _hasLiveAuth && _pagedController.hasServerData;

    return MagiqueDataTable<ClientProfile>(
      items: useServer ? _pagedController.items : clients,
      itemId: (c) => c.id,
      title: sw ? 'Wateja' : 'Clients',
      subtitle: null,
      isSwahili: sw,
      isLoading: _pagedController.isLoading,
      serverPagination: useServer
          ? MagiqueServerPaginationConfig.fromController(_pagedController)
          : null,
      availablePageSizes: const [10, 20, 50],
      initialPageSize: 10,
      initialSortColumnIndex: 0,
      initialSortAscending: true,
      searchHint: sw ? 'Tafuta mteja...' : 'Search client...',
      searchMatcher: (c, q) {
        return c.name.toLowerCase().contains(q) ||
            (c.tinNumber != null && c.tinNumber!.toLowerCase().contains(q)) ||
            c.billingAddress.toLowerCase().contains(q) ||
            (c.contactPerson != null && c.contactPerson!.toLowerCase().contains(q));
      },
      onRowTap: (c) => _showClientDetailDrawer(context, c),
      toolbarActions: [
        ElevatedButton.icon(
          onPressed: () => _showAddClientDialog(context),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primaryBlue,
            foregroundColor: Colors.white,
            minimumSize: const Size(0, 48),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          ),
          icon: const Icon(Icons.add_rounded, size: 17),
          label: Text(
            sw ? 'Ongeza Mteja' : 'Add Client',
            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
          ),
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
                  label: Text(sw ? 'Taarifa' : 'Statement', style: const TextStyle(fontSize: 11)),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    visualDensity: VisualDensity.compact,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              '${client.tinNumber ?? "—"} · ${client.contactPerson ?? client.phone ?? "—"}',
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
          label: sw ? 'JINA' : 'NAME',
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
          label: 'TIN',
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
              client.tinNumber ?? '—',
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
          label: sw ? 'ANWANI' : 'ADDRESS',
          sortable: true,
          comparator: (a, b) => a.billingAddress.compareTo(b.billingAddress),
          cellBuilder: (context, client) => Text(
            client.billingAddress,
            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
          ),
        ),
        MagiqueTableColumn<ClientProfile>(
          id: 'email',
          label: sw ? 'MAWASILIANO' : 'CONTACT',
          cellBuilder: (context, client) => Text(
            client.phone ?? client.email ?? client.contactPerson ?? '—',
            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
          ),
        ),
        MagiqueTableColumn<ClientProfile>(
          id: 'actions',
          label: sw ? 'VITENDO' : 'ACTIONS',
          isActionColumn: true,
          cellBuilder: (context, client) => MagiqueRowActionMenu<ClientProfile>(
            item: client,
            primaryAction: OutlinedButton.icon(
              onPressed: () => _showClientStatement(client),
              icon: const Icon(Icons.picture_as_pdf, size: 13),
              label: Text(sw ? 'Taarifa' : 'Statement', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                visualDensity: VisualDensity.compact,
              ),
            ),
            actions: [
              if (widget.onCreateInvoiceForClient != null)
                MagiqueRowAction<ClientProfile>(
                  label: sw ? 'Ankara Mpya' : 'New Invoice',
                  icon: Icons.add_circle_outline_rounded,
                  color: AppColors.primaryBlue,
                  onTap: (c) => widget.onCreateInvoiceForClient!(c),
                ),
              MagiqueRowAction<ClientProfile>(
                label: sw ? 'Angalia' : 'View',
                icon: Icons.visibility_outlined,
                color: AppColors.primaryBlue,
                onTap: (c) => _showClientDetailDrawer(context, c),
              ),
              MagiqueRowAction<ClientProfile>(
                label: sw ? 'Hariri' : 'Edit',
                icon: Icons.edit_outlined,
                onTap: (c) => _showAddClientDialog(context, clientToEdit: c),
              ),
              MagiqueRowAction<ClientProfile>(
                label: sw ? 'Pakua PDF' : 'Print Statement',
                icon: Icons.picture_as_pdf_outlined,
                color: AppColors.primaryBlue,
                onTap: (c) => _showClientStatement(c),
              ),
              MagiqueRowAction<ClientProfile>(
                label: sw ? 'Ufikiaji Portal' : 'Portal Access',
                icon: Icons.vpn_key_outlined,
                color: AppColors.tealAccent,
                onTap: (c) => _showEnablePortalAccessDialog(context, c),
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _showClientDetailDrawer(BuildContext context, ClientProfile client) {
    final sw = widget.state.appState.isSwahili;
    final clientInvoices = widget.state.invoices
        .where((inv) =>
            inv.registeredClient?.id == client.id ||
            inv.clientDisplayName.toLowerCase() == client.name.toLowerCase())
        .toList();

    final billableInvoices = clientInvoices.where((inv) => inv.isReceivable).toList();
    final totalBilled = billableInvoices.fold<double>(
      0.0,
      (sum, inv) => sum + inv.grandTotal,
    );
    final totalPaid = billableInvoices.fold<double>(
      0.0,
      (sum, inv) => sum + inv.amountPaid,
    );
    final balanceDue = billableInvoices.fold<double>(
      0.0,
      (sum, inv) => sum + inv.balanceDue,
    );

    MagiqueDetailDrawer.show(
      context,
      title: client.name,
      subtitle: client.phone ?? client.tinNumber ?? client.billingAddress,
      icon: Icons.domain_rounded,
      iconColor: AppColors.primaryBlue,
      badge: MagiqueStatusBadge.trafficLight(
        status: balanceDue > 0 ? (sw ? 'Anadaiwa' : 'Unpaid') : (sw ? 'Amelipa' : 'Paid'),
        tone: balanceDue > 0 ? TrafficLightTone.red : TrafficLightTone.green,
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MagiqueDetailSection(
            title: sw ? 'Taarifa za Mteja' : 'Client Info',
            children: [
              MagiqueDetailKeyValueRow(
                label: sw ? 'Jina' : 'Name',
                value: client.name,
              ),
              if (client.tinNumber != null && client.tinNumber!.isNotEmpty)
                MagiqueDetailKeyValueRow(
                  label: 'TIN',
                  value: client.tinNumber!,
                  isTabular: true,
                ),
              if (client.vrnNumber != null && client.vrnNumber!.isNotEmpty)
                MagiqueDetailKeyValueRow(
                  label: 'VRN',
                  value: client.vrnNumber!,
                  isTabular: true,
                ),
              MagiqueDetailKeyValueRow(
                label: sw ? 'Anwani' : 'Address',
                value: client.billingAddress,
              ),
              if (client.phone != null && client.phone!.isNotEmpty)
                MagiqueDetailKeyValueRow(
                  label: sw ? 'Simu' : 'Phone',
                  value: client.phone!,
                  isTabular: true,
                ),
              if (client.contactPerson != null)
                MagiqueDetailKeyValueRow(
                  label: sw ? 'Mhusika' : 'Contact',
                  value: client.contactPerson!,
                ),
              if (client.email != null)
                MagiqueDetailKeyValueRow(
                  label: sw ? 'Barua Pepe' : 'Email',
                  value: client.email!,
                  showDivider: client.maxCreditLimit != null,
                ),
              if (client.maxCreditLimit != null)
                MagiqueDetailKeyValueRow(
                  label: sw ? 'Kikomo' : 'Credit Limit',
                  value: formatTzs(client.maxCreditLimit!),
                  isTabular: true,
                  showDivider: false,
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),

          MagiqueDetailSection(
            title: sw ? 'Muhtasari' : 'Account Totals',
            children: [
              MagiqueDetailKeyValueRow(
                label: sw ? 'Jumla (${billableInvoices.length})' : 'Total Billed (${billableInvoices.length})',
                value: formatTzs(totalBilled),
                isTabular: true,
              ),
              MagiqueDetailKeyValueRow(
                label: sw ? 'Imelipwa' : 'Paid',
                value: formatTzs(totalPaid),
                isTabular: true,
                valueColor: AppColors.successGreen,
              ),
              MagiqueDetailKeyValueRow(
                label: sw ? 'Salio' : 'Balance Due',
                value: formatTzs(balanceDue),
                isTabular: true,
                valueColor: balanceDue > 0 ? AppColors.dangerRed : AppColors.successGreen,
                showDivider: client.maxCreditLimit != null,
              ),
              if (client.maxCreditLimit != null && client.maxCreditLimit! > 0) ...[
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            sw ? 'Mkopo Uliotumika' : 'Credit Used',
                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.textMuted),
                          ),
                          Text(
                            '${((balanceDue / client.maxCreditLimit!) * 100).clamp(0, 100).round()}%',
                            style: AppTypography.tabularStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: balanceDue > client.maxCreditLimit! ? AppColors.dangerRed : AppColors.warningAmber,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: (balanceDue / client.maxCreditLimit!).clamp(0.0, 1.0),
                          minHeight: 6,
                          backgroundColor: AppColors.subtleSurface,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            balanceDue > client.maxCreditLimit! ? AppColors.dangerRed : AppColors.warningAmber,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),

          if (clientInvoices.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            MagiqueDetailSection(
              title: sw ? 'Ankara za Mteja' : 'Recent Bills',
              children: [
                for (final inv in clientInvoices.take(8))
                  InkWell(
                    onTap: () {
                      Navigator.of(context).pop();
                      InvoiceDetailDrawer.show(
                        context,
                        invoice: inv,
                        state: widget.state,
                        onRefresh: () => setState(() {}),
                      );
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  inv.invoiceNumber,
                                  style: AppTypography.tabularStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.primaryBlue,
                                  ),
                                ),
                                Text(
                                  '${sw ? "Mwisho" : "Due"}: ${inv.dueDate.toString().split(" ")[0]}',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: AppColors.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          MagiqueStatusBadge.trafficLight(
                            status: inv.status == InvoiceStatus.paid
                                ? (sw ? 'Imelipwa' : 'Paid')
                                : (inv.isOverdue || inv.status == InvoiceStatus.cancelled
                                    ? (inv.status == InvoiceStatus.cancelled
                                        ? (sw ? 'Imefutwa' : 'Void')
                                        : (sw ? 'Imechelewa' : 'Overdue'))
                                    : (sw ? 'Inasubiri' : 'Waiting')),
                            tone: inv.status == InvoiceStatus.paid
                                ? TrafficLightTone.green
                                : (inv.isOverdue || inv.status == InvoiceStatus.cancelled
                                    ? TrafficLightTone.red
                                    : TrafficLightTone.amber),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            formatTzs(inv.grandTotal),
                            style: AppTypography.tabularStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
      footerActions: [
        if (widget.onCreateInvoiceForClient != null)
          OutlinedButton.icon(
            onPressed: () {
              Navigator.of(context).pop();
              widget.onCreateInvoiceForClient!(client);
            },
            style: OutlinedButton.styleFrom(
              side: BorderSide(color: AppColors.primaryBlue.withValues(alpha: 0.45)),
              foregroundColor: AppColors.primaryBlue,
              minimumSize: const Size(0, 48),
            ),
            icon: const Icon(Icons.add_rounded, size: 15),
            label: Text(sw ? 'Ankara Mpya' : 'New Invoice', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
          ),
        OutlinedButton.icon(
          onPressed: () {
            Navigator.of(context).pop();
            _showAddClientDialog(context, clientToEdit: client);
          },
          style: OutlinedButton.styleFrom(
            side: const BorderSide(color: AppColors.borderMedium),
            foregroundColor: AppColors.textPrimary,
            minimumSize: const Size(0, 48),
          ),
          icon: const Icon(Icons.edit_outlined, size: 14, color: AppColors.primaryBlue),
          label: Text(sw ? 'Hariri' : 'Edit', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
        ),
        ElevatedButton.icon(
          onPressed: () {
            Navigator.of(context).pop();
            _showClientStatement(client);
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primaryBlue,
            foregroundColor: Colors.white,
            minimumSize: const Size(0, 48),
          ),
          icon: const Icon(Icons.picture_as_pdf_outlined, size: 15),
          label: Text(sw ? 'Pakua Taarifa' : 'Statement PDF'),
        ),
      ],
    );
  }

  void _showClientStatement(ClientProfile client) async {
    final sw = widget.state.appState.isSwahili;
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
          SnackBar(content: Text(sw ? 'Hitilafu ya PDF: $e' : 'PDF Error: $e')),
        );
      }
    }
  }

  void _showAddClientDialog(BuildContext context, {ClientProfile? clientToEdit}) {
    final isEditing = clientToEdit != null;
    final sw = widget.state.appState.isSwahili;
    final nameCtrl = TextEditingController(text: clientToEdit?.name ?? '');
    final tinCtrl = TextEditingController(text: clientToEdit?.tinNumber ?? '');
    final vrnCtrl = TextEditingController(text: clientToEdit?.vrnNumber ?? '');
    final addrCtrl = TextEditingController(text: clientToEdit?.billingAddress ?? '');
    final contactCtrl = TextEditingController(text: clientToEdit?.contactPerson ?? '');
    final emailCtrl = TextEditingController(text: clientToEdit?.email ?? '');
    final phoneCtrl = TextEditingController(text: clientToEdit?.phone ?? '');
    final creditLimitCtrl = TextEditingController(
      text: clientToEdit?.maxCreditLimit != null ? clientToEdit!.maxCreditLimit!.toStringAsFixed(0) : '',
    );
    int step = 0;
    String? errorMsg;

    MagiqueFormPanel.show<void>(
      context: context,
      width: 540,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => MagiqueStepFormScaffold(
          title: isEditing ? (sw ? 'Hariri Mteja' : 'Edit Client') : (sw ? 'Ongeza Mteja Mpya' : 'Add Client'),
          subtitle: sw ? 'Sajili taarifa za mteja na kodi hatua kwa hatua' : 'Register client & tax details step by step',
          icon: Icons.business_rounded,
          steps: sw ? const ['Taarifa za Mteja', 'TIN & Mawasiliano', 'Tayari'] : const ['Client Info', 'Tax & Contact', 'Done'],
          currentStep: step,
          errorMessage: errorMsg,
          submitLabel: sw ? 'Hifadhi Mteja' : 'Save Client',
          onClose: () => Navigator.pop(ctx),
          onBack: () => setDlgState(() {
            errorMsg = null;
            step = (step - 1).clamp(0, 2);
          }),
          onStepTap: (i) => setDlgState(() {
            errorMsg = null;
            step = i;
          }),
          onNext: () {
            if (nameCtrl.text.trim().isEmpty) {
              setDlgState(() => errorMsg = sw ? 'Weka jina la mteja.' : 'Enter client name.');
              return;
            }
            setDlgState(() {
              errorMsg = null;
              step = 1;
            });
          },
          onSubmit: () {
            final parsedCredit = double.tryParse(creditLimitCtrl.text.trim().replaceAll(',', ''));
            final client = ClientProfile(
              id: clientToEdit?.id ?? 'client-${DateTime.now().millisecondsSinceEpoch}',
              name: nameCtrl.text.trim(),
              tinNumber: tinCtrl.text.trim().isEmpty ? null : tinCtrl.text.trim(),
              vrnNumber: vrnCtrl.text.trim().isEmpty ? null : vrnCtrl.text.trim(),
              billingAddress: addrCtrl.text.trim().isEmpty ? 'Dar es Salaam' : addrCtrl.text.trim(),
              contactPerson: contactCtrl.text.trim().isEmpty ? null : contactCtrl.text.trim(),
              email: emailCtrl.text.trim().isEmpty ? null : emailCtrl.text.trim(),
              phone: phoneCtrl.text.trim().isEmpty ? null : phoneCtrl.text.trim(),
              maxCreditLimit: (parsedCredit != null && parsedCredit > 0) ? parsedCredit : null,
            );
            if (isEditing) {
              widget.state.updateClient(client);
            } else {
              widget.state.addClient(client);
            }
            setState(() {});
            setDlgState(() => step = 2);
          },
          child: step == 0
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    EnterpriseField(
                      label: sw ? 'Jina la Mteja / Kampuni' : 'Client Name',
                      required: true,
                      child: TextField(
                        controller: nameCtrl,
                        decoration: enterpriseInputDecoration(hintText: 'e.g. Serengeti Breweries'),
                      ),
                    ),
                    const SizedBox(height: 12),
                    EnterpriseField(
                      label: sw ? 'Simu' : 'Phone',
                      child: TextField(
                        controller: phoneCtrl,
                        keyboardType: TextInputType.phone,
                        decoration: enterpriseInputDecoration(hintText: '+255 7XX XXX XXX'),
                      ),
                    ),
                    const SizedBox(height: 12),
                    EnterpriseField(
                      label: sw ? 'Anwani' : 'Address',
                      child: TextField(
                        controller: addrCtrl,
                        decoration: enterpriseInputDecoration(hintText: 'Dar es Salaam'),
                      ),
                    ),
                  ],
                )
              : step == 1
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: EnterpriseField(
                                label: 'TIN',
                                child: TextField(
                                  controller: tinCtrl,
                                  decoration: enterpriseInputDecoration(hintText: '100-234-567'),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: EnterpriseField(
                                label: 'VRN',
                                child: TextField(
                                  controller: vrnCtrl,
                                  decoration: enterpriseInputDecoration(hintText: '40-001234-X'),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: EnterpriseField(
                                label: sw ? 'Mhusika' : 'Contact Person',
                                child: TextField(
                                  controller: contactCtrl,
                                  decoration: enterpriseInputDecoration(hintText: 'Name'),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: EnterpriseField(
                                label: sw ? 'Barua Pepe' : 'Email',
                                child: TextField(
                                  controller: emailCtrl,
                                  keyboardType: TextInputType.emailAddress,
                                  decoration: enterpriseInputDecoration(hintText: 'billing@client.com'),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        EnterpriseField(
                          label: sw ? 'Kikomo cha Mkopo (TZS)' : 'Credit Limit (TZS)',
                          child: TextField(
                            controller: creditLimitCtrl,
                            keyboardType: TextInputType.number,
                            decoration: enterpriseInputDecoration(hintText: '10000000'),
                          ),
                        ),
                      ],
                    )
                  : MagiqueStepDoneView(
                      title: isEditing ? (sw ? 'Mteja Amesasishwa!' : 'Client Updated!') : (sw ? 'Mteja Ameongezwa!' : 'Client Added!'),
                      summaryItems: [
                        MapEntry(sw ? 'Mteja' : 'Client', nameCtrl.text.trim()),
                        if (phoneCtrl.text.trim().isNotEmpty) MapEntry(sw ? 'Simu' : 'Phone', phoneCtrl.text.trim()),
                        if (tinCtrl.text.trim().isNotEmpty) MapEntry('TIN', tinCtrl.text.trim()),
                      ],
                    ),
        ),
      ),
    );
  }

  Future<void> _showEnablePortalAccessDialog(BuildContext context, ClientProfile client) async {
    final sw = widget.state.appState.isSwahili;
    final emailCtrl = TextEditingController(text: client.email ?? '');
    final nameCtrl = TextEditingController(text: client.contactPerson ?? client.name);
    final passCtrl = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          sw ? 'Ufikiaji Portal: ${client.name}' : 'Portal Access: ${client.name}',
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
        ),
        content: SizedBox(
          width: 400,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              EnterpriseField(
                label: sw ? 'Barua Pepe' : 'Login Email',
                required: true,
                child: TextField(
                  controller: emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: enterpriseInputDecoration(hintText: 'accounts@client.co.tz'),
                ),
              ),
              const SizedBox(height: 10),
              EnterpriseField(
                label: sw ? 'Jina' : 'Contact Name',
                child: TextField(
                  controller: nameCtrl,
                  decoration: enterpriseInputDecoration(hintText: client.name),
                ),
              ),
              const SizedBox(height: 10),
              EnterpriseField(
                label: sw ? 'Nywila' : 'Password',
                required: true,
                child: TextField(
                  controller: passCtrl,
                  obscureText: true,
                  decoration: enterpriseInputDecoration(hintText: '8+ chars'),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            style: TextButton.styleFrom(minimumSize: const Size(0, 48)),
            child: Text(sw ? 'Ghairi' : 'Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(minimumSize: const Size(0, 48)),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(sw ? 'Endelea' : 'Continue'),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;
    final outcome = await MagiqueStepUpPinDialog.show<Map<String, dynamic>>(
      context: context,
      title: sw ? 'Idhinisha Ufikiaji' : 'Allow Portal Access',
      subtitle: client.name,
      isSwahili: sw,
      summaryReceipt: {
        sw ? 'Mteja' : 'Client': client.name,
        sw ? 'Barua Pepe' : 'Email': emailCtrl.text.trim(),
      },
      authorizerLabel: widget.state.appState.currentPersona.name,
      onAuthorize: (pin) async {
        final res = await ApiService.enableClientPortalAccess(
          clientId: client.id,
          email: emailCtrl.text.trim(),
          fullName: nameCtrl.text.trim(),
          password: passCtrl.text,
          adminPin: pin,
        );
        return StepUpAuthOutcome<Map<String, dynamic>>(
          success: res['success'] == true,
          data: res,
          error: res['error']?.toString(),
        );
      },
    );
    if (!context.mounted || outcome == null) return;
    if (outcome['success'] == true) {
      AppToast.success(
        context,
        sw ? 'Ufikiaji Umewashwa' : 'Portal Enabled',
      );
    } else {
      AppToast.error(
        context,
        outcome['error']?.toString() ?? (sw ? 'Imeshindwa' : 'Failed'),
      );
    }
  }
}
