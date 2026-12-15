import 'package:flutter/material.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_core/core/state/app_state.dart';
import 'package:magique_ui/core/theme/app_theme.dart';

class AuditLogsScreen extends StatefulWidget {
  final AppState state;

  const AuditLogsScreen({super.key, required this.state});

  @override
  State<AuditLogsScreen> createState() => _AuditLogsScreenState();
}

class _AuditLogsScreenState extends State<AuditLogsScreen> {
  bool _loading = true;
  String? _selectedModule;
  String? _selectedOperation;
  final _searchCtrl = TextEditingController();
  List<Map<String, dynamic>> _entityChanges = [];
  List<Map<String, dynamic>> _securityLogs = [];
  Map<String, dynamic>? _integrityResult;

  int get _tabIndex => widget.state.subScreenIndex.clamp(0, 2);

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void didUpdateWidget(covariant AuditLogsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state.subScreenIndex != widget.state.subScreenIndex) {
      _loadData();
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    if (!mounted) return;
    setState(() => _loading = true);
    final search = _searchCtrl.text.trim().isEmpty ? null : _searchCtrl.text.trim();

    if (_tabIndex == 0) {
      final res = await ApiService.fetchPagedEntityChanges(
        module: _selectedModule,
        operation: _selectedOperation,
        search: search,
      );
      _entityChanges = (res?['items'] as List?)?.whereType<Map<String, dynamic>>().toList() ?? [];
    } else if (_tabIndex == 1) {
      final res = await ApiService.fetchPagedAuditLogs(search: search);
      _securityLogs = (res?['items'] as List?)?.whereType<Map<String, dynamic>>().toList() ?? [];
    } else {
      _integrityResult = await ApiService.verifyAuditIntegrity();
    }

    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final sw = widget.state.isSwahili;
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      sw ? 'Kumbukumbu za Mfumo (Audit Trail)' : 'System-Wide Audit & Activity Log',
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      sw
                          ? 'Kila kitendo na mabadiliko ya data yanarekodiwa moja kwa moja na kulindwa kwa SHA-256.'
                          : 'Automatic Before/After change tracking across all modules plus tamper-evident SHA-256 security ledger.',
                      style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: _loadData,
                icon: const Icon(Icons.refresh_rounded),
                tooltip: sw ? 'Onyesha upya' : 'Refresh',
              ),
            ],
          ),
          if (_tabIndex != 2) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SizedBox(
                  width: 260,
                  child: TextField(
                    controller: _searchCtrl,
                    onSubmitted: (_) => _loadData(),
                    decoration: InputDecoration(
                      hintText: sw ? 'Tafuta mtumiaji, jedwali...' : 'Search user, entity, column...',
                      prefixIcon: const Icon(Icons.search_rounded, size: 18),
                      isDense: true,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ),
                if (_tabIndex == 0) ...[
                  DropdownButton<String?>(
                    value: _selectedModule,
                    hint: const Text('All Modules'),
                    items: const [
                      DropdownMenuItem(value: null, child: Text('All Modules')),
                      DropdownMenuItem(value: 'Finance', child: Text('Finance')),
                      DropdownMenuItem(value: 'Invoices', child: Text('Invoices')),
                      DropdownMenuItem(value: 'Bar', child: Text('Bar POS')),
                      DropdownMenuItem(value: 'Assets', child: Text('Assets')),
                      DropdownMenuItem(value: 'IAM', child: Text('Users / IAM')),
                      DropdownMenuItem(value: 'System', child: Text('System')),
                    ],
                    onChanged: (v) {
                      setState(() => _selectedModule = v);
                      _loadData();
                    },
                  ),
                  DropdownButton<String?>(
                    value: _selectedOperation,
                    hint: const Text('All Operations'),
                    items: const [
                      DropdownMenuItem(value: null, child: Text('All Operations')),
                      DropdownMenuItem(value: 'Insert', child: Text('Insert')),
                      DropdownMenuItem(value: 'Update', child: Text('Update')),
                      DropdownMenuItem(value: 'Delete', child: Text('Delete')),
                    ],
                    onChanged: (v) {
                      setState(() => _selectedOperation = v);
                      _loadData();
                    },
                  ),
                ],
                ElevatedButton(onPressed: _loadData, child: Text(sw ? 'Chuja' : 'Filter')),
              ],
            ),
          ],
          const SizedBox(height: 16),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : switch (_tabIndex) {
                    0 => _buildEntityChangesList(),
                    1 => _buildSecurityLogsList(),
                    _ => _buildIntegrityView(),
                  },
          ),
        ],
      ),
    );
  }

  Widget _buildEntityChangesList() {
    if (_entityChanges.isEmpty) {
      return const Center(child: Text('No recorded entity changes match your filter.', style: TextStyle(color: AppColors.textMuted)));
    }
    return ListView.separated(
      itemCount: _entityChanges.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, i) {
        final item = _entityChanges[i];
        final op = (item['operation'] ?? 'Update').toString();
        final color = op == 'Insert' ? AppColors.successGreen : (op == 'Delete' ? AppColors.dangerRed : AppColors.primaryBlue);
        return Card(
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10), side: const BorderSide(color: AppColors.borderLight)),
          child: ListTile(
            onTap: () => _openDiffDialog(item),
            leading: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(8)),
              child: Text(op.toUpperCase(), style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 11)),
            ),
            title: Text('${item['module']} • ${item['entityName']} (${item['entityId']})', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
            subtitle: Text(
              'By ${item['actorName']} (${item['actorEmployeeCode']}) • ${item['changedColumns'] ?? 'New/Removed record'}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12),
            ),
            trailing: const Icon(Icons.compare_arrows_rounded, color: AppColors.textSecondary),
          ),
        );
      },
    );
  }

  Widget _buildSecurityLogsList() {
    if (_securityLogs.isEmpty) {
      return const Center(child: Text('No security/API audit records found.', style: TextStyle(color: AppColors.textMuted)));
    }
    return ListView.separated(
      itemCount: _securityLogs.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (_, i) {
        final l = _securityLogs[i];
        final ok = l['isSuccess'] != false;
        return ListTile(
          leading: Icon(ok ? Icons.check_circle_outline : Icons.gpp_bad_outlined, color: ok ? AppColors.successGreen : AppColors.dangerRed),
          title: Text('#${l['sequenceNumber'] ?? ''} • ${l['action'] ?? ''} (${l['category'] ?? ''})', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
          subtitle: Text('${l['actorName'] ?? ''} • ${l['resource'] ?? ''} • ${l['ipAddress'] ?? ''}'),
          trailing: Text(ok ? 'OK' : 'BLOCKED', style: TextStyle(fontWeight: FontWeight.w800, color: ok ? AppColors.successGreen : AppColors.dangerRed, fontSize: 12)),
        );
      },
    );
  }

  Widget _buildIntegrityView() {
    final valid = _integrityResult?['isChainValid'] == true;
    final total = _integrityResult?['totalEntries'] ?? 0;
    return Center(
      child: Card(
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: AppColors.borderLight)),
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                valid ? Icons.verified_rounded : Icons.warning_amber_rounded,
                size: 56,
                color: valid ? AppColors.successGreen : AppColors.dangerRed,
              ),
              const SizedBox(height: 12),
              Text(
                valid ? 'SHA-256 Audit Chain Verified' : 'Audit Chain Alert',
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              Text('Total Verified Entries: $total', style: const TextStyle(fontSize: 14, color: AppColors.textSecondary)),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: _loadData,
                icon: const Icon(Icons.security_rounded),
                label: const Text('Re-Verify Hash Chain'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openDiffDialog(Map<String, dynamic> item) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${item['operation']}: ${item['entityName']}'),
        content: SizedBox(
          width: 560,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Actor: ${item['actorName']} (${item['actorEmployeeCode']})'),
                Text('Timestamp: ${item['timestamp']}'),
                if (item['correlationId'] != null) Text('Trace ID: ${item['correlationId']}'),
                const SizedBox(height: 12),
                const Text('Before (Old Values):', style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.dangerRed)),
                SelectableText(item['oldValuesJson']?.toString() ?? '—', style: const TextStyle(fontFamily: 'monospace', fontSize: 12)),
                const SizedBox(height: 12),
                const Text('After (New Values):', style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.successGreen)),
                SelectableText(item['newValuesJson']?.toString() ?? '—', style: const TextStyle(fontFamily: 'monospace', fontSize: 12)),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
        ],
      ),
    );
  }
}
