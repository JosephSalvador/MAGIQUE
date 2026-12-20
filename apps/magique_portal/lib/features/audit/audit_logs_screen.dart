import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_core/core/state/app_state.dart';
import 'package:magique_ui/magique_ui.dart';

class AuditLogsScreen extends StatefulWidget {
  final AppState state;

  const AuditLogsScreen({super.key, required this.state});

  @override
  State<AuditLogsScreen> createState() => _AuditLogsScreenState();
}

class _AuditLogsScreenState extends State<AuditLogsScreen> {
  bool _loading = true;
  bool _loaded = false;
  int _loadVersion = 0;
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
    final version = ++_loadVersion;
    final tab = _tabIndex;
    if (!_loaded) setState(() => _loading = true);
    final search = _searchCtrl.text.trim().isEmpty ? null : _searchCtrl.text.trim();

    if (_tabIndex == 0) {
      final res = await ApiService.fetchPagedEntityChanges(
        pageSize: 100,
        module: _selectedModule,
        operation: _selectedOperation,
        search: search,
      );
      if (!mounted || version != _loadVersion || tab != _tabIndex) return;
      if (res != null) _entityChanges = (res['items'] as List?)?.whereType<Map<String, dynamic>>().toList() ?? [];
    } else if (_tabIndex == 1) {
      final res = await ApiService.fetchPagedAuditLogs(
        pageSize: 100,
        search: search,
      );
      if (!mounted || version != _loadVersion || tab != _tabIndex) return;
      if (res != null) _securityLogs = (res['items'] as List?)?.whereType<Map<String, dynamic>>().toList() ?? [];
    } else {
      _integrityResult = await ApiService.verifyAuditIntegrity();
    }

    if (mounted && version == _loadVersion) setState(() { _loading = false; _loaded = true; });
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
                    0 => SingleChildScrollView(child: _buildEntityChangesList()),
                    1 => SingleChildScrollView(child: _buildSecurityLogsList()),
                    _ => _buildIntegrityView(),
                  },
          ),
        ],
      ),
    );
  }

  Widget _buildEntityChangesList() {
    final sw = widget.state.isSwahili;
    return MagiqueDataTable<Map<String, dynamic>>(
      items: _entityChanges,
      itemId: (item) => (item['id'] ?? '${item['entityId']}_${item['timestamp']}').toString(),
      title: sw ? 'Mabadiliko ya Data' : 'Entity Changes',
      availablePageSizes: const [10, 20, 50],
      initialPageSize: 10,
      initialSortColumnIndex: 0,
      initialSortAscending: false,
      searchHint: sw ? 'Tafuta mtumiaji, rekodi, au kipengele...' : 'Search staff, record, or field...',
      searchMatcher: (item, q) {
        final entity = _friendlyEntityName((item['entityName'] ?? '').toString(), sw).toLowerCase();
        final record = (_resolveRecordLabel(item) ?? '').toLowerCase();
        final actor = (item['actorName'] ?? '').toString().toLowerCase();
        final module = (item['module'] ?? '').toString().toLowerCase();
        final cols = (_humanizeChangedColumns(item['changedColumns']?.toString(), sw) ?? '').toLowerCase();
        return entity.contains(q) || record.contains(q) || actor.contains(q) || module.contains(q) || cols.contains(q);
      },
      onRowTap: _openDiffDialog,
      mobileCardBuilder: (context, item) {
        final op = (item['operation'] ?? 'Update').toString();
        final tone = op == 'Insert'
            ? TrafficLightTone.green
            : (op == 'Delete' ? TrafficLightTone.red : TrafficLightTone.amber);
        final opBadge = op == 'Insert'
            ? (sw ? 'MPYA' : 'NEW')
            : (op == 'Delete' ? (sw ? 'FUTA' : 'DEL') : (sw ? 'SASISHA' : 'UPDATE'));
        final entityLabel = _friendlyEntityName((item['entityName'] ?? '').toString(), sw);
        final recordLabel = _resolveRecordLabel(item);
        return Container(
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
                      recordLabel != null ? '$entityLabel — $recordLabel' : entityLabel,
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                    ),
                  ),
                  MagiqueStatusBadge.trafficLight(status: opBadge, tone: tone),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                '${item['module']} • ${item['actorName']}',
                style: const TextStyle(color: AppColors.textMuted, fontSize: 11.5),
              ),
            ],
          ),
        );
      },
      columns: [
        MagiqueTableColumn<Map<String, dynamic>>(
          id: 'time',
          label: sw ? 'MUDA' : 'TIME',
          sortable: true,
          comparator: (a, b) => (a['timestamp'] ?? '').toString().compareTo((b['timestamp'] ?? '').toString()),
          cellBuilder: (context, item) {
            final t = (item['timestamp'] ?? '').toString().split('.').first.replaceFirst('T', ' ');
            return Text(
              t,
              style: AppTypography.tabularStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppColors.textMuted),
            );
          },
        ),
        MagiqueTableColumn<Map<String, dynamic>>(
          id: 'operation',
          label: sw ? 'KITENDO' : 'ACTION',
          sortable: true,
          comparator: (a, b) => (a['operation'] ?? '').toString().compareTo((b['operation'] ?? '').toString()),
          cellBuilder: (context, item) {
            final op = (item['operation'] ?? 'Update').toString();
            final tone = op == 'Insert'
                ? TrafficLightTone.green
                : (op == 'Delete' ? TrafficLightTone.red : TrafficLightTone.amber);
            final opBadge = op == 'Insert'
                ? (sw ? 'MPYA' : 'NEW')
                : (op == 'Delete' ? (sw ? 'FUTA' : 'DEL') : (sw ? 'SASISHA' : 'UPDATE'));
            return MagiqueStatusBadge.trafficLight(status: opBadge, tone: tone);
          },
        ),
        MagiqueTableColumn<Map<String, dynamic>>(
          id: 'record',
          label: sw ? 'MODULI & REKODI' : 'MODULE & RECORD',
          sortable: true,
          comparator: (a, b) => (_resolveRecordLabel(a) ?? '').compareTo(_resolveRecordLabel(b) ?? ''),
          cellBuilder: (context, item) {
            final entityLabel = _friendlyEntityName((item['entityName'] ?? '').toString(), sw);
            final recordLabel = _resolveRecordLabel(item);
            return Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  recordLabel != null ? '$entityLabel — $recordLabel' : entityLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
                ),
                Text(
                  (item['module'] ?? '').toString(),
                  style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                ),
              ],
            );
          },
        ),
        MagiqueTableColumn<Map<String, dynamic>>(
          id: 'changes',
          label: sw ? 'MABADILIKO' : 'CHANGES',
          cellBuilder: (context, item) {
            final op = (item['operation'] ?? 'Update').toString();
            final fallbackDetail = op == 'Insert'
                ? (sw ? 'Rekodi mpya imeongezwa' : 'New record created')
                : (op == 'Delete' ? (sw ? 'Rekodi imefutwa' : 'Record removed') : (sw ? 'Imesasishwa' : 'Updated'));
            final text = _humanizeChangedColumns(item['changedColumns']?.toString(), sw) ?? fallbackDetail;
            return Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12));
          },
        ),
        MagiqueTableColumn<Map<String, dynamic>>(
          id: 'actor',
          label: sw ? 'ALIYEFANYA' : 'BY',
          sortable: true,
          comparator: (a, b) => (a['actorName'] ?? '').toString().compareTo((b['actorName'] ?? '').toString()),
          cellBuilder: (context, item) => Text(
            (item['actorName'] ?? '').toString(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }

  Widget _buildSecurityLogsList() {
    final sw = widget.state.isSwahili;
    return MagiqueDataTable<Map<String, dynamic>>(
      items: _securityLogs,
      itemId: (l) => (l['id'] ?? '${l['action']}_${l['timestamp']}').toString(),
      title: sw ? 'Kumbukumbu za Usalama' : 'Security & API Logs',
      availablePageSizes: const [10, 20, 50],
      initialPageSize: 10,
      initialSortColumnIndex: 0,
      initialSortAscending: false,
      searchHint: sw ? 'Tafuta tukio, jina, au kituo...' : 'Search event, staff, or terminal...',
      searchMatcher: (l, q) {
        final actionLabel = _friendlySecurityAction((l['action'] ?? '').toString(), sw).toLowerCase();
        final actor = (l['actorName'] ?? '').toString().toLowerCase();
        final resource = (l['resource'] ?? '').toString().toLowerCase();
        final reason = (l['failureReason'] ?? '').toString().toLowerCase();
        return actionLabel.contains(q) || actor.contains(q) || resource.contains(q) || reason.contains(q);
      },
      mobileCardBuilder: (context, l) {
        final ok = l['isSuccess'] != false;
        return Container(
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
                      _friendlySecurityAction((l['action'] ?? '').toString(), sw),
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                    ),
                  ),
                  MagiqueStatusBadge.trafficLight(
                    status: ok ? (sw ? 'Sawa' : 'OK') : (sw ? 'Imezuiwa' : 'Blocked'),
                    tone: ok ? TrafficLightTone.green : TrafficLightTone.red,
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                '${l['actorName'] ?? ''} • ${(l['timestamp'] ?? '').toString().split('.').first.replaceFirst('T', ' ')}',
                style: const TextStyle(color: AppColors.textMuted, fontSize: 11.5),
              ),
            ],
          ),
        );
      },
      columns: [
        MagiqueTableColumn<Map<String, dynamic>>(
          id: 'time',
          label: sw ? 'MUDA' : 'TIME',
          sortable: true,
          comparator: (a, b) => (a['timestamp'] ?? '').toString().compareTo((b['timestamp'] ?? '').toString()),
          cellBuilder: (context, l) {
            final t = (l['timestamp'] ?? '').toString().split('.').first.replaceFirst('T', ' ');
            return Text(
              t,
              style: AppTypography.tabularStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppColors.textMuted),
            );
          },
        ),
        MagiqueTableColumn<Map<String, dynamic>>(
          id: 'status',
          label: sw ? 'HALI' : 'STATUS',
          sortable: true,
          comparator: (a, b) => (a['isSuccess'] != false ? 1 : 0).compareTo(b['isSuccess'] != false ? 1 : 0),
          cellBuilder: (context, l) {
            final ok = l['isSuccess'] != false;
            return MagiqueStatusBadge.trafficLight(
              status: ok ? (sw ? 'Sawa' : 'OK') : (sw ? 'Imezuiwa' : 'Blocked'),
              tone: ok ? TrafficLightTone.green : TrafficLightTone.red,
            );
          },
        ),
        MagiqueTableColumn<Map<String, dynamic>>(
          id: 'event',
          label: sw ? 'TUKIO' : 'EVENT',
          sortable: true,
          comparator: (a, b) => _friendlySecurityAction((a['action'] ?? '').toString(), sw)
              .compareTo(_friendlySecurityAction((b['action'] ?? '').toString(), sw)),
          cellBuilder: (context, l) => Text(
            _friendlySecurityAction((l['action'] ?? '').toString(), sw),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
          ),
        ),
        MagiqueTableColumn<Map<String, dynamic>>(
          id: 'actor',
          label: sw ? 'MFANYAKAZI' : 'STAFF',
          sortable: true,
          comparator: (a, b) => (a['actorName'] ?? '').toString().compareTo((b['actorName'] ?? '').toString()),
          cellBuilder: (context, l) => Text(
            (l['actorName'] ?? '').toString(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
        ),
        MagiqueTableColumn<Map<String, dynamic>>(
          id: 'details',
          label: sw ? 'KITUO / MAELEZO' : 'TERMINAL / DETAILS',
          cellBuilder: (context, l) {
            final rawIp = (l['ipAddress'] ?? '').toString().trim();
            final ipLabel = (rawIp == '::1' || rawIp == '127.0.0.1' || rawIp.isEmpty)
                ? (sw ? 'Kituo cha Ndani' : 'Local Terminal')
                : rawIp;
            final reason = (l['failureReason'] ?? '').toString().trim();
            final resource = (l['resource'] ?? '').toString().trim();
            final detail = reason.isNotEmpty ? reason : '$resource • $ipLabel';
            return Text(detail, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12));
          },
        ),
      ],
    );
  }

  Widget _buildIntegrityView() {
    final sw = widget.state.isSwahili;
    final valid = (_integrityResult?['isTamperFree'] ?? _integrityResult?['isChainValid']) == true;
    final total = _integrityResult?['verifiedRecordsCount'] ?? _integrityResult?['totalEntries'] ?? 0;
    final details = (_integrityResult?['details'] ?? '').toString().trim();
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
                valid
                    ? (sw ? 'Mnyororo wa Usalama (SHA-256) Umethibitishwa' : 'SHA-256 Audit Chain Verified')
                    : (sw ? 'Tahadhari ya Mnyororo wa Ukaguzi' : 'Audit Chain Alert'),
                style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                sw ? 'Jumla ya Kumbukumbu Zilizohakikiwa: $total' : 'Total Verified Entries: $total',
                style: const TextStyle(fontSize: 14, color: AppColors.textSecondary, fontWeight: FontWeight.w600),
              ),
              if (details.isNotEmpty) ...[
                const SizedBox(height: 8),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Text(
                    details,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 12.5, color: AppColors.textMuted),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: _loadData,
                icon: const Icon(Icons.security_rounded),
                label: Text(sw ? 'Hakiki Tena' : 'Re-Verify Hash Chain'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openDiffDialog(Map<String, dynamic> item) {
    final sw = widget.state.isSwahili;
    final op = (item['operation'] ?? 'Update').toString();
    final opLabel = op == 'Insert'
        ? (sw ? 'Imetengenezwa' : 'Created')
        : (op == 'Delete' ? (sw ? 'Imefutwa' : 'Deleted') : (sw ? 'Imesasishwa' : 'Updated'));
    final entityLabel = _friendlyEntityName((item['entityName'] ?? '').toString(), sw);
    final recordLabel = _resolveRecordLabel(item);
    final oldMap = _parseJsonMap(item['oldValuesJson']);
    final newMap = _parseJsonMap(item['newValuesJson']);
    final rows = _buildReadableDiffRows(op, oldMap, newMap, sw);
    final formattedTime = (item['timestamp'] ?? '').toString().split('.').first.replaceFirst('T', ' ');

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: Row(
          children: [
            Expanded(
              child: Text(
                recordLabel != null ? '$opLabel: $entityLabel — $recordLabel' : '$opLabel: $entityLabel',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: 560,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.subtleSurface,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.borderLight),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _metaLine(sw ? 'Aliyefanya' : 'By', '${item['actorName']} (${item['actorEmployeeCode']})'),
                      const SizedBox(height: 4),
                      _metaLine(sw ? 'Muda' : 'Time', formattedTime),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  op == 'Update'
                      ? (sw ? 'Mabadiliko Yaliyofanyika' : 'Changes Made')
                      : (sw ? 'Taarifa za Rekodi' : 'Record Details'),
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
                ),
                const SizedBox(height: 8),
                if (rows.isEmpty)
                  Text(
                    sw ? 'Hakuna mabadiliko ya kuonyesha.' : 'No displayable changes.',
                    style: const TextStyle(fontSize: 12.5, color: AppColors.textMuted),
                  )
                else
                  Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.borderLight),
                    ),
                    child: Column(
                      children: [
                        for (int idx = 0; idx < rows.length; idx++) ...[
                          if (idx > 0) const Divider(height: 1, color: AppColors.borderLight),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                SizedBox(
                                  width: 155,
                                  child: Text(
                                    rows[idx].label,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: rows[idx].before != null
                                      ? Wrap(
                                          spacing: 6,
                                          runSpacing: 4,
                                          crossAxisAlignment: WrapCrossAlignment.center,
                                          children: [
                                            Text(
                                              rows[idx].before!,
                                              style: const TextStyle(
                                                fontSize: 12.5,
                                                color: AppColors.dangerRed,
                                                decoration: TextDecoration.lineThrough,
                                              ),
                                            ),
                                            const Icon(Icons.arrow_forward_rounded, size: 14, color: AppColors.textMuted),
                                            Text(
                                              rows[idx].after,
                                              style: const TextStyle(
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.w700,
                                                color: AppColors.successGreen,
                                              ),
                                            ),
                                          ],
                                        )
                                      : Text(
                                          rows[idx].after,
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.textPrimary,
                                          ),
                                        ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                const SizedBox(height: 10),
                ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  dense: true,
                  title: Text(
                    sw ? 'Maelezo ya Kiufundi (Technical IDs)' : 'Technical Metadata',
                    style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppColors.textMuted),
                  ),
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: SelectableText(
                        'Record ID: ${item['entityId'] ?? '—'}\nTrace ID: ${item['correlationId'] ?? '—'}',
                        style: const TextStyle(fontFamily: 'monospace', fontSize: 11, color: AppColors.textMuted),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primaryBlue, foregroundColor: Colors.white),
            child: Text(sw ? 'Funga' : 'Close'),
          ),
        ],
      ),
    );
  }

  Widget _metaLine(String label, String value) {
    return Row(
      children: [
        SizedBox(
          width: 72,
          child: Text(label, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary, fontWeight: FontWeight.w600)),
        ),
        Expanded(
          child: Text(value, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
        ),
      ],
    );
  }

  Map<String, dynamic> _parseJsonMap(dynamic raw) {
    if (raw == null) return const {};
    final str = raw.toString().trim();
    if (str.isEmpty || str == 'null') return const {};
    try {
      final decoded = jsonDecode(str);
      if (decoded is Map) {
        return decoded.map((k, v) => MapEntry(k.toString(), v));
      }
    } catch (_) {}
    return const {};
  }

  static const Set<String> _hiddenAuditFields = {
    'Id',
    'PasswordHash',
    'PasswordSalt',
    'PinHash',
    'PinSalt',
    'SecurityStamp',
    'PendingInitialPassword',
    'PendingInitialPin',
    'BusinessUnitId',
    'DepartmentId',
    'ActivatedByUserId',
    'GoogleSubjectId',
    'CreatedAt',
    'UpdatedAt',
    'AdditionalBusinessUnitIdsCsv',
  };

  List<({String label, String? before, String after})> _buildReadableDiffRows(
    String op,
    Map<String, dynamic> oldMap,
    Map<String, dynamic> newMap,
    bool sw,
  ) {
    final rows = <({String label, String? before, String after})>[];
    if (op == 'Update' && oldMap.isNotEmpty && newMap.isNotEmpty) {
      final keys = {...oldMap.keys, ...newMap.keys};
      for (final k in keys) {
        if (_hiddenAuditFields.contains(k)) continue;
        final oldVal = _formatAuditValue(k, oldMap[k], sw);
        final newVal = _formatAuditValue(k, newMap[k], sw);
        if (oldVal == newVal) continue;
        rows.add((label: _friendlyFieldLabel(k, sw), before: oldVal, after: newVal));
      }
      return rows;
    }
    final source = op == 'Delete' ? oldMap : (newMap.isNotEmpty ? newMap : oldMap);
    for (final entry in source.entries) {
      if (_hiddenAuditFields.contains(entry.key)) continue;
      if (entry.value == null || entry.value.toString().trim().isEmpty) continue;
      rows.add((
        label: _friendlyFieldLabel(entry.key, sw),
        before: null,
        after: _formatAuditValue(entry.key, entry.value, sw),
      ));
    }
    return rows;
  }

  String _friendlyFieldLabel(String key, bool sw) {
    switch (key) {
      case 'FullName':
        return sw ? 'Jina Kamili' : 'Full Name';
      case 'EmployeeCode':
        return sw ? 'Namba ya Mfanyakazi' : 'Employee Code';
      case 'Email':
        return sw ? 'Barua Pepe' : 'Email';
      case 'Department':
        return sw ? 'Idara' : 'Department';
      case 'BusinessUnitName':
        return sw ? 'Kitengo / Tawi' : 'Business Unit';
      case 'OfficeLocation':
        return sw ? 'Mahali' : 'Location';
      case 'Role':
        return sw ? 'Cheo Kikuu' : 'Primary Role';
      case 'SecondaryRolesCsv':
        return sw ? 'Vyeo Vya Ziada' : 'Secondary Roles';
      case 'AccountStatus':
        return sw ? 'Hali ya Akaunti' : 'Account Status';
      case 'IsLocked':
        return sw ? 'Imefungwa' : 'Locked';
      case 'PinResetDue':
        return sw ? 'Inahitaji Kubadili PIN' : 'PIN Reset Due';
      case 'MustChangePassword':
        return sw ? 'Inahitaji Kubadili Nywila' : 'Password Change Due';
      case 'FailedLoginAttempts':
        return sw ? 'Majaribio Mabaya (Nywila)' : 'Failed Logins';
      case 'FailedPinAttempts':
        return sw ? 'Majaribio Mabaya (PIN)' : 'Failed PINs';
      case 'CurrentValue':
        return sw ? 'Thamani ya Sasa' : 'Current Value';
      default:
        return key.replaceAllMapped(RegExp(r'([a-z])([A-Z])'), (m) => '${m[1]} ${m[2]}');
    }
  }

  String _formatAuditValue(String key, dynamic val, bool sw) {
    if (val == null) return '—';
    if (val is bool) return val ? (sw ? 'Ndiyo' : 'Yes') : (sw ? 'Hapana' : 'No');
    final s = val.toString().trim();
    if (s.isEmpty) return '—';
    if (s == '***REDACTED***') return sw ? 'Imefichwa (Salama)' : 'Protected';
    if (key == 'AccountStatus') {
      return switch (s) {
        '0' => sw ? 'Inasubiri' : 'Pending',
        '1' => sw ? 'Hai' : 'Active',
        '2' => sw ? 'Imefungwa' : 'Locked',
        '3' => sw ? 'Imekataliwa' : 'Rejected',
        '4' => sw ? 'Imezimwa' : 'Deactivated',
        _ => s,
      };
    }
    return s;
  }

  String _friendlyEntityName(String raw, bool sw) {
    switch (raw) {
      case 'IdentityCodeSequence':
        return sw ? 'Namba ya Usajili (Sequence)' : 'Code Sequence';
      case 'Notification':
        return sw ? 'Taarifa ya Mfumo' : 'Notification';
      case 'EmployeeUser':
        return sw ? 'Akaunti ya Mfanyakazi' : 'Staff Account';
      case 'BarOrder':
        return sw ? 'Oda ya POS' : 'POS Order';
      case 'BarProduct':
        return sw ? 'Bidhaa / Menyu' : 'Menu / Stock Item';
      case 'BarShift':
        return sw ? 'Zamu ya Mauzo' : 'Sales Shift';
      case 'VenueTable':
        return sw ? 'Meza / Chumba' : 'Table / Room';
      case 'Invoice':
        return sw ? 'Ankara' : 'Invoice';
      case 'AssetItem':
        return sw ? 'Kifaa / Mali' : 'Asset Item';
      default:
        return raw.replaceAllMapped(RegExp(r'([a-z])([A-Z])'), (m) => '${m[1]} ${m[2]}');
    }
  }

  String? _resolveRecordLabel(Map<String, dynamic> item) {
    for (final key in ['newValuesJson', 'oldValuesJson']) {
      final raw = item[key]?.toString();
      if (raw == null || raw.trim().isEmpty) continue;
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          for (final field in [
            'FullName',
            'fullName',
            'Name',
            'name',
            'Title',
            'title',
            'EmployeeCode',
            'employeeCode',
            'OrderNumber',
            'orderNumber',
            'InvoiceNumber',
            'invoiceNumber',
            'TableLabel',
            'tableLabel',
            'Code',
            'code',
            'Prefix',
            'prefix',
            'Email',
            'email',
          ]) {
            final val = decoded[field]?.toString().trim();
            if (val != null && val.isNotEmpty) return val;
          }
        }
      } catch (_) {}
    }
    final id = item['entityId']?.toString().trim() ?? '';
    if (id.isEmpty) return null;
    // Match against loaded staff roster so EmployeeUser updates show the staff name instead of a hex ID
    final entityName = (item['entityName'] ?? '').toString();
    if (entityName == 'EmployeeUser') {
      for (final emp in widget.state.employees) {
        if (emp.id.toLowerCase() == id.toLowerCase()) {
          return '${emp.name} (${emp.code})';
        }
      }
    }
    if (id.length >= 8 && id.contains('-')) {
      return '#${id.substring(0, 6).toUpperCase()}';
    }
    return id;
  }

  String? _humanizeChangedColumns(String? raw, bool sw) {
    if (raw == null || raw.trim().isEmpty) return null;
    final parts = raw
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    final filtered = parts.where((p) => p != 'UpdatedAt').toList();
    final cols = filtered.isNotEmpty ? filtered : parts;
    return cols.map((c) => _friendlyFieldLabel(c, sw)).join(', ');
  }

  String _friendlySecurityAction(String action, bool sw) {
    switch (action) {
      case 'LOGIN_SUCCESS':
        return sw ? 'Kuingia Kumefanikiwa' : 'Signed In';
      case 'LOGIN_BAD_CREDENTIALS':
        return sw ? 'Jaribio la Kuingia (Nywila Si Sahihi)' : 'Failed Login (Wrong Password)';
      case 'TERMINAL_LOGIN_SUCCESS':
        return sw ? 'Kuingia Kwenye Kituo (PIN)' : 'Terminal PIN Sign-In';
      case 'TERMINAL_PIN_FAILED':
        return sw ? 'PIN ya Kituo Si Sahihi' : 'Wrong Terminal PIN';
      case 'STAFF_INVITED_AND_ACTIVATED':
        return sw ? 'Mfanyakazi Mpya Amesajiliwa' : 'Staff Registered & Activated';
      case 'PASSWORD_CHANGED':
        return sw ? 'Nywila Imebadilishwa' : 'Password Changed';
      case 'PIN_CHANGED':
        return sw ? 'PIN Imebadilishwa' : 'PIN Changed';
      case 'ACCOUNT_UNLOCKED':
        return sw ? 'Akaunti Imefunguliwa' : 'Account Unlocked';
      case 'ACCOUNT_LOCKED':
      case 'ACCOUNT_LOCKED_PASSWORD_BRUTE_FORCE':
      case 'ACCOUNT_LOCKED_PIN_CHANGE':
        return sw ? 'Akaunti Imefungwa Kiusalama' : 'Account Security Lockout';
      case 'API_POST':
        return sw ? 'Kitendo cha Mfumo (POST)' : 'System Update (POST)';
      default:
        return action.replaceAll('_', ' ');
    }
  }
}
