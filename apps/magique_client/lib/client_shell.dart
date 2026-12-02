import 'package:flutter/material.dart';
import 'package:magique_billing_ui/magique_billing_ui.dart';
import 'package:magique_core/core/models/invoice_models.dart';
import 'package:magique_core/magique_core.dart';
import 'package:magique_ui/magique_ui.dart';
import 'package:printing/printing.dart';

/// Dedicated External Corporate Client Portal & Mobile Shell.
/// Shows strictly client-scoped KYC, issued Tax Invoices / Pro-Formas / Receipts,
/// official PDF download, and Account Statement ledger.
class ClientShell extends StatefulWidget {
  final ClientPortalSlice clientSlice;
  final bool isSwahili;
  final ValueChanged<bool> onLanguageChanged;

  const ClientShell({
    super.key,
    required this.clientSlice,
    required this.isSwahili,
    required this.onLanguageChanged,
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

  @override
  Widget build(BuildContext context) {
    final sw = widget.isSwahili;
    final slice = widget.clientSlice;
    final profile = slice.profile;
    final invoices = slice.invoices;
    final isWide = MediaQuery.sizeOf(context).width >= 768;

    final receivable = invoices.where((i) => i.isReceivable).toList();
    final totalBilled = receivable.fold<double>(0.0, (s, i) => s + i.grandTotal);
    final totalPaid = receivable.fold<double>(0.0, (s, i) => s + i.amountPaid);
    final balanceDue = receivable.fold<double>(0.0, (s, i) => s + i.balanceDue);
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
                    color: AppColors.cardSurface,
                    borderRadius: AppRadius.radiusLg,
                    border: Border.all(color: AppColors.borderLight),
                  ),
                  child: const MagiqueTableSkeleton(rows: 6, columns: 4),
                ),
              ],
            ),
          )
        : _tabIndex == 0
            ? _buildInvoicesView(sw, profile, totalBilled, totalPaid, balanceDue, overdueCount, filtered)
            : _buildStatementView(sw, slice.statement, totalBilled, totalPaid, balanceDue);

    return Scaffold(
      backgroundColor: AppColors.workspaceBg,
      appBar: AppBar(
        backgroundColor: AppColors.sidebarBg,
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
                    profile?.name ?? (sw ? 'Akaunti ya Mteja' : 'Corporate Client Account'),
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
          IconButton(
            tooltip: sw ? 'Pakia upya' : 'Refresh',
            icon: const Icon(Icons.refresh_rounded, size: 20),
            onPressed: slice.refreshFromApi,
          ),
          PopupMenuButton<String>(
            tooltip: sw ? 'Zaidi' : 'More',
            icon: const Icon(Icons.more_vert_rounded, size: 20),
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
                child: Row(
                  children: [
                    const Icon(Icons.translate_rounded, size: 18, color: AppColors.textPrimary),
                    const SizedBox(width: 10),
                    Text(sw ? 'Switch to English' : 'Badili kwenda Kiswahili'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'logout',
                child: Row(
                  children: [
                    const Icon(Icons.logout_rounded, size: 18, color: AppColors.dangerRed),
                    const SizedBox(width: 10),
                    Text(
                      sw ? 'Ondoka' : 'Sign Out',
                      style: const TextStyle(color: AppColors.dangerRed),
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
          Expanded(
            child: isWide
                ? Row(
                    children: [
                      NavigationRail(
                        backgroundColor: AppColors.cardSurface,
                        selectedIndex: _tabIndex,
                        onDestinationSelected: (i) => setState(() => _tabIndex = i),
                        labelType: NavigationRailLabelType.all,
                        destinations: [
                          NavigationRailDestination(
                            icon: const Icon(Icons.receipt_long_outlined),
                            label: Text(sw ? 'Ankara' : 'Invoices'),
                          ),
                          NavigationRailDestination(
                            icon: const Icon(Icons.account_balance_wallet_outlined),
                            label: Text(sw ? 'Taarifa' : 'Statement'),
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
                  label: sw ? 'Ankara' : 'Invoices',
                ),
                NavigationDestination(
                  icon: const Icon(Icons.account_balance_wallet_outlined),
                  label: sw ? 'Taarifa' : 'Statement',
                ),
              ],
            ),
    );
  }

  Widget _buildInvoicesView(
    bool sw,
    ClientProfile? profile,
    double totalBilled,
    double totalPaid,
    double balanceDue,
    int overdueCount,
    List<Invoice> filtered,
  ) {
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
                color: AppColors.cardSurface,
                borderRadius: AppRadius.radiusLg,
                border: Border.all(color: AppColors.borderLight),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              profile.name,
                              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'TIN: ${profile.tinNumber ?? "N/A"} · ${profile.billingAddress}',
                              style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                            ),
                          ],
                        ),
                      ),
                      if (overdueCount > 0)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppColors.dangerBg,
                            borderRadius: AppRadius.radiusPill,
                            border: Border.all(color: AppColors.dangerRed.withValues(alpha: 0.35)),
                          ),
                          child: Text(
                            sw ? '$overdueCount Zimechelewa' : '$overdueCount Overdue',
                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: AppColors.dangerRed),
                          ),
                        ),
                    ],
                  ),
                  if (totalBilled > 0) ...[
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            sw ? 'Maendeleo ya Malipo ya Akaunti' : 'Account Settlement Progress',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppColors.textMuted),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${((totalPaid / totalBilled).clamp(0.0, 1.0) * 100).round()}%',
                          style: AppTypography.tabularStyle(fontSize: 12, fontWeight: FontWeight.w800, color: AppColors.primaryBlue),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: (totalPaid / totalBilled).clamp(0.0, 1.0),
                        minHeight: 7,
                        backgroundColor: AppColors.subtleSurface,
                        color: balanceDue <= 0 ? AppColors.successGreen : AppColors.primaryBlue,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          MagiqueInteractiveKpiStrip(
            cards: [
              MagiqueInteractiveKpiCard(
                label: sw ? 'Jumla ya Ankara' : 'Total Billed',
                value: formatTzs(totalBilled, compact: true),
                icon: Icons.receipt_long_outlined,
                iconColor: AppColors.primaryBlue,
                iconBg: AppColors.primaryBlueTint,
                isSelected: _docFilter == 'ALL',
                onTap: () => setState(() => _docFilter = 'ALL'),
              ),
              MagiqueInteractiveKpiCard(
                label: sw ? 'Zilizolipwa' : 'Total Paid',
                value: formatTzs(totalPaid, compact: true),
                icon: Icons.check_circle_outline_rounded,
                iconColor: AppColors.successGreen,
                iconBg: AppColors.successBg,
                isSelected: false,
                onTap: () => setState(() => _docFilter = 'ALL'),
              ),
              MagiqueInteractiveKpiCard(
                label: sw ? 'Salio Linalodaiwa' : 'Balance Due',
                value: formatTzs(balanceDue, compact: true),
                icon: Icons.account_balance_wallet_outlined,
                iconColor: balanceDue > 0 ? AppColors.warningAmber : AppColors.successGreen,
                iconBg: balanceDue > 0 ? AppColors.warningBg : AppColors.successBg,
                isSelected: false,
                onTap: () => setState(() => _docFilter = 'TAX'),
              ),
              MagiqueInteractiveKpiCard(
                label: sw ? 'Zilizochelewa' : 'Overdue',
                value: '$overdueCount',
                icon: Icons.warning_amber_rounded,
                iconColor: AppColors.dangerRed,
                iconBg: AppColors.dangerBg,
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
              ChoiceChip(
                label: Text(sw ? 'Zote' : 'All'),
                selected: _docFilter == 'ALL',
                onSelected: (_) => setState(() => _docFilter = 'ALL'),
              ),
              ChoiceChip(
                label: Text(sw ? 'Ankara za Kodi' : 'Tax Invoices'),
                selected: _docFilter == 'TAX',
                onSelected: (_) => setState(() => _docFilter = 'TAX'),
              ),
              ChoiceChip(
                label: Text(sw ? 'Pro-Forma & Nukuu' : 'Pro-Forma & Quotes'),
                selected: _docFilter == 'PROFORMA',
                onSelected: (_) => setState(() => _docFilter = 'PROFORMA'),
              ),
              ChoiceChip(
                label: Text(sw ? 'Zilizochelewa' : 'Overdue'),
                selected: _docFilter == 'OVERDUE',
                onSelected: (_) => setState(() => _docFilter = 'OVERDUE'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (filtered.isEmpty)
            Container(
              decoration: BoxDecoration(
                color: AppColors.cardSurface,
                borderRadius: AppRadius.radiusMd,
                border: Border.all(color: AppColors.borderLight),
              ),
              child: MagiqueEmptyState(
                icon: Icons.receipt_long_outlined,
                title: sw ? 'Hakuna Nyaraka' : 'No Matching Invoices',
                subtitle: sw
                    ? 'Hakuna ankara zinazolingana na kichujio ulichochagua.'
                    : 'No billing documents match your active filter.',
                clearFilterLabel: _docFilter != 'ALL' ? (sw ? 'Onyesha Zote' : 'Show All') : null,
                onClearFilters: _docFilter != 'ALL' ? () => setState(() => _docFilter = 'ALL') : null,
              ),
            )
          else
            for (final inv in filtered)
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.cardSurface,
                  borderRadius: AppRadius.radiusMd,
                  border: Border.all(color: AppColors.borderLight),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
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
                              StatusBadge(status: inv.formattedStatus),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${inv.documentType.label} · ${inv.formatAmount(inv.grandTotal)}'
                            '${inv.balanceDue > 0 ? " (Due: ${inv.formatAmount(inv.balanceDue)})" : ""}',
                            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: () => _downloadPdf(inv),
                      icon: const Icon(Icons.picture_as_pdf_outlined, size: 16),
                      label: const Text('PDF'),
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }

  Widget _buildStatementView(
    bool sw,
    Map<String, dynamic>? statement,
    double totalBilled,
    double totalPaid,
    double balanceDue,
  ) {
    final entries = ((statement?['ledgerEntries'] as List<dynamic>?) ?? const [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.cardSurface,
              borderRadius: AppRadius.radiusLg,
              border: Border.all(color: AppColors.borderLight),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  sw ? 'Muhtasari wa Taarifa ya Akaunti' : 'Account Statement Summary',
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
                ),
                const SizedBox(height: 10),
                MagiqueDetailKeyValueRow(
                  label: sw ? 'Jumla Iliyotozwa' : 'Total Invoiced',
                  value: formatTzs((statement?['totalInvoiced'] as num?)?.toDouble() ?? totalBilled),
                  isTabular: true,
                ),
                MagiqueDetailKeyValueRow(
                  label: sw ? 'Jumla Iliyolipwa' : 'Total Paid',
                  value: formatTzs((statement?['totalPaid'] as num?)?.toDouble() ?? totalPaid),
                  isTabular: true,
                  valueColor: AppColors.successGreen,
                ),
                MagiqueDetailKeyValueRow(
                  label: sw ? 'Salio la Mwisho' : 'Closing Balance',
                  value: formatTzs((statement?['closingBalance'] as num?)?.toDouble() ?? balanceDue),
                  isTabular: true,
                  valueColor: balanceDue > 0 ? AppColors.dangerRed : AppColors.successGreen,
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
                color: AppColors.cardSurface,
                borderRadius: AppRadius.radiusMd,
                border: Border.all(color: AppColors.borderLight),
              ),
              child: Center(
                child: Text(
                  sw ? 'Hakuna miamala kwenye kipindi hiki.' : 'No ledger entries in this statement period.',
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
                  color: AppColors.cardSurface,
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
                    Text(
                      formatTzs(((entry['runningBalance'] as num?) ?? 0).toDouble()),
                      style: AppTypography.tabularStyle(fontSize: 12.5, fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}
