import 'package:flutter/material.dart';
import 'package:magique_billing_ui/magique_billing_ui.dart';
import 'package:magique_core/core/models/invoice_models.dart';
import 'package:magique_core/magique_core.dart';
import 'package:magique_ui/magique_ui.dart';
import 'package:printing/printing.dart';
import 'client_notifications.dart';

/// Dedicated External Corporate Client Portal & Mobile Shell.
/// Shows strictly client-scoped KYC, issued Tax Invoices / Pro-Formas / Receipts,
/// official PDF download, and Account Statement ledger.
class ClientShell extends StatefulWidget {
  final ClientPortalSlice clientSlice;
  final bool isSwahili;
  final ValueChanged<bool> onLanguageChanged;
  final bool isDarkMode;
  final VoidCallback onToggleTheme;

  const ClientShell({
    super.key,
    required this.clientSlice,
    required this.isSwahili,
    required this.onLanguageChanged,
    required this.isDarkMode,
    required this.onToggleTheme,
  });

  @override
  State<ClientShell> createState() => _ClientShellState();
}

class _ClientShellState extends State<ClientShell> {
  int _tabIndex = 0; // 0: Invoices & Overview, 1: Statement
  String _docFilter = 'ALL'; // ALL, TAX, PROFORMA, OVERDUE

  Future<void> _downloadPdf(Invoice invoice) async {
    final bytes = await PdfInvoiceService.generateInvoicePdf(invoice);
    await Printing.layoutPdf(
      name: '${invoice.invoiceNumber}.pdf',
      onLayout: (_) async => bytes,
    );
  }

  TrafficLightTone _toneForInvoice(Invoice inv) {
    if (inv.status == InvoiceStatus.cancelled || inv.isOverdue || inv.status == InvoiceStatus.overdue) {
      return TrafficLightTone.red;
    }
    if (inv.status == InvoiceStatus.paid ||
        inv.documentType == DocumentType.receipt ||
        inv.documentType == DocumentType.deliveryNote ||
        inv.documentType == DocumentType.creditNote) {
      return TrafficLightTone.green;
    }
    return TrafficLightTone.amber;
  }

  String _statusLabelForInvoice(Invoice inv, AppStrings s, bool sw) {
    if (inv.status == InvoiceStatus.cancelled) return sw ? 'Imefutwa' : 'Cancelled';
    if (inv.isOverdue || inv.status == InvoiceStatus.overdue) return s.statusOverdue;
    if (inv.status == InvoiceStatus.paid) return s.statusPaid;
    if (inv.status == InvoiceStatus.partiallyPaid) return s.statusPartial;
    if (inv.documentType == DocumentType.quotation || inv.documentType == DocumentType.proForma) {
      return sw ? 'Nukuu' : 'Quote';
    }
    if (inv.documentType == DocumentType.receipt) return sw ? 'Risiti' : 'Receipt';
    if (inv.documentType == DocumentType.deliveryNote) return sw ? 'Imetumwa' : 'Dispatched';
    if (inv.documentType == DocumentType.creditNote) return sw ? 'Krediti' : 'Credit';
    if (inv.status == InvoiceStatus.draft) return sw ? 'Rasimu' : 'Draft';
    return sw ? 'Inasubiri' : 'Waiting';
  }

  IconData _iconForTone(TrafficLightTone tone) {
    switch (tone) {
      case TrafficLightTone.green:
        return Icons.check_circle_rounded;
      case TrafficLightTone.amber:
        return Icons.schedule_rounded;
      case TrafficLightTone.red:
        return Icons.error_rounded;
    }
  }

  String _docTypeShortLabel(DocumentType type, AppStrings s, bool sw) {
    switch (type) {
      case DocumentType.taxInvoice:
        return sw ? 'Ankara' : 'Invoice';
      case DocumentType.proForma:
        return 'Pro-Forma';
      case DocumentType.quotation:
        return sw ? 'Nukuu' : 'Quote';
      case DocumentType.deliveryNote:
        return sw ? 'Uwasilishaji' : 'Delivery';
      case DocumentType.creditNote:
        return sw ? 'Krediti' : 'Credit';
      case DocumentType.receipt:
        return sw ? 'Risiti' : 'Receipt';
    }
  }

  @override
  Widget build(BuildContext context) {
    final sw = widget.isSwahili;
    final lang = sw ? AppLanguage.swahili : AppLanguage.english;
    final s = AppStrings.of(lang);
    final slice = widget.clientSlice;
    final profile = slice.profile;
    final invoices = slice.invoices;
    final errorMsg = slice.localizedError(lang);
    final isWide = MediaQuery.sizeOf(context).width >= 768;

    final receivable = invoices.where((i) => i.isReceivable).toList();
    final totalBilled = receivable.fold<double>(0.0, (sum, i) => sum + i.grandTotal);
    final totalPaid = receivable.fold<double>(0.0, (sum, i) => sum + i.amountPaid);
    final balanceDue = receivable.fold<double>(0.0, (sum, i) => sum + i.balanceDue);
    final overdueCount = invoices.where((i) => i.isOverdue).length;

    final filtered = invoices.where((i) {
      if (_docFilter == 'TAX') return i.documentType == DocumentType.taxInvoice;
      if (_docFilter == 'PROFORMA') {
        return i.documentType == DocumentType.proForma || i.documentType == DocumentType.quotation;
      }
      if (_docFilter == 'OVERDUE') return i.isOverdue;
      return true;
    }).toList();

    final body = slice.isLoading
        ? Padding(
            padding: Responsive.pagePadding(context),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const MagiqueKpiSkeletonStrip(cardCount: 3),
                const SizedBox(height: AppSpacing.base),
                Container(
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surface,
                    borderRadius: AppRadius.radiusLg,
                    border: Border.all(color: AppColors.borderLight),
                  ),
                  child: const MagiqueTableSkeleton(rows: 6, columns: 4),
                ),
              ],
            ),
          )
        : _tabIndex == 0
            ? _buildInvoicesView(sw, s, profile, totalBilled, totalPaid, balanceDue, overdueCount, filtered)
            : _buildStatementView(sw, s, slice.statement, totalBilled, totalPaid, balanceDue);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: Theme.of(context).appBarTheme.backgroundColor,
        foregroundColor: Colors.white,
        elevation: 0,
        titleSpacing: 14,
        title: Row(
          children: [
            const MagiqueLogoBadge(size: 28, showText: false, isDark: true),
            const SizedBox(width: 10),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'MAGIQUE CLIENT PORTAL',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, letterSpacing: 0.6),
                  ),
                  Text(
                    profile?.name ?? (sw ? 'Mteja' : 'Client'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 10.5, color: AppColors.sidebarTextMuted),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          ClientNotifications(swahili: sw),
          IconButton(
            tooltip: widget.isDarkMode
                ? (sw ? 'Washa mwanga' : 'Switch to light mode')
                : (sw ? 'Washa giza' : 'Switch to dark mode'),
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            icon: Icon(
              widget.isDarkMode
                  ? Icons.light_mode_rounded
                  : Icons.dark_mode_rounded,
              color: AppColors.goldLight,
              size: 22,
            ),
            onPressed: widget.onToggleTheme,
          ),
          IconButton(
            tooltip: s.refreshLabel,
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            icon: const Icon(Icons.refresh_rounded, size: 22),
            onPressed: () => slice.refreshFromApi(language: lang),
          ),
          PopupMenuButton<String>(
            tooltip: s.moreOptions,
            icon: const SizedBox(
              width: 32,
              height: 48,
              child: Icon(Icons.more_vert_rounded, size: 22),
            ),
            onSelected: (val) {
              if (val == 'lang') {
                widget.onLanguageChanged(!sw);
              } else if (val == 'logout') {
                slice.logout();
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'lang',
                height: 48,
                child: Row(
                  children: [
                    const Icon(Icons.translate_rounded, size: 18, color: AppColors.textPrimary),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        sw ? s.english : s.swahili,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'logout',
                height: 48,
                child: Row(
                  children: [
                    const Icon(Icons.logout_rounded, size: 18, color: AppColors.dangerRed),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        s.signOutTooltip,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: AppColors.dangerRed, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppUpdateBanner(appId: 'magique-client', isSwahili: sw),
          if (errorMsg != null && errorMsg.trim().isNotEmpty)
            Container(
              margin: const EdgeInsets.fromLTRB(14, 12, 14, 0),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: TrafficLightTone.red.background,
                borderRadius: AppRadius.radiusMd,
                border: Border.all(color: TrafficLightTone.red.foreground.withValues(alpha: 0.35)),
              ),
              child: Row(
                children: [
                  Icon(Icons.error_outline_rounded, size: 20, color: TrafficLightTone.red.foreground),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      errorMsg,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: TrafficLightTone.red.foreground,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () => slice.refreshFromApi(language: lang),
                    style: TextButton.styleFrom(
                      foregroundColor: TrafficLightTone.red.foreground,
                      minimumSize: const Size(0, 48),
                    ),
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: Text(s.refreshLabel, style: const TextStyle(fontWeight: FontWeight.w800)),
                  ),
                ],
              ),
            ),
          Expanded(
            child: isWide
                ? Row(
                    children: [
                      NavigationRail(
                        backgroundColor: Theme.of(context).colorScheme.surface,
                        selectedIndex: _tabIndex,
                        onDestinationSelected: (i) => setState(() => _tabIndex = i),
                        labelType: NavigationRailLabelType.all,
                        destinations: [
                          NavigationRailDestination(
                            icon: const Icon(Icons.receipt_long_outlined),
                            selectedIcon: const Icon(Icons.receipt_long_rounded),
                            label: Text(s.invoicesTitle),
                          ),
                          NavigationRailDestination(
                            icon: const Icon(Icons.account_balance_wallet_outlined),
                            selectedIcon: const Icon(Icons.account_balance_wallet_rounded),
                            label: Text(s.statementTitle),
                          ),
                        ],
                      ),
                      const VerticalDivider(width: 1, color: AppColors.borderLight),
                      Expanded(child: body),
                    ],
                  )
                : body,
          ),
        ],
      ),
      bottomNavigationBar: isWide
          ? null
          : NavigationBar(
              selectedIndex: _tabIndex,
              onDestinationSelected: (i) => setState(() => _tabIndex = i),
              destinations: [
                NavigationDestination(
                  icon: const Icon(Icons.receipt_long_outlined),
                  selectedIcon: const Icon(Icons.receipt_long_rounded),
                  label: s.invoicesTitle,
                ),
                NavigationDestination(
                  icon: const Icon(Icons.account_balance_wallet_outlined),
                  selectedIcon: const Icon(Icons.account_balance_wallet_rounded),
                  label: s.statementTitle,
                ),
              ],
            ),
    );
  }

  Widget _buildInvoicesView(
    bool sw,
    AppStrings s,
    ClientProfile? profile,
    double totalBilled,
    double totalPaid,
    double balanceDue,
    int overdueCount,
    List<Invoice> filtered,
  ) {
    final accountTone = overdueCount > 0
        ? TrafficLightTone.red
        : (balanceDue > 0 ? TrafficLightTone.amber : TrafficLightTone.green);
    final accountStatusLabel = overdueCount > 0
        ? (sw ? '$overdueCount Zimechelewa' : '$overdueCount Overdue')
        : (balanceDue > 0 ? (totalPaid > 0 ? s.statusPartial : s.statusUnpaid) : s.statusPaid);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (profile != null)
            Container(
              padding: const EdgeInsets.all(16),
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                borderRadius: AppRadius.radiusLg,
                border: Border.all(color: AppColors.borderLight),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: accountTone.background,
                          borderRadius: AppRadius.radiusMd,
                        ),
                        child: Icon(Icons.business_rounded, size: 22, color: accountTone.foreground),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              profile.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'TIN: ${profile.tinNumber ?? "N/A"}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 160),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: MagiqueStatusBadge.trafficLight(
                            status: accountStatusLabel,
                            tone: accountTone,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (totalBilled > 0) ...[
                    const SizedBox(height: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: (totalPaid / totalBilled).clamp(0.0, 1.0),
                        minHeight: 8,
                        backgroundColor: accountTone.background,
                        color: accountTone.foreground,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          MagiqueInteractiveKpiStrip(
            cards: [
              MagiqueInteractiveKpiCard(
                label: s.invoicesTitle,
                value: formatTzs(totalBilled, compact: true),
                icon: Icons.receipt_long_rounded,
                iconColor: AppColors.primaryBlue,
                iconBg: AppColors.primaryBlueTint,
                isSelected: _docFilter == 'ALL',
                onTap: () => setState(() => _docFilter = 'ALL'),
              ),
              MagiqueInteractiveKpiCard(
                label: s.statusPaid,
                value: formatTzs(totalPaid, compact: true),
                icon: Icons.check_circle_rounded,
                iconColor: TrafficLightTone.green.foreground,
                iconBg: TrafficLightTone.green.background,
                isSelected: false,
                onTap: () => setState(() => _docFilter = 'ALL'),
              ),
              MagiqueInteractiveKpiCard(
                label: sw ? 'Salio' : 'Balance Due',
                value: formatTzs(balanceDue, compact: true),
                icon: Icons.account_balance_wallet_rounded,
                iconColor: balanceDue > 0
                    ? (overdueCount > 0 ? TrafficLightTone.red.foreground : TrafficLightTone.amber.foreground)
                    : TrafficLightTone.green.foreground,
                iconBg: balanceDue > 0
                    ? (overdueCount > 0 ? TrafficLightTone.red.background : TrafficLightTone.amber.background)
                    : TrafficLightTone.green.background,
                isSelected: false,
                onTap: () => setState(() => _docFilter = 'TAX'),
              ),
              MagiqueInteractiveKpiCard(
                label: s.statusOverdue,
                value: '$overdueCount',
                icon: Icons.warning_amber_rounded,
                iconColor: overdueCount > 0 ? TrafficLightTone.red.foreground : TrafficLightTone.green.foreground,
                iconBg: overdueCount > 0 ? TrafficLightTone.red.background : TrafficLightTone.green.background,
                isSelected: _docFilter == 'OVERDUE',
                onTap: () => setState(() => _docFilter = _docFilter == 'OVERDUE' ? 'ALL' : 'OVERDUE'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _ClientFilterChip(
                icon: Icons.apps_rounded,
                label: s.allCompaniesChip,
                selected: _docFilter == 'ALL',
                onTap: () => setState(() => _docFilter = 'ALL'),
              ),
              _ClientFilterChip(
                icon: Icons.receipt_long_rounded,
                label: s.invoicesTitle,
                selected: _docFilter == 'TAX',
                onTap: () => setState(() => _docFilter = 'TAX'),
              ),
              _ClientFilterChip(
                icon: Icons.request_quote_rounded,
                label: s.quotesTitle,
                selected: _docFilter == 'PROFORMA',
                onTap: () => setState(() => _docFilter = 'PROFORMA'),
              ),
              _ClientFilterChip(
                icon: Icons.warning_amber_rounded,
                label: s.statusOverdue,
                selected: _docFilter == 'OVERDUE',
                tone: overdueCount > 0 ? TrafficLightTone.red : null,
                onTap: () => setState(() => _docFilter = 'OVERDUE'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (filtered.isEmpty)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                borderRadius: AppRadius.radiusMd,
                border: Border.all(color: AppColors.borderLight),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.receipt_long_outlined, size: 32, color: AppColors.textMuted),
                  const SizedBox(height: 10),
                  Text(
                    sw ? 'Hakuna Ankara' : 'No Invoices',
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                  ),
                  if (_docFilter != 'ALL') ...[
                    const SizedBox(height: 14),
                    OutlinedButton.icon(
                      onPressed: () => setState(() => _docFilter = 'ALL'),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 48),
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                      ),
                      icon: const Icon(Icons.filter_alt_off_rounded, size: 18),
                      label: Text(
                        sw ? 'Onyesha Zote' : 'Show All',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ],
              ),
            )
          else
            for (final inv in filtered)
              Builder(
                builder: (context) {
                  final tone = _toneForInvoice(inv);
                  final statusText = _statusLabelForInvoice(inv, s, sw);
                  final docLabel = _docTypeShortLabel(inv.documentType, s, sw);

                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surface,
                      borderRadius: AppRadius.radiusMd,
                      border: Border.all(color: AppColors.borderLight),
                    ),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final isCompact = constraints.maxWidth < 460;
                        final statusIcon = Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: tone.background,
                            borderRadius: AppRadius.radiusMd,
                          ),
                          child: Icon(_iconForTone(tone), size: 22, color: tone.foreground),
                        );
                        final infoColumn = Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 8,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  inv.invoiceNumber,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                MagiqueStatusBadge.trafficLight(
                                  status: statusText,
                                  tone: tone,
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '$docLabel · ${inv.formatAmount(inv.grandTotal)}'
                              '${inv.balanceDue > 0 ? " · ${sw ? 'Salio' : 'Due'}: ${inv.formatAmount(inv.balanceDue)}" : ""}',
                              style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                            ),
                          ],
                        );
                        final downloadButton = OutlinedButton.icon(
                          onPressed: () => _downloadPdf(inv),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 48),
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                          ),
                          icon: const Icon(Icons.picture_as_pdf_rounded, size: 18),
                          label: Text(
                            s.downloadPdfLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        );

                        if (isCompact) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  statusIcon,
                                  const SizedBox(width: 12),
                                  Expanded(child: infoColumn),
                                ],
                              ),
                              const SizedBox(height: 10),
                              downloadButton,
                            ],
                          );
                        }

                        return Row(
                          children: [
                            statusIcon,
                            const SizedBox(width: 12),
                            Expanded(child: infoColumn),
                            const SizedBox(width: 8),
                            ConstrainedBox(
                              constraints: BoxConstraints(maxWidth: constraints.maxWidth * 0.45),
                              child: downloadButton,
                            ),
                          ],
                        );
                      },
                    ),
                  );
                },
              ),
        ],
      ),
    );
  }

  Widget _buildStatementView(
    bool sw,
    AppStrings s,
    Map<String, dynamic>? statement,
    double totalBilled,
    double totalPaid,
    double balanceDue,
  ) {
    final entries = ((statement?['ledgerEntries'] as List<dynamic>?) ?? const [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    final closingBalance = (statement?['closingBalance'] as num?)?.toDouble() ?? balanceDue;
    final balanceTone = closingBalance > 0 ? TrafficLightTone.red : TrafficLightTone.green;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              borderRadius: AppRadius.radiusLg,
              border: Border.all(color: AppColors.borderLight),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: balanceTone.background,
                        borderRadius: AppRadius.radiusMd,
                      ),
                      child: Icon(
                        Icons.account_balance_wallet_rounded,
                        size: 20,
                        color: balanceTone.foreground,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        s.statementTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                MagiqueDetailKeyValueRow(
                  label: sw ? 'Jumla Bili' : 'Total Billed',
                  value: formatTzs((statement?['totalInvoiced'] as num?)?.toDouble() ?? totalBilled),
                  isTabular: true,
                ),
                MagiqueDetailKeyValueRow(
                  label: s.statusPaid,
                  value: formatTzs((statement?['totalPaid'] as num?)?.toDouble() ?? totalPaid),
                  isTabular: true,
                  valueColor: TrafficLightTone.green.foreground,
                ),
                MagiqueDetailKeyValueRow(
                  label: sw ? 'Salio' : 'Balance Due',
                  value: formatTzs(closingBalance),
                  isTabular: true,
                  valueColor: balanceTone.foreground,
                  showDivider: false,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (entries.isEmpty)
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                borderRadius: AppRadius.radiusMd,
                border: Border.all(color: AppColors.borderLight),
              ),
              child: Center(
                child: Text(
                  sw ? 'Hakuna miamala' : 'No entries',
                  style: const TextStyle(color: AppColors.textMuted, fontWeight: FontWeight.w600),
                ),
              ),
            )
          else
            for (final entry in entries)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surface,
                  borderRadius: AppRadius.radiusMd,
                  border: Border.all(color: AppColors.borderLight),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${entry['documentNumber'] ?? ''} · ${entry['transactionType'] ?? ''}',
                            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800),
                          ),
                          Text(
                            (entry['description'] ?? '').toString(),
                            style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      flex: 0,
                      child: Text(
                        formatTzs(((entry['runningBalance'] as num?) ?? 0).toDouble()),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.tabularStyle(fontSize: 12.5, fontWeight: FontWeight.w800),
                      ),
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}

class _ClientFilterChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final TrafficLightTone? tone;
  final VoidCallback onTap;

  const _ClientFilterChip({
    required this.icon,
    required this.label,
    required this.selected,
    this.tone,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final activeFg = tone?.foreground ?? AppColors.primaryBlue;
    final activeBg = tone?.background ?? AppColors.primaryBlueTint;

    return Material(
      color: selected ? activeBg : AppColors.cardSurface,
      borderRadius: AppRadius.radiusPill,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadius.radiusPill,
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: AppRadius.radiusPill,
            border: Border.all(
              color: selected ? activeFg : AppColors.borderLight,
              width: selected ? 1.5 : 1.0,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 18, color: selected ? activeFg : AppColors.textSecondary),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: selected ? activeFg : AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
