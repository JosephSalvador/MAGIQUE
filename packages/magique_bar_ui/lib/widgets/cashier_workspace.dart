import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:magique_core/core/models/bar_models.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_core/core/services/bar_offline_till.dart';
import 'package:magique_hardware/services/bar_bill.dart';
import 'cashier_reports.dart';

/// Cashier settlement desk. The server is authoritative for balances and approvals.
/// No cash drawer, float, or owner operational approval is part of this workflow.
class CashierWorkspace extends StatefulWidget {
  final BarWorkspaceSnapshot snapshot;
  final bool isSwahili;
  final bool canConfirmPayments;
  final VoidCallback onRefresh;
  final void Function(String message, {bool isError}) onNotify;
  final VoidCallback? onPrinterSettings, onLock, onSignOut, onLanguage;
  final bool managerApprovalsOnly;
  final Future<Map<String, dynamic>> Function(
      String action, Map<String, dynamic> body)? request;

  const CashierWorkspace({
    super.key,
    required this.snapshot,
    required this.isSwahili,
    this.canConfirmPayments = true,
    required this.onRefresh,
    required this.onNotify,
    this.onPrinterSettings,
    this.onLock,
    this.onSignOut,
    this.onLanguage,
    this.managerApprovalsOnly = false,
    this.request,
  });

  @override
  State<CashierWorkspace> createState() => _CashierWorkspaceState();
}

class _CashierWorkspaceState extends State<CashierWorkspace> {
  // Odoo-inspired Magique Cashier design tokens
  static const Color _plum = Color(0xFF714B67);
  static const Color _plumSoft = Color(0xFFF4EEF2);
  static const Color _canvas = Color(0xFFF3F4F6);
  static const Color _surface = Color(0xFFFFFFFF);
  static const Color _border = Color(0xFFE2E8F0);
  static const Color _inputBorder = Color(0xFFCBD5E1);
  static const Color _divider = Color(0xFFE5E7EB);
  static const Color _ink = Color(0xFF111827);
  static const Color _muted = Color(0xFF64748B);
  static const Color _teal = Color(0xFF0F766E);
  static const Color _tealSoft = Color(0xFFECFDF5);
  static const Color _amber = Color(0xFFB45309);
  static const Color _amberSoft = Color(0xFFFFFBEB);
  static const Color _blue = Color(0xFF1D4ED8);
  static const Color _blueSoft = Color(0xFFEFF6FF);
  static const Color _danger = Color(0xFFDC2626);
  static const Color _rowTint = Color(0xFFF8FAFC);

  static const _tabular = [FontFeature.tabularFigures()];

  int _tab = 0, _page = 0;
  bool _loading = true, _busy = false;
  String? _error, _waiterId, _accountId, _selectedBillId;
  String _method = 'Cash',
      _waiterSearch = '',
      _billSearch = '',
      _billFilter = 'All';
  String _requestType = 'Expense',
      _reportType = 'shift_summary',
      _reportView = 'Summary';
  String? _reportWaiter, _reportMethod, _reportAccount;
  int _reportPage = 0;
  DateTime _from = DateTime.now(), _to = DateTime.now();
  Map<String, dynamic> _data = {};
  Map<String, dynamic>? _lastReceipt, _retryCommand;

  final _amount = TextEditingController();
  final _reference = TextEditingController();
  final _debtAmount = TextEditingController();
  final _debtReference = TextEditingController();
  final _accountName = TextEditingController();
  final _reason = TextEditingController();
  final _payee = TextEditingController();
  final _requestAmount = TextEditingController();
  final _waiterSearchCtrl = TextEditingController();
  final _billSearchCtrl = TextEditingController();
  final _accountSearchCtrl = TextEditingController();
  String _accountFilter = 'ALL'; // ALL | STAFF | DEBT

  String? _resourceId;
  bool _newAccount = false;
  final Set<String> _selectedBills = {};
  Timer? _poll;
  int _loadGeneration = 0;

  Future<Map<String, dynamic>> _request(
          String action, Map<String, dynamic> body) =>
      widget.request?.call(action, body) ??
      ApiService.barControls(_unit, action: action, body: body);

  String t(String sw, String en) => widget.isSwahili ? sw : en;

  String money(Object? value) =>
      BarBill.money(value is num ? value : num.tryParse('$value') ?? 0);

  double number(Object? value) =>
      value is num ? value.toDouble() : double.tryParse('$value') ?? 0;

  List<Map<String, dynamic>> rows(Object? value) => value is List
      ? value.whereType<Map>().map((r) => Map<String, dynamic>.from(r)).toList()
      : [];

  List<Map<String, dynamic>> get _waiters => rows(_data['waiters']);
  List<Map<String, dynamic>> get _bills => rows(_data['bills']);
  List<Map<String, dynamic>> get _accounts => rows(_data['accounts']);
  List<Map<String, dynamic>> get _requests => rows(_data['requests']);
  List<Map<String, dynamic>> get _receipts => rows(_data['receipts']);
  List<Map<String, dynamic>> get _submissions => rows(_data['submissions']);

  Map<String, dynamic>? get _localSync => _data['localSync'] is Map
      ? Map<String, dynamic>.from(_data['localSync'] as Map)
      : null;
  bool get _isLocalFirst => _localSync?['localFirst'] == true;
  int get _pendingSyncCount => _localSync?['pendingCount'] is num
      ? (_localSync!['pendingCount'] as num).toInt()
      : 0;
  List<Map<String, dynamic>> get _syncConflicts =>
      rows(_localSync?['conflicts']);

  Future<void> _syncNow() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      if (!kIsWeb && widget.request == null) {
        final synced = await BarOfflineTill.instance.sync();
        if (mounted && synced > 0) {
          widget.onNotify(
            t('Rekodi $synced zimesawazishwa na server.',
                'Synced $synced local records to server.'),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        widget.onNotify(
          t('Mtandao haujarudi bado — rekodi zako ziko salama kwenye kifaa.',
              'Still offline — your records remain safely stored on this device.'),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        await _load(silent: true);
      }
    }
  }

  List<Map<String, dynamic>> get _sortedWaiters {
    final list = List<Map<String, dynamic>>.from(_waiters);
    list.sort((a, b) {
      final ra = number(a['remaining']);
      final rb = number(b['remaining']);
      final aHasBal = ra > 0 ? 1 : 0;
      final bHasBal = rb > 0 ? 1 : 0;
      if (aHasBal != bHasBal) return bHasBal.compareTo(aHasBal);
      if (rb != ra) return rb.compareTo(ra);
      return '${a['name']}'.compareTo('${b['name']}');
    });
    return list;
  }

  Map<String, dynamic>? get _waiter =>
      _waiters.where((w) => w['id'] == _waiterId).firstOrNull;
  Map<String, dynamic>? get _account =>
      _accounts.where((a) => a['id'] == _accountId).firstOrNull;

  String get _actorId => (_data['actor']?['id'] ?? '').toString();
  String get _actorName => (_data['actor']?['fullName'] ?? '').toString();
  String get _unit => widget.snapshot.businessUnitId ?? '';

  List<Map<String, dynamic>> get _waiterBills =>
      _bills.where((b) => b['waiterId'] == _waiterId).toList();
  List<Map<String, dynamic>> get _waiterEntries =>
      _receipts.where((e) => e['waiterId'] == _waiterId).toList();

  @override
  void initState() {
    super.initState();
    _load();
    _poll = Timer.periodic(const Duration(seconds: 25), (_) {
      if (!_busy) _load(silent: true);
    });
  }

  @override
  void didUpdateWidget(covariant CashierWorkspace oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.snapshot.businessUnitId != widget.snapshot.businessUnitId) {
      _data = {};
      _waiterId = null;
      _accountId = null;
      _selectedBillId = null;
      _selectedBills.clear();
      _tab = 0;
      _load();
    }
  }

  @override
  void dispose() {
    _poll?.cancel();
    for (final c in [
      _amount,
      _reference,
      _debtAmount,
      _debtReference,
      _accountName,
      _reason,
      _payee,
      _requestAmount,
      _waiterSearchCtrl,
      _billSearchCtrl,
      _accountSearchCtrl,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  String _uuid() {
    final r = Random.secure();
    final b = List<int>.generate(16, (_) => r.nextInt(256));
    b[6] = (b[6] & 15) | 64;
    b[8] = (b[8] & 63) | 128;
    final h = b.map((v) => v.toRadixString(16).padLeft(2, '0')).join();
    return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
  }

  Future<void> _load({bool silent = false}) async {
    final generation = ++_loadGeneration;
    final unit = _unit;
    if (unit.isEmpty) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = t('Chagua eneo.', 'Select a venue.');
        });
      }
      return;
    }
    if (!silent && mounted) setState(() => _loading = true);
    final result = await _request('cashier/workspace', {});
    if (!mounted || unit != _unit || generation != _loadGeneration) return;
    setState(() {
      _loading = false;
      if (result['error'] != null) {
        _error = result['error'].toString();
        return;
      }
      _error = null;
      _data = result;
      if (!_waiters.any((w) => w['id'] == _waiterId)) {
        _waiterId = _sortedWaiters.firstOrNull?['id']?.toString();
      }
      if (!_accounts.any((a) => a['id'] == _accountId)) {
        _accountId = _accounts.firstOrNull?['id']?.toString();
      }
      if (!_bills.any((b) => b['id'] == _selectedBillId)) {
        _selectedBillId = _bills.firstOrNull?['id']?.toString();
      }
      _selectedBills.removeWhere((id) => !_bills.any((b) =>
          b['id'] == id &&
          number(b['remaining']) > 0 &&
          b['pendingSigned'] != true));
    });
  }

  Future<Map<String, dynamic>?> _command(Map<String, dynamic> body,
      {bool retry = false}) async {
    if (_busy || !widget.canConfirmPayments) return null;
    if (_retryCommand != null && !retry) {
      widget.onNotify(
          t('Kuna ombi halijathibitishwa. Jaribu ombi lilelile tena.',
              'An earlier request is unconfirmed. Retry that request first.'),
          isError: true);
      return null;
    }
    final payload = retry
        ? _retryCommand!
        : <String, dynamic>{'requestId': _uuid(), ...body};
    ++_loadGeneration;
    setState(() {
      _busy = true;
      _retryCommand = payload;
    });
    try {
      final result = await _request('cashier/command', payload);
      if (!mounted) return null;
      if (result['error'] != null) {
        final status = result['statusCode'];
        if (status is int && status >= 400 && status < 500 && status != 408) {
          _retryCommand = null;
        }
        widget.onNotify(result['error'].toString(), isError: true);
        return null;
      }
      _retryCommand = null;
      if (result['receipt'] is Map) {
        _lastReceipt = Map<String, dynamic>.from(result['receipt']);
      }
      await _load(silent: true);
      widget.onRefresh();
      return result;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<String?> _ask(String title,
      {String? hint, bool secret = false}) async {
    final c = TextEditingController();
    final value = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: c,
          obscureText: secret,
          autofocus: true,
          keyboardType: secret ? TextInputType.number : TextInputType.text,
          maxLength: secret ? 12 : 500,
          decoration: InputDecoration(
            hintText: hint,
            border: const OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(t('Rudi', 'Cancel')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: _plum,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () {
              if (c.text.trim().isNotEmpty) Navigator.pop(ctx, c.text.trim());
            },
            child: Text(t('Endelea', 'Continue')),
          ),
        ],
      ),
    );
    c.dispose();
    return value;
  }

  Future<bool> _confirm(String title, String detail) async =>
      await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(title),
          content: Text(detail),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(t('Rudi', 'Cancel')),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: _plum,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8)),
              ),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(t('Thibitisha', 'Confirm')),
            ),
          ],
        ),
      ) ??
      false;

  // ---------- Clean Odoo-inspired UI primitives ----------

  Widget _card(Widget child, {EdgeInsetsGeometry? padding, Color? color}) =>
      Container(
        decoration: BoxDecoration(
          color: color ?? _surface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: _border),
        ),
        padding: padding ?? const EdgeInsets.all(20),
        child: child,
      );

  Widget _tintedBanner(Widget child,
          {EdgeInsetsGeometry? padding, Color? color}) =>
      Container(
        decoration: BoxDecoration(
          color: color ?? _plumSoft,
          borderRadius: BorderRadius.circular(8),
        ),
        padding: padding ?? const EdgeInsets.all(16),
        child: child,
      );

  Widget _badge(String text, {required Color fg, required Color bg}) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          text,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: fg,
          ),
        ),
      );

  Widget _heading(String text, {String? subtitle, Widget? trailing}) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    text,
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                      color: _ink,
                    ),
                  ),
                  if (subtitle != null && subtitle.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(fontSize: 13, color: _muted),
                    ),
                  ],
                ],
              ),
            ),
            if (trailing != null) trailing,
          ],
        ),
      );

  Widget _subHeading(String text, {Widget? trailing}) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(
          children: [
            Expanded(
              child: Text(
                text,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: _ink,
                ),
              ),
            ),
            if (trailing != null) trailing,
          ],
        ),
      );

  Widget _actions(List<Widget> children) =>
      Wrap(spacing: 10, runSpacing: 10, children: children);

  Widget _button(
    String label,
    VoidCallback action, {
    bool primary = false,
    bool enabled = true,
    bool fullWidth = false,
    Color? primaryColor,
  }) {
    final style = primary
        ? FilledButton.styleFrom(
            backgroundColor: primaryColor ?? _plum,
            foregroundColor: Colors.white,
            disabledBackgroundColor:
                (primaryColor ?? _plum).withValues(alpha: 0.4),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          )
        : OutlinedButton.styleFrom(
            backgroundColor: _surface,
            foregroundColor: _ink,
            side: const BorderSide(color: _border),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          );
    final labelWidget = Text(
      label,
      style: TextStyle(
        fontSize: 13.5,
        fontWeight: primary ? FontWeight.w600 : FontWeight.w500,
      ),
    );
    final btn = primary
        ? FilledButton(
            style: style,
            onPressed: _busy || !enabled ? null : action,
            child: labelWidget,
          )
        : OutlinedButton(
            style: style,
            onPressed: _busy || !enabled ? null : action,
            child: labelWidget,
          );
    return fullWidth ? SizedBox(width: double.infinity, child: btn) : btn;
  }

  InputDecoration _inputDecoration({
    String? labelText,
    String? hintText,
    Widget? prefixIcon,
    bool invisibleLabel = false,
    bool rightAlignedBig = false,
  }) =>
      InputDecoration(
        labelText: labelText,
        hintText: hintText,
        prefixIcon: prefixIcon,
        floatingLabelBehavior: invisibleLabel
            ? FloatingLabelBehavior.always
            : FloatingLabelBehavior.auto,
        filled: true,
        fillColor: _surface,
        isDense: true,
        contentPadding: EdgeInsets.symmetric(
          horizontal: 13,
          vertical: rightAlignedBig ? 14 : 13,
        ),
        hintStyle: rightAlignedBig
            ? const TextStyle(
                color: _muted,
                fontSize: 22,
                fontWeight: FontWeight.w600,
                fontFeatures: _tabular,
              )
            : const TextStyle(color: _muted, fontSize: 14),
        labelStyle: invisibleLabel
            ? const TextStyle(
                color: Colors.transparent,
                fontSize: 0.01,
                height: 0.01,
              )
            : const TextStyle(color: _muted, fontSize: 13.5),
        floatingLabelStyle: invisibleLabel
            ? const TextStyle(
                color: Colors.transparent,
                fontSize: 0.01,
                height: 0.01,
              )
            : const TextStyle(color: _plum, fontSize: 12.5),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: _inputBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: _inputBorder),
        ),
        disabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: _border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: _plum, width: 1.5),
        ),
      );

  Widget _fieldBlock(
    String caption,
    Widget input, {
    double bottomSpacing = 14,
  }) =>
      Padding(
        padding: EdgeInsets.only(bottom: bottomSpacing),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              caption,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: _ink,
              ),
            ),
            const SizedBox(height: 6),
            input,
          ],
        ),
      );

  Widget _textField(
    String label,
    TextEditingController c, {
    bool numeric = false,
    String? hint,
    String? caption,
    bool rightAlignedBig = false,
    double bottomSpacing = 14,
    ValueChanged<String>? onChanged,
  }) {
    final useInvisibleLabel = caption != null;
    final field = TextField(
      controller: c,
      onChanged: onChanged,
      textAlign: rightAlignedBig ? TextAlign.right : TextAlign.start,
      style: rightAlignedBig
          ? const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w700,
              color: _ink,
              fontFeatures: _tabular,
            )
          : const TextStyle(fontSize: 14, color: _ink),
      keyboardType: numeric
          ? const TextInputType.numberWithOptions(decimal: true)
          : TextInputType.text,
      decoration: _inputDecoration(
        labelText: label,
        hintText: hint,
        invisibleLabel: useInvisibleLabel,
        rightAlignedBig: rightAlignedBig,
      ),
    );
    if (caption != null) {
      return _fieldBlock(caption, field, bottomSpacing: bottomSpacing);
    }
    return Padding(
      padding: EdgeInsets.only(bottom: bottomSpacing),
      child: field,
    );
  }

  Widget _select(
    String label,
    String? value,
    List<(String, String)> options,
    ValueChanged<String?> changed, {
    String? caption,
  }) {
    final dropdown = DropdownButtonFormField<String>(
      key: ValueKey('$label:$value'),
      initialValue: options.any((o) => o.$1 == value) ? value : null,
      isExpanded: true,
      icon: const Icon(Icons.keyboard_arrow_down_rounded, color: _ink),
      decoration: _inputDecoration(
        labelText: caption == null ? label : null,
      ),
      dropdownColor: _surface,
      items: options
          .map((o) => DropdownMenuItem(
                value: o.$1,
                child: Text(
                  o.$2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 14, color: _ink),
                ),
              ))
          .toList(),
      onChanged: _busy ? null : changed,
    );
    if (caption != null) {
      return _fieldBlock(caption, dropdown);
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: dropdown,
    );
  }

  Widget _twoCol(Widget left, Widget right, {double breakpoint = 680}) =>
      LayoutBuilder(
        builder: (context, c) {
          if (c.maxWidth < breakpoint) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [left, right],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: left),
              const SizedBox(width: 16),
              Expanded(child: right),
            ],
          );
        },
      );

  Widget _halfWidth(Widget child, {double breakpoint = 680}) => LayoutBuilder(
        builder: (context, c) {
          if (c.maxWidth < breakpoint) return child;
          return Row(
            children: [
              Expanded(child: child),
              const SizedBox(width: 16),
              const Expanded(child: SizedBox.shrink()),
            ],
          );
        },
      );

  /// Full-width responsive table with right-aligned numeric columns & optional highlighted last row.
  Widget _table(
    List<String> headers,
    List<List<String>> values, {
    void Function(int)? onTap,
    Set<int> numericCols = const {},
    bool highlightLastRow = false,
  }) {
    if (values.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 18),
        child: Text(
          t('Hakuna taarifa.', 'No records.'),
          style: const TextStyle(color: _muted, fontSize: 13.5),
        ),
      );
    }
    if (values.length > 25) {
      return LayoutBuilder(
        builder: (context, c) => SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: c.maxWidth),
            child: PaginatedDataTable(
              columns: [
                for (var i = 0; i < headers.length; i++)
                  DataColumn(
                    numeric: numericCols.contains(i),
                    label: Text(
                      headers[i],
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: _ink,
                        fontSize: 13,
                      ),
                    ),
                  ),
              ],
              columnSpacing: 24,
              rowsPerPage: 15,
              availableRowsPerPage: const [15],
              showCheckboxColumn: false,
              showFirstLastButtons: true,
              source: _CashierTableRows(values, onTap),
            ),
          ),
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, c) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: ConstrainedBox(
          constraints: BoxConstraints(minWidth: c.maxWidth),
          child: DataTable(
            columnSpacing: 24,
            horizontalMargin: 12,
            headingRowHeight: 42,
            dataRowMinHeight: 46,
            dataRowMaxHeight: 56,
            dividerThickness: 0.7,
            showCheckboxColumn: false,
            columns: [
              for (var i = 0; i < headers.length; i++)
                DataColumn(
                  numeric: numericCols.contains(i),
                  label: Text(
                    headers[i],
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: _ink,
                      fontSize: 13,
                    ),
                  ),
                ),
            ],
            rows: [
              for (var r = 0; r < values.length; r++)
                () {
                  final isTotal = highlightLastRow && r == values.length - 1;
                  return DataRow(
                    color: isTotal
                        ? WidgetStateProperty.all(_rowTint)
                        : null,
                    onSelectChanged:
                        (onTap == null || isTotal) ? null : (_) => onTap(r),
                    cells: [
                      for (var col = 0; col < values[r].length; col++)
                        DataCell(
                          Text(
                            values[r][col],
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: isTotal
                                  ? FontWeight.w700
                                  : FontWeight.w400,
                              color: _ink,
                              fontFeatures: numericCols.contains(col)
                                  ? _tabular
                                  : null,
                            ),
                          ),
                        ),
                    ],
                  );
                }(),
            ],
          ),
        ),
      ),
    );
  }

  void _openWaiter(String id) => setState(() {
        _waiterId = id;
        _tab = 1;
        _page = 0;
        _selectedBills.clear();
        _amount.clear();
        _reference.clear();
        _lastReceipt = null;
      });

  List<String> get _tabLabels => [
        t('Muhtasari', 'Overview'),
        t('Makabidhiano', 'Waiter cashout'),
        t('Bills na risiti', 'Bills & receipts'),
        t('Akaunti za madeni', 'Signed accounts'),
        t('Malipo ya madeni', 'Debt payments'),
        t('Matumizi', 'Expenses'),
        t('Maombi yangu', 'My requests'),
        t('Ripoti', 'Reports'),
        t('Funga kazi / Mipangilio', 'Close / Settings'),
      ];

  String _methodLabel(String method) => switch (method) {
        'Cash' => t('Taslimu (Cash)', 'Cash'),
        'M-Pesa' => 'M-Pesa',
        'Signed bill' => t('Bili iliyosainiwa', 'Signed bill'),
        _ => method,
      };

  // ---------- Top Bar & Navigation Strip ----------

  Widget _syncBadge() => InkWell(
        borderRadius: BorderRadius.circular(6),
        onTap: _busy ? null : _syncNow,
        child: _syncConflicts.isNotEmpty
            ? _badge(
                t('Ukaguzi wa sync (${_syncConflicts.length})',
                    'Sync review (${_syncConflicts.length})'),
                fg: _danger,
                bg: const Color(0xFFFEF2F2),
              )
            : _pendingSyncCount > 0
                ? _badge(
                    t('Inasubiri sync ($_pendingSyncCount)',
                        'Pending sync ($_pendingSyncCount)'),
                    fg: _amber,
                    bg: _amberSoft,
                  )
                : _badge(
                    t('Tayari offline', 'Offline ready'),
                    fg: _teal,
                    bg: _tealSoft,
                  ),
      );

  Widget _topHeader() => Container(
        decoration: const BoxDecoration(
          color: _surface,
          border: Border(bottom: BorderSide(color: _border)),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        child: LayoutBuilder(
          builder: (context, hc) {
            final title = Text.rich(
              TextSpan(
                children: [
                  const TextSpan(
                    text: 'MAGIQUE ',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: _ink,
                      letterSpacing: 0.3,
                    ),
                  ),
                  TextSpan(
                    text: widget.managerApprovalsOnly
                        ? t('Point of Sale / Maombi ya keshia',
                            'Point of Sale / Cashier approvals')
                        : t('Point of Sale / Keshia',
                            'Point of Sale / Cashier'),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w400,
                      color: _muted,
                    ),
                  ),
                ],
              ),
              overflow: TextOverflow.ellipsis,
            );
            final refreshBtn = IconButton(
              tooltip: _isLocalFirst && _pendingSyncCount > 0
                  ? t('Sawazisha sasa', 'Sync now')
                  : t('Onyesha upya', 'Refresh'),
              visualDensity: VisualDensity.compact,
              onPressed: _busy
                  ? null
                  : () => _isLocalFirst && _pendingSyncCount > 0
                      ? _syncNow()
                      : _load(),
              icon: const Icon(Icons.refresh_rounded, size: 20, color: _muted),
            );
            if (hc.maxWidth < 600) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(child: title),
                      refreshBtn,
                    ],
                  ),
                  if (_isLocalFirst || _actorName.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (_actorName.isNotEmpty)
                          Text(
                            '$_actorName · ${t('Zamu ya sasa', 'Current shift')}',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: _ink,
                            ),
                          ),
                        if (_isLocalFirst) _syncBadge(),
                      ],
                    ),
                  ],
                ],
              );
            }
            return Row(
              children: [
                Expanded(flex: 3, child: title),
                if (_isLocalFirst) ...[
                  const SizedBox(width: 8),
                  _syncBadge(),
                ],
                if (_actorName.isNotEmpty) ...[
                  const SizedBox(width: 12),
                  Flexible(
                    flex: 2,
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: Text(
                        '$_actorName · ${t('Zamu ya sasa', 'Current shift')}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: _ink,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                ],
                refreshBtn,
              ],
            );
          },
        ),
      );

  Widget _tabButton(int i, String label) {
    final selected = _tab == i;
    return Material(
      color: selected ? _plumSoft : _surface,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: _busy
            ? null
            : () => setState(() {
                  _tab = i;
                  _page = 0;
                }),
        child: Container(
          constraints: const BoxConstraints(minHeight: 42),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: selected ? _plum : _border,
              width: selected ? 1.4 : 1,
            ),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? _ink : const Color(0xFF1E293B),
            ),
          ),
        ),
      ),
    );
  }

  Widget _tabBar() => Container(
        decoration: const BoxDecoration(
          color: _surface,
          border: Border(bottom: BorderSide(color: _border)),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: LayoutBuilder(
          builder: (context, c) {
            final labels = _tabLabels;
            if (c.maxWidth >= 980) {
              return Row(
                children: [
                  for (var i = 0; i < labels.length; i++) ...[
                    Expanded(child: _tabButton(i, labels[i])),
                    if (i < labels.length - 1) const SizedBox(width: 8),
                  ],
                ],
              );
            }
            return Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var i = 0; i < labels.length; i++)
                  _tabButton(i, labels[i]),
              ],
            );
          },
        ),
      );

  @override
  Widget build(BuildContext context) {
    if (_loading && _data.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(48),
          child: CircularProgressIndicator(),
        ),
      );
    }

    final baseTheme = Theme.of(context);
    return Theme(
      data: baseTheme.copyWith(
        colorScheme: baseTheme.colorScheme.copyWith(
          primary: _plum,
          surface: _surface,
          onSurface: _ink,
        ),
      ),
      child: Container(
        decoration: BoxDecoration(
          color: _canvas,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: _border),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _topHeader(),
            if (!widget.managerApprovalsOnly) _tabBar(),
            if (_busy)
              const LinearProgressIndicator(
                minHeight: 2.5,
                color: _plum,
                backgroundColor: _plumSoft,
              ),
            Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_error != null) ...[
                    _card(
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _error!,
                            style: const TextStyle(
                              color: _danger,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            t(
                              'Kama mtandao haupatikani, hakikisha terminal hii imeandaliwa online angalau mara moja ili kuendelea offline.',
                              'If disconnected, ensure this terminal was prepared online once to continue in offline-first mode.',
                            ),
                            style: const TextStyle(color: _muted, fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                  if (_syncConflicts.isNotEmpty) ...[
                    _card(
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            t(
                              'Kuna rekodi za offline zinazohitaji ukaguzi wa meneja (${_syncConflicts.length})',
                              'Saved offline entries need manager reconciliation (${_syncConflicts.length})',
                            ),
                            style: const TextStyle(
                              color: _danger,
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(height: 6),
                          for (final conflict in _syncConflicts)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Text(
                                '• ${conflict['error']}',
                                style: const TextStyle(
                                    color: _ink, fontSize: 13),
                              ),
                            ),
                          const SizedBox(height: 8),
                          _button(
                            t('Jaribu kusync tena', 'Retry sync'),
                            _syncNow,
                            primary: true,
                          ),
                        ],
                      ),
                      color: const Color(0xFFFEF2F2),
                    ),
                    const SizedBox(height: 14),
                  ],
                  if (_retryCommand != null && !_busy) ...[
                    _card(
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            t(
                              'Ombi halijathibitishwa. Jaribu tena inatumia utambulisho uleule kuzuia malipo mara mbili.',
                              'Request unconfirmed. Retry uses the same identifier to prevent duplicate payments.',
                            ),
                            style: const TextStyle(
                                color: _amber, fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 10),
                          _actions([
                            _button(t('Jaribu tena', 'Retry request'),
                                () => _command({}, retry: true),
                                primary: true),
                            _button(
                              t('Ombi limekataliwa — safisha',
                                  'Clear rejected request'),
                              () async {
                                if (await _confirm(
                                      t('Safisha ombi?', 'Clear request?'),
                                      t(
                                        'Tumia hii tu kwa ombi lililokataliwa. Ikiwa mtandao ulikatika, tumia Jaribu tena kwanza.',
                                        'Use only after a known rejection. After a network interruption, retry first.',
                                      ),
                                    ) &&
                                    mounted) {
                                  setState(() => _retryCommand = null);
                                }
                              },
                            ),
                          ]),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                  if (widget.managerApprovalsOnly)
                    _requestsView(manager: true)
                  else
                    switch (_tab) {
                      0 => _overview(),
                      1 => _cashout(),
                      2 => _billsAndReceiptsView(),
                      3 => _accountsView(),
                      4 => _debtView(),
                      5 => _expenseView(),
                      6 => _requestsView(),
                      7 => _reportsView(),
                      _ => _closeView(),
                    },
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------- TAB 0: OVERVIEW ----------

  Widget _overview() {
    final today = DateTime.now();
    final receipts = _receipts.where((r) {
      final date = DateTime.tryParse('${r['createdAt']}')?.toLocal();
      return date != null &&
          date.year == today.year &&
          date.month == today.month &&
          date.day == today.day;
    }).toList();

    double collected(String method) => receipts
        .where((r) => r['kind'] == 'WaiterPayment' && r['method'] == method)
        .fold(0.0, (s, r) => s + number(r['amount']));

    final pendingSignedCount = _requests
        .where((r) => r['type'] == 'SignedBill' && r['status'] == 'Pending')
        .length;
    final pendingTotalCount =
        _requests.where((r) => r['status'] == 'Pending').length;
    final waitersWithBalance =
        _waiters.where((w) => number(w['remaining']) > 0).length;
    final sortedWaiters = _sortedWaiters;

    final kpiCards = [
      (t('Taslimu iliyopokelewa leo', 'Cash received today'), collected('Cash')),
      (
        t('M-Pesa iliyorekodiwa leo', 'M-Pesa recorded today'),
        collected('M-Pesa')
      ),
      (
        t('Salio la wahudumu', 'Waiter balances'),
        _waiters.fold(0.0, (s, w) => s + max(0, number(w['remaining'])))
      ),
    ];

    final waiterTableCard = _card(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              Text(
                t('Makabidhiano ya wahudumu', 'Waiter settlements'),
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: _ink,
                ),
              ),
              Text(
                t('Chagua mhudumu kupokea malipo',
                    'Select waiter to cash out'),
                style: const TextStyle(fontSize: 12.5, color: _muted),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (sortedWaiters.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Text(
                t('Hakuna wahudumu.', 'No waiters.'),
                style: const TextStyle(color: _muted),
              ),
            )
          else
            LayoutBuilder(
              builder: (context, tc) => SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: ConstrainedBox(
                  constraints: BoxConstraints(minWidth: tc.maxWidth),
                  child: DataTable(
                    columnSpacing: 20,
                    horizontalMargin: 8,
                    headingRowHeight: 40,
                    dataRowMinHeight: 54,
                    dataRowMaxHeight: 62,
                    dividerThickness: 0.7,
                    showCheckboxColumn: false,
                    columns: [
                      DataColumn(
                        label: Text(
                          t('Mhudumu', 'Waiter'),
                          style: const TextStyle(
                              fontWeight: FontWeight.w700, color: _ink),
                        ),
                      ),
                      DataColumn(
                        numeric: true,
                        label: Text(
                          t('Jumla ya bili', 'Total bills'),
                          style: const TextStyle(
                              fontWeight: FontWeight.w700, color: _ink),
                        ),
                      ),
                      DataColumn(
                        numeric: true,
                        label: Text(
                          t('Imepokelewa', 'Accepted'),
                          style: const TextStyle(
                              fontWeight: FontWeight.w700, color: _ink),
                        ),
                      ),
                      DataColumn(
                        numeric: true,
                        label: Text(
                          t('Iliyobaki', 'Remaining'),
                          style: const TextStyle(
                              fontWeight: FontWeight.w700, color: _ink),
                        ),
                      ),
                      DataColumn(
                        numeric: true,
                        label: Text(
                          t('Kitendo', 'Action'),
                          style: const TextStyle(
                              fontWeight: FontWeight.w700, color: _ink),
                        ),
                      ),
                    ],
                    rows: sortedWaiters.map((w) {
                      final total = number(w['total']);
                      final rem = number(w['remaining']);
                      final accepted = max(0.0, total - max(0.0, rem));
                      final isSettled = rem == 0;
                      return DataRow(
                        onSelectChanged: (_) => _openWaiter('${w['id']}'),
                        cells: [
                          DataCell(Text(
                            '${w['name']}',
                            style: const TextStyle(
                                fontWeight: FontWeight.w700, color: _ink),
                          )),
                          DataCell(Text(
                            money(total),
                            style: const TextStyle(fontFeatures: _tabular),
                          )),
                          DataCell(Text(
                            money(accepted),
                            style: const TextStyle(fontFeatures: _tabular),
                          )),
                          DataCell(
                            isSettled
                                ? _badge(
                                    t('Imekamilika', 'Settled'),
                                    fg: _teal,
                                    bg: _tealSoft,
                                  )
                                : Text(
                                    rem < 0
                                        ? '${t('Ziada', 'Excess')} ${money(rem.abs())}'
                                        : money(rem),
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontFeatures: _tabular,
                                      color: rem < 0 ? _amber : _ink,
                                    ),
                                  ),
                          ),
                          DataCell(
                            OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: _ink,
                                side: const BorderSide(color: _border),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 14, vertical: 8),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8)),
                              ),
                              onPressed: () => _openWaiter('${w['id']}'),
                              child: Text(
                                t('Pokea →', 'Cashout →'),
                                style: const TextStyle(
                                    fontSize: 13, fontWeight: FontWeight.w500),
                              ),
                            ),
                          ),
                        ],
                      );
                    }).toList(),
                  ),
                ),
              ),
            ),
        ],
      ),
    );

    final attentionCard = _card(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _subHeading(t('Yanayohitaji kufuatiliwa', 'Needs attention')),
          _metricRow(
            t('Bili zilizosainiwa zinasubiri meneja',
                'Signed bills awaiting manager'),
            '$pendingSignedCount',
          ),
          const Divider(height: 1, color: _divider),
          _metricRow(
            t('Maombi yanayosubiri', 'Pending requests'),
            '$pendingTotalCount',
          ),
          const Divider(height: 1, color: _divider),
          _metricRow(
            t('Wahudumu wenye salio', 'Waiters with remaining balance'),
            '$waitersWithBalance',
          ),
          const SizedBox(height: 12),
          Text(
            t(
              'Salio lililobaki si upungufu (shortage) mpaka mhudumu amalize kuwasilisha.',
              'A remaining balance is not a shortage until the waiter finishes submitting.',
            ),
            style: const TextStyle(fontSize: 12.5, color: _muted, height: 1.4),
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: _button(
              t('Maombi yangu', 'My requests'),
              () => setState(() => _tab = 6),
            ),
          ),
          const SizedBox(height: 20),
          _subHeading(t('Kazi nyingine za keshia', 'Other cashier work')),
          for (final item in [
            (t('Pokea malipo ya deni', 'Receive debt payment'), 4),
            (t('Akaunti za madeni', 'Signed accounts'), 3),
            (t('Matumizi', 'Expenses'), 5),
            (t('Muhtasari wa kufunga', 'Closing summary'), 8),
          ]) ...[
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  alignment: Alignment.centerLeft,
                  backgroundColor: _surface,
                  foregroundColor: _ink,
                  side: const BorderSide(color: _border),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8)),
                ),
                onPressed: () => setState(() => _tab = item.$2),
                child: Text(item.$1,
                    style: const TextStyle(
                        fontSize: 13.5, fontWeight: FontWeight.w500)),
              ),
            ),
          ],
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _heading(
          t('Muhtasari wa keshia', 'Cashier overview'),
          subtitle: _actorName.isEmpty
              ? null
              : '$_actorName · ${t('Zamu ya sasa', 'Current work session')}',
          trailing: _button(
            t('Angalia ripoti', 'View reports'),
            () => setState(() => _tab = 7),
          ),
        ),
        LayoutBuilder(
          builder: (context, c) {
            if (c.maxWidth < 680) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final m in kpiCards) ...[
                    _kpiCard(m.$1, m.$2),
                    const SizedBox(height: 12),
                  ],
                ],
              );
            }
            return Row(
              children: [
                for (var i = 0; i < kpiCards.length; i++) ...[
                  Expanded(child: _kpiCard(kpiCards[i].$1, kpiCards[i].$2)),
                  if (i < kpiCards.length - 1) const SizedBox(width: 14),
                ],
              ],
            );
          },
        ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, c) {
            if (c.maxWidth < 920) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  waiterTableCard,
                  const SizedBox(height: 16),
                  attentionCard,
                ],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 62, child: waiterTableCard),
                const SizedBox(width: 16),
                Expanded(flex: 38, child: attentionCard),
              ],
            );
          },
        ),
        const SizedBox(height: 16),
        _card(
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _subHeading(t('Shughuli za karibuni', 'Recent cashier entries')),
              if (receipts.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: Text(
                    t('Hakuna taarifa.', 'No records.'),
                    style: const TextStyle(color: _muted, fontSize: 13.5),
                  ),
                )
              else
                for (var i = 0; i < min(12, receipts.length); i++) ...[
                  () {
                    final r = receipts[receipts.length - 1 - i];
                    final ref = (r['reference'] ?? '').toString().trim();
                    final subtitleParts = [
                      _methodLabel('${r['method'] ?? r['kind'] ?? ''}'),
                      if (ref.isNotEmpty) ref,
                      if ((r['waiterName'] ?? '').toString().isNotEmpty)
                        '${r['waiterName']}',
                    ];
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              subtitleParts.join(' · '),
                              style: const TextStyle(
                                  fontSize: 13.5, color: _ink),
                            ),
                          ),
                          Text(
                            '${money(r['amount'])} · ${r['localPending'] == true ? t('Imehifadhiwa (local)', 'Saved locally') : t('Imepokelewa', 'Accepted')}',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              fontFeatures: _tabular,
                              color: r['localPending'] == true ? _amber : _ink,
                            ),
                          ),
                        ],
                      ),
                    );
                  }(),
                  if (i < min(12, receipts.length) - 1)
                    const Divider(height: 1, color: _divider),
                ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _kpiCard(String label, double value) => _card(
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(fontSize: 13, color: _muted)),
            const SizedBox(height: 8),
            Text(
              'TSh ${money(value)}',
              style: const TextStyle(
                fontSize: 25,
                fontWeight: FontWeight.w800,
                fontFeatures: _tabular,
                color: _ink,
              ),
            ),
          ],
        ),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      );

  Widget _metricRow(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Row(
          children: [
            Expanded(
              child: Text(label,
                  style: const TextStyle(fontSize: 13.5, color: _ink)),
            ),
            Text(
              value,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                fontFeatures: _tabular,
                color: _ink,
              ),
            ),
          ],
        ),
      );

  // ---------- TAB 1: WAITER CASHOUT (3-COLUMN ODOO LAYOUT) ----------

  void _applyQuickAmount(double? exactBalance, double addAmount) {
    setState(() {
      if (exactBalance != null) {
        _amount.text = exactBalance.round().toString();
      } else {
        final cur = double.tryParse(_amount.text) ?? 0;
        _amount.text = (cur + addAmount).round().toString();
      }
    });
  }

  Widget _cashout() => LayoutBuilder(builder: (context, c) {
        final waiters = _sortedWaiters
            .where((w) => '${w['name']}'
                .toLowerCase()
                .contains(_waiterSearch.toLowerCase()))
            .toList();

        final totalFloorRemaining = _waiters.fold<double>(
            0.0, (s, w) => s + max(0.0, number(w['remaining'])));
        final waiterTotal = number(_waiter?['total']);
        final waiterRem = number(_waiter?['remaining']);
        final waiterAccepted = max(0.0, waiterTotal - max(0.0, waiterRem));
        final enteredAmount = double.tryParse(_amount.text) ?? 0;
        final afterPayment = waiterRem - enteredAmount;

        final waiterPendingReqs = _requests
            .where((r) =>
                r['type'] == 'SignedBill' &&
                r['status'] == 'Pending' &&
                _submissions.any((s) =>
                    s['id'] == r['submissionId'] &&
                    s['waiterId'] == _waiterId))
            .toList();
        final pendingAmount = waiterPendingReqs.fold<double>(
            0.0, (s, r) => s + number(r['amount']));

        // Left column: Waiters selector panel
        final waiterList = _card(
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _subHeading(t('Wahudumu', 'Waiters')),
              Text(
                t('Tafuta mhudumu', 'Find waiter'),
                style: const TextStyle(fontSize: 12.5, color: _muted),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _waiterSearchCtrl,
                decoration: _inputDecoration(
                  hintText: t('Jina', 'Name'),
                ),
                onChanged: (v) => setState(() => _waiterSearch = v),
              ),
              const SizedBox(height: 12),
              for (final w in waiters) ...[
                () {
                  final selected = w['id'] == _waiterId;
                  final rem = number(w['remaining']);
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Material(
                      color: selected ? _plumSoft : _surface,
                      borderRadius: BorderRadius.circular(8),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: () => _openWaiter('${w['id']}'),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 12),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: selected ? _plum : _border,
                              width: selected ? 1.4 : 1,
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${w['name']}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: selected
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color: _ink,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                rem < 0
                                    ? '${t('Ziada', 'Excess')} ${money(rem.abs())}'
                                    : money(rem),
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: selected
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  fontFeatures: _tabular,
                                  color: rem == 0 ? _teal : _ink,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }(),
              ],
              const SizedBox(height: 8),
              _tintedBanner(
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t('Jumla ya salio nje', 'Total remaining balance'),
                      style: const TextStyle(fontSize: 12, color: _muted),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'TSh ${money(totalFloorRemaining)}',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        fontFeatures: _tabular,
                        color: _ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      t('Jina · Kiasi kilichobaki (TSh)',
                          'Name · Remaining balance (TSh)'),
                      style: const TextStyle(fontSize: 11.5, color: _muted),
                    ),
                  ],
                ),
                padding: const EdgeInsets.all(12),
              ),
            ],
          ),
          padding: const EdgeInsets.all(16),
        );

        // Middle column: Balance card + Cashout methods + Payment lines (or Signed-bill checklist)
        final centerColumn = _card(
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${_waiter?['name'] ?? t('Chagua mhudumu', 'Select waiter')}',
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: _ink,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${t('Jumla ya bili za zamu', 'Total shift bills')} · TSh ${money(waiterTotal)}',
                          style: const TextStyle(fontSize: 13, color: _muted),
                        ),
                      ],
                    ),
                  ),
                  _button(
                    t('Angalia bili', 'View bills'),
                    _showWaiterBillsDialog,
                    enabled: _waiterId != null,
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
                decoration: BoxDecoration(
                  color: _surface,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: _border),
                ),
                child: Column(
                  children: [
                    Text(
                      waiterRem < 0
                          ? t('ZIADA · TSh', 'EXCESS · TSh')
                          : t('SALIO LILILOBAKI · TSh',
                              'REMAINING BALANCE · TSh'),
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.4,
                        color: _muted,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      money(waiterRem.abs()),
                      style: TextStyle(
                        fontSize: 38,
                        fontWeight: FontWeight.w800,
                        fontFeatures: _tabular,
                        color: waiterRem < 0 ? _amber : _teal,
                        height: 1.1,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      waiterRem > 0
                          ? t('Bado kuwasilishwa', 'Still remaining')
                          : waiterRem < 0
                              ? t('Ziada imewasilishwa', 'Excess submitted')
                              : t('Imekamilika', 'Fully settled'),
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: waiterRem > 0 ? _amber : _teal,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${t('Imepokelewa', 'Accepted')} ${money(waiterAccepted)} · ${t('Inasubiri', 'Pending')} ${money(pendingAmount)}',
                      style: const TextStyle(
                        fontSize: 13,
                        fontFeatures: _tabular,
                        color: _ink,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              _subHeading(t('Njia za makabidhiano', 'Cashout methods')),
              LayoutBuilder(
                builder: (context, mc) {
                  final methods = ['Cash', 'M-Pesa', 'Signed bill'];
                  if (mc.maxWidth < 340) {
                    return Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final m in methods) _methodTile(m),
                      ],
                    );
                  }
                  return Row(
                    children: [
                      for (var i = 0; i < methods.length; i++) ...[
                        Expanded(child: _methodTile(methods[i])),
                        if (i < methods.length - 1) const SizedBox(width: 10),
                      ],
                    ],
                  );
                },
              ),
              const SizedBox(height: 20),
              if (_method == 'Signed bill') ...[
                _subHeading(
                  t('Chagua bili za akaunti ya deni',
                      'Select bills for signed account'),
                ),
                _billTableContent(all: false, allowSelection: true),
              ] else ...[
                _subHeading(t('Malipo yaliyorekodiwa', 'Payment lines')),
                if (_waiterEntries.isEmpty && waiterPendingReqs.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    child: Text(
                      t(
                        'Kila malipo yanahifadhiwa kwenye server. Unaweza kuendelea na makabidhiano ambayo hayajakamilika.',
                        'Each entry is saved on the server. Unfinished submissions can be resumed.',
                      ),
                      style: const TextStyle(color: _muted, fontSize: 13),
                    ),
                  )
                else ...[
                  for (final e in _waiterEntries.reversed.take(12)) ...[
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _methodLabel('${e['method'] ?? e['kind']}'),
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: _ink,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  (e['accountName'] ??
                                          ((e['reference'] ?? '')
                                                  .toString()
                                                  .isNotEmpty
                                              ? e['reference']
                                              : t('Imepokelewa', 'Received')))
                                      .toString(),
                                  style: const TextStyle(
                                      fontSize: 12.5, color: _muted),
                                ),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                money(e['amount']),
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  fontFeatures: _tabular,
                                  color: _ink,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    e['localPending'] == true
                                        ? Icons.schedule_rounded
                                        : Icons.check_rounded,
                                    size: 14,
                                    color: e['localPending'] == true
                                        ? _amber
                                        : _teal,
                                  ),
                                  const SizedBox(width: 3),
                                  Text(
                                    e['localPending'] == true
                                        ? t('Inasubiri sync', 'Pending sync')
                                        : t('Imepokelewa', 'Accepted'),
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: e['localPending'] == true
                                          ? _amber
                                          : _muted,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const Divider(height: 1, color: _divider),
                  ],
                  for (final r in waiterPendingReqs) ...[
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${r['reason']}',
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: _ink,
                                  ),
                                ),
                                Text(
                                  t('Inasubiri meneja', 'Pending manager'),
                                  style: const TextStyle(
                                      fontSize: 12.5, color: _amber),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            money(r['amount']),
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              fontFeatures: _tabular,
                              color: _amber,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Divider(height: 1, color: _divider),
                  ],
                ],
                if (_lastReceipt != null) ...[
                  const SizedBox(height: 14),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: _button(
                      t('Chapisha risiti', 'Print receipt'),
                      () => _printReceipt(_lastReceipt!),
                    ),
                  ),
                ],
              ],
            ],
          ),
        );

        // Right column: Action & Keypad panel
        final methodBadge = _method == 'Cash'
            ? _badge(t('Taslimu', 'Cash'), fg: _teal, bg: _tealSoft)
            : _method == 'M-Pesa'
                ? _badge('M-Pesa', fg: _blue, bg: _blueSoft)
                : _badge(t('Mkopo', 'Credit'), fg: _amber, bg: _amberSoft);

        final rightPanel = _card(
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _subHeading(
                _method == 'Signed bill'
                    ? t('Bili iliyosainiwa', 'Signed bill')
                    : _method == 'M-Pesa'
                        ? t('Malipo ya M-Pesa', 'M-Pesa cashout')
                        : t('Malipo ya taslimu', 'Cash cashout'),
                trailing: methodBadge,
              ),
              if (_method == 'Signed bill') ...[
                _tintedBanner(
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${t('Bili zilizochaguliwa', 'Selected bills')}: ${_selectedBills.length}',
                        style: const TextStyle(fontSize: 13, color: _muted),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'TSh ${money(_waiterBills.where((b) => _selectedBills.contains(b['id'])).fold<double>(0.0, (s, b) => s + number(b['remaining'])))}',
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          fontFeatures: _tabular,
                          color: _ink,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                _accountPicker(),
                Text(
                  t(
                    'Chagua bili halisi kwenye orodha. Meneja ataidhinisha mkopo huu.',
                    'Select actual bills in the list. The manager authorizes the credit.',
                  ),
                  style: const TextStyle(fontSize: 12.5, color: _muted),
                ),
                const SizedBox(height: 14),
                _button(
                  t('Tuma bili zilizosainiwa kwa meneja',
                      'Submit signed bills for approval'),
                  _addPayment,
                  primary: true,
                  fullWidth: true,
                  enabled: _waiterId != null && widget.canConfirmPayments,
                ),
              ] else ...[
                _textField(
                  t('Kiasi kilichopokelewa · TSh', 'Amount received · TSh'),
                  _amount,
                  numeric: true,
                  hint: '0',
                  caption:
                      t('Kiasi kilichopokelewa · TSh', 'Amount received · TSh'),
                  rightAlignedBig: true,
                  bottomSpacing: 8,
                  onChanged: (_) => setState(() {}),
                ),
                if (enteredAmount > 0)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _tintedBanner(
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              afterPayment < 0
                                  ? t('Ziada baada ya malipo',
                                      'Excess after payment')
                                  : t('Salio baada ya malipo',
                                      'Remaining after payment'),
                              style:
                                  const TextStyle(fontSize: 12.5, color: _ink),
                            ),
                          ),
                          Text(
                            'TSh ${money(afterPayment.abs())}',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                              fontFeatures: _tabular,
                              color: afterPayment == 0
                                  ? _teal
                                  : afterPayment < 0
                                      ? _amber
                                      : _ink,
                            ),
                          ),
                        ],
                      ),
                      color: afterPayment == 0
                          ? _tealSoft
                          : afterPayment < 0
                              ? _amberSoft
                              : _plumSoft,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 9),
                    ),
                  )
                else
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text(
                      _method == 'M-Pesa'
                          ? t(
                              'Hakiki kiasi kwenye ujumbe wa M-Pesa kabla ya kurekodi.',
                              'Check the amount against the M-Pesa transaction list before recording.',
                            )
                          : t(
                              'Kiasi ulichopokea mkononi kutoka kwa ${_waiter?['name'] ?? ''}',
                              'Amount physically received from ${_waiter?['name'] ?? ''}',
                            ),
                      style: const TextStyle(fontSize: 12.5, color: _muted),
                    ),
                  ),
                if (_method == 'M-Pesa')
                  _textField(
                    t('Kumbukumbu ya M-Pesa — hiari',
                        'M-Pesa reference — optional'),
                    _reference,
                    hint: t('Mfano: MPX78214', 'e.g. MPX78214'),
                    caption: t('Kumbukumbu — hiari', 'Reference — optional'),
                    bottomSpacing: 10,
                  ),
                // Quick amount shortcuts
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    if (waiterRem > 0)
                      _quickChip(
                        t('Salio lote', 'Exact'),
                        () => _applyQuickAmount(waiterRem, 0),
                        highlight: true,
                      ),
                    _quickChip('+10k', () => _applyQuickAmount(null, 10000)),
                    _quickChip('+50k', () => _applyQuickAmount(null, 50000)),
                    _quickChip('+100k', () => _applyQuickAmount(null, 100000)),
                  ],
                ),
                const SizedBox(height: 10),
                _keypad(),
                const SizedBox(height: 14),
                _button(
                  t('Rekodi makabidhiano', 'Record payment'),
                  _addPayment,
                  primary: true,
                  fullWidth: true,
                  enabled: _waiterId != null && widget.canConfirmPayments,
                ),
              ],
              const SizedBox(height: 10),
              _button(
                t('Kamilisha makabidhiano', 'Complete submission'),
                _finishSubmission,
                fullWidth: true,
                enabled: widget.canConfirmPayments && _waiterId != null,
              ),
            ],
          ),
          padding: const EdgeInsets.all(18),
        );

        if (c.maxWidth < 1040) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              waiterList,
              const SizedBox(height: 14),
              centerColumn,
              const SizedBox(height: 14),
              rightPanel,
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(width: 225, child: waiterList),
            const SizedBox(width: 14),
            Expanded(child: centerColumn),
            const SizedBox(width: 14),
            SizedBox(width: 345, child: rightPanel),
          ],
        );
      });

  Widget _quickChip(String label, VoidCallback onTap,
          {bool highlight = false}) =>
      Material(
        color: highlight ? _plumSoft : _surface,
        borderRadius: BorderRadius.circular(6),
        child: InkWell(
          borderRadius: BorderRadius.circular(6),
          onTap: _busy ? null : onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: highlight ? _plum : _border),
            ),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: highlight ? FontWeight.w700 : FontWeight.w600,
                color: highlight ? _plum : _ink,
              ),
            ),
          ),
        ),
      );

  Widget _methodTile(String method) {
    final selected = _method == method;
    return Material(
      color: selected ? _plumSoft : _surface,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: _busy ? null : () => setState(() => _method = method),
        child: Container(
          height: 48,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: selected ? _plum : _border,
              width: selected ? 1.4 : 1,
            ),
          ),
          child: Text(
            widget.isSwahili
                ? (method == 'Cash'
                    ? 'Taslimu'
                    : method == 'Signed bill'
                        ? 'Bili saini'
                        : method)
                : method,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 14,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: _ink,
            ),
          ),
        ),
      ),
    );
  }

  Widget _keypad() {
    const keys = [
      ['1', '2', '3'],
      ['4', '5', '6'],
      ['7', '8', '9'],
      ['Clear', '0', '⌫'],
    ];
    return Column(
      children: [
        for (var r = 0; r < keys.length; r++) ...[
          Row(
            children: [
              for (var col = 0; col < keys[r].length; col++) ...[
                Expanded(
                  child: SizedBox(
                    height: 50,
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        backgroundColor: _surface,
                        foregroundColor: _ink,
                        side: const BorderSide(color: _border),
                        padding: EdgeInsets.zero,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8)),
                      ),
                      onPressed: _busy
                          ? null
                          : () {
                              final k = keys[r][col];
                              setState(() {
                                _amount.text = k == 'Clear'
                                    ? ''
                                    : k == '⌫'
                                        ? (_amount.text.isEmpty
                                            ? ''
                                            : _amount.text.substring(
                                                0, _amount.text.length - 1))
                                        : _amount.text + k;
                              });
                            },
                      child: keys[r][col] == '⌫'
                          ? const Icon(Icons.backspace_outlined, size: 20)
                          : Text(
                              keys[r][col] == 'Clear'
                                  ? t('Futa', 'Clear')
                                  : keys[r][col],
                              maxLines: 1,
                              style: TextStyle(
                                fontSize: keys[r][col] == 'Clear' ? 14 : 18,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                    ),
                  ),
                ),
                if (col < keys[r].length - 1) const SizedBox(width: 8),
              ],
            ],
          ),
          if (r < keys.length - 1) const SizedBox(height: 8),
        ],
      ],
    );
  }

  Future<void> _showWaiterBillsDialog() async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          '${_waiter?['name'] ?? ''} · ${t('Orodha ya bili', 'Bill register')}',
        ),
        content: SizedBox(
          width: 720,
          child: SingleChildScrollView(
            child: _billTableContent(all: false, allowSelection: false),
          ),
        ),
        actions: [
          _button(t('Funga', 'Close'), () => Navigator.pop(ctx)),
        ],
      ),
    );
  }

  String _accountLabel(Map<String, dynamic> a) {
    final role = '${a['roleLabel'] ?? ''}'.trim();
    return role.isEmpty ? '${a['name']}' : '${a['name']} · $role';
  }

  Widget _accountPicker() => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _select(
            t('Akaunti inayobeba deni', 'Account responsible for debt'),
            _newAccount ? 'new' : _accountId,
            [
              ..._accounts.map((a) => ('${a['id']}', _accountLabel(a))),
              ('new', t('＋ Akaunti mpya', '＋ New account')),
            ],
            (v) => setState(() {
              _newAccount = v == 'new';
              if (!_newAccount) _accountId = v;
            }),
          ),
          if (_newAccount)
            _textField(
              t('Jina la akaunti pekee', 'Account name only'),
              _accountName,
              hint: t('Andika jina pekee', 'Name only'),
              caption: t('Jina la akaunti mpya', 'New account name'),
            ),
        ],
      );

  // ---------- TAB 2: BILLS & RECEIPTS ----------

  List<Map<String, dynamic>> _filteredBills({required bool all}) {
    final query = _billSearch.toLowerCase();
    return (all ? _bills : _waiterBills)
        .where((b) =>
            '${b['number']} ${b['table']} ${b['waiterName']} ${b['total']}'
                .toLowerCase()
                .contains(query) &&
            (_billFilter == 'All' ||
                _billFilter == 'Outstanding' && number(b['remaining']) > 0 ||
                _billFilter == 'Pending signed' && b['pendingSigned'] == true))
        .toList();
  }

  Widget _billsAndReceiptsView() {
    final bills = _filteredBills(all: true);
    final selectedBill =
        bills.where((b) => b['id'] == _selectedBillId).firstOrNull ??
            bills.firstOrNull;

    return _card(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _heading(t('Bills na risiti', 'Bills & receipts')),
          _twoCol(
            _fieldBlock(
              t('Tafuta bili', 'Search bill'),
              TextField(
                controller: _billSearchCtrl,
                decoration: _inputDecoration(
                  hintText:
                      t('Bili / mhudumu / meza', 'Bill / waiter / table'),
                ),
                onChanged: (v) => setState(() {
                  _billSearch = v;
                  _page = 0;
                }),
              ),
            ),
            _select(
              t('Hali', 'Status'),
              _billFilter,
              [
                ('All', t('Zote', 'All')),
                ('Outstanding', t('Zenye salio', 'Outstanding')),
                ('Pending signed', t('Zinasubiri saini', 'Pending signed')),
              ],
              (v) => setState(() {
                _billFilter = v!;
                _page = 0;
              }),
              caption: t('Hali', 'Status'),
            ),
          ),
          _actions([
            _button(
              t('Angalia vitu vya bili', 'View bill items'),
              () {
                if (selectedBill != null) _viewBill(selectedBill);
              },
              primary: true,
              enabled: selectedBill != null,
            ),
            _button(
              t('Chapisha bili', 'Print bill'),
              () {
                if (selectedBill != null) _printBillCopy(selectedBill, false);
              },
              enabled: selectedBill != null,
            ),
            _button(
              t('Chapisha NAKALA (COPY)', 'Reprint receipt COPY'),
              () {
                if (selectedBill != null) _printBillCopy(selectedBill, true);
              },
              enabled: selectedBill != null,
            ),
            _button(
              t('Omba marekebisho', 'Request correction'),
              () {
                if (selectedBill == null) return;
                setState(() {
                  _tab = 6;
                  _requestType = 'Correction';
                  _resourceId = '${selectedBill['id']}';
                });
              },
              enabled: selectedBill != null,
            ),
            _button(
              t('Omba kufuta bili', 'Request cancellation'),
              () {
                if (selectedBill == null) return;
                setState(() {
                  _tab = 6;
                  _requestType = 'CancelBill';
                  _resourceId = '${selectedBill['id']}';
                });
              },
              enabled: selectedBill != null,
            ),
          ]),
          const SizedBox(height: 16),
          _billTableContent(all: true, allowSelection: false, showSearch: false),
        ],
      ),
    );
  }

  Widget _billTableContent({
    required bool all,
    required bool allowSelection,
    bool showSearch = true,
  }) {
    final bills = _filteredBills(all: all);
    final maxPage = max(0, (bills.length / 15).ceil() - 1);
    final page = min(_page, maxPage);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showSearch) ...[
          _twoCol(
            _fieldBlock(
              t('Tafuta bili', 'Find bill / table / amount'),
              TextField(
                controller: _billSearchCtrl,
                decoration: _inputDecoration(
                  hintText: t('Bili / meza / kiasi',
                      'Find bill / table / amount'),
                  prefixIcon: const Icon(Icons.search, size: 18),
                ),
                onChanged: (v) => setState(() {
                  _billSearch = v;
                  _page = 0;
                }),
              ),
            ),
            _select(
              t('Hali', 'Status'),
              _billFilter,
              [
                ('All', t('Zote', 'All')),
                ('Outstanding', t('Zenye salio', 'Outstanding')),
                ('Pending signed', t('Zinasubiri saini', 'Pending signed')),
              ],
              (v) => setState(() {
                _billFilter = v!;
                _page = 0;
              }),
              caption: t('Hali', 'Status'),
            ),
          ),
        ],
        if (bills.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 18),
            child: Text(
              t('Hakuna bili.', 'No bills found.'),
              style: const TextStyle(color: _muted, fontSize: 13.5),
            ),
          )
        else
          LayoutBuilder(
            builder: (context, bc) => SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: ConstrainedBox(
                constraints: BoxConstraints(minWidth: bc.maxWidth),
                child: DataTable(
                  columnSpacing: 20,
                  horizontalMargin: 10,
                  headingRowHeight: 40,
                  dataRowMinHeight: 46,
                  dataRowMaxHeight: 54,
                  dividerThickness: 0.7,
                  showCheckboxColumn: allowSelection,
                  columns: [
                    DataColumn(
                      label: Text(t('Bili', 'Bill'),
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                    ),
                    if (all)
                      DataColumn(
                        label: Text(t('Mhudumu', 'Waiter'),
                            style:
                                const TextStyle(fontWeight: FontWeight.w700)),
                      ),
                    DataColumn(
                      label: Text(t('Meza', 'Table'),
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                    ),
                    const DataColumn(
                      numeric: true,
                      label: Text('TSh',
                          style: TextStyle(fontWeight: FontWeight.w700)),
                    ),
                    DataColumn(
                      numeric: true,
                      label: Text(t('Iliyobaki', 'Remaining'),
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                    ),
                    DataColumn(
                      numeric: true,
                      label: Text(t('Vitendo', 'Actions'),
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                    ),
                  ],
                  rows: bills.skip(page * 15).take(15).map((b) {
                    final isSelectedRow = allowSelection
                        ? _selectedBills.contains(b['id'])
                        : _selectedBillId == b['id'];
                    return DataRow(
                      selected: isSelectedRow,
                      onSelectChanged: allowSelection
                          ? (b['pendingSigned'] == true ||
                                  number(b['remaining']) <= 0
                              ? null
                              : (checked) => setState(() {
                                    checked == true
                                        ? _selectedBills.add('${b['id']}')
                                        : _selectedBills.remove('${b['id']}');
                                  }))
                          : (_) =>
                              setState(() => _selectedBillId = '${b['id']}'),
                      cells: [
                        DataCell(Text('${b['number']}',
                            style:
                                const TextStyle(fontWeight: FontWeight.w600))),
                        if (all) DataCell(Text('${b['waiterName'] ?? ''}')),
                        DataCell(Text('${b['table'] ?? ''}')),
                        DataCell(Text(money(b['total']),
                            style: const TextStyle(fontFeatures: _tabular))),
                        DataCell(Text(
                          '${money(b['remaining'])}${b['pendingSigned'] == true ? ' · ${t('Inasubiri', 'Pending')}' : ''}',
                          style: const TextStyle(fontFeatures: _tabular),
                        )),
                        DataCell(IconButton(
                          tooltip: t('Angalia bili', 'View bill'),
                          icon: const Icon(Icons.receipt_long_outlined,
                              size: 19, color: _plum),
                          onPressed: () => _viewBill(b),
                        )),
                      ],
                    );
                  }).toList(),
                ),
              ),
            ),
          ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: Text(
                '${bills.isEmpty ? 0 : page * 15 + 1}–${min((page + 1) * 15, bills.length)} / ${bills.length}',
                style: const TextStyle(fontSize: 12.5, color: _muted),
              ),
            ),
            IconButton(
              onPressed: page > 0 ? () => setState(() => _page = page - 1) : null,
              icon: const Icon(Icons.chevron_left),
            ),
            IconButton(
              onPressed:
                  page < maxPage ? () => setState(() => _page = page + 1) : null,
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _printBillCopy(Map<String, dynamic> bill, bool isCopy) async {
    final detail = await _request('cashier/bill', {
      'requestId': _uuid(),
      'operation': 'ReadBill',
      'resourceId': bill['id'],
    });
    if (!mounted) return;
    if (detail['error'] != null) {
      widget.onNotify('${detail['error']}', isError: true);
      return;
    }
    final items = rows(detail['items']);
    await _export(
      '${isCopy ? 'Bill COPY' : 'Bill'} ${bill['number']}',
      ['Item', 'Qty', 'TSh'],
      items
          .map((i) => [
                '${i['itemName']}',
                '${i['quantity']}',
                money(i['lineTotalTzs'])
              ])
          .toList(),
      'print',
    );
  }

  Future<void> _viewBill(Map<String, dynamic> bill) async {
    final detail = await _request('cashier/bill', {
      'requestId': _uuid(),
      'operation': 'ReadBill',
      'resourceId': bill['id'],
    });
    if (!mounted) return;
    if (detail['error'] != null) {
      widget.onNotify('${detail['error']}', isError: true);
      return;
    }
    final items = rows(detail['items']);
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${bill['number']} · ${bill['waiterName']}'),
        content: SizedBox(
          width: 540,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${bill['table']} · ${bill['createdAt'] ?? ''}',
                  style: const TextStyle(color: _muted, fontSize: 13),
                ),
                const Divider(height: 20),
                if (items.isEmpty)
                  Text(t('Hakuna vitu.', 'No items.'),
                      style: const TextStyle(color: _muted))
                else
                  ...items.map((i) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            Expanded(
                                child: Text(
                                    '${i['quantity']} × ${i['itemName']}')),
                            Text(money(i['lineTotalTzs']),
                                style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontFeatures: _tabular)),
                          ],
                        ),
                      )),
                const Divider(height: 20),
                Text('${t('Jumla', 'Total')}: TSh ${money(bill['total'])}',
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, fontFeatures: _tabular)),
                Text(
                    '${t('Iliyobaki', 'Remaining')}: TSh ${money(bill['remaining'])}',
                    style: const TextStyle(fontFeatures: _tabular)),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(t('Funga', 'Close')),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              setState(() {
                _tab = 6;
                _requestType = 'Correction';
                _resourceId = '${bill['id']}';
              });
            },
            child: Text(t('Omba marekebisho', 'Request correction')),
          ),
          _button(
            t('Chapisha COPY', 'Print COPY'),
            () => _export(
              'Bill COPY ${bill['number']}',
              ['Item', 'Qty', 'TSh'],
              items
                  .map((i) => [
                        '${i['itemName']}',
                        '${i['quantity']}',
                        money(i['lineTotalTzs'])
                      ])
                  .toList(),
              'print',
            ),
            primary: true,
          ),
        ],
      ),
    );
  }

  Future<void> _addPayment() async {
    if (_waiterId == null) return;
    final body = <String, dynamic>{
      'operation': _method == 'Signed bill' ? 'SignBills' : 'AddPayment',
      'waiterId': _waiterId,
    };
    if (_method == 'Signed bill') {
      if (_selectedBills.isEmpty ||
          (_newAccount && _accountName.text.trim().isEmpty) ||
          (!_newAccount && _accountId == null)) {
        widget.onNotify(
          t('Chagua bili na akaunti au ingiza jina jipya.',
              'Select bills and an account or a new name.'),
          isError: true,
        );
        return;
      }
      body.addAll({
        'orderIds': _selectedBills.toList(),
        if (_newAccount)
          'accountName': _accountName.text.trim()
        else
          'accountId': _accountId,
      });
    } else {
      final amount = double.tryParse(_amount.text);
      if (amount == null || !amount.isFinite || amount <= 0) {
        widget.onNotify(
          t('Ingiza kiasi sahihi.', 'Enter a valid amount.'),
          isError: true,
        );
        return;
      }
      if (!await _confirm(
        t('Pokea makabidhiano?', 'Receive submission?'),
        '${_waiter?['name']} · ${_methodLabel(_method)} · TSh ${money(amount)}',
      )) {
        return;
      }
      body.addAll({
        'amount': amount,
        'method': _method,
        'reference': _method == 'M-Pesa' ? _reference.text.trim() : '',
      });
    }
    final result = await _command(body);
    if (result?['success'] == true && mounted) {
      setState(() {
        _amount.clear();
        _reference.clear();
        _selectedBills.clear();
        _newAccount = false;
        _accountName.clear();
      });
    }
  }

  Future<void> _finishSubmission() async {
    final result = await _command(
      {'operation': 'FinishSubmission', 'waiterId': _waiterId},
    );
    if (result?['requiresReason'] == true && mounted) {
      final diff = number(result!['difference']);
      final reason = await _ask(
        '${diff > 0 ? t('Upungufu (Shortage)', 'Shortage') : t('Ziada (Excess)', 'Excess')} · TSh ${money(diff.abs())}',
        hint: t('Maelezo kwa meneja', 'Reason for manager review'),
      );
      if (reason != null) {
        await _command({
          'operation': 'FinishSubmission',
          'waiterId': _waiterId,
          'reason': reason,
        });
      }
    } else if (result?['success'] == true) {
      widget.onNotify(
        t(
          'Makabidhiano yamehifadhiwa. Tofauti ikiwapo inasubiri meneja.',
          'Submission saved. Any difference awaits manager review.',
        ),
      );
    }
  }

  // ---------- TAB 3: SIGNED ACCOUNTS ----------

  Widget _accountsView() {
    final q = _accountSearchCtrl.text.trim().toLowerCase();
    final filteredAccounts = _accounts.where((a) {
      if (_accountFilter == 'STAFF' && a['isStaff'] != true) return false;
      if (_accountFilter == 'DEBT' && number(a['total']) <= 0) return false;
      if (q.isNotEmpty) {
        final hay = '${a['name']} ${a['roleLabel'] ?? ''} ${a['role'] ?? ''}'.toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList();
    return _card(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _heading(t('Akaunti za madeni', 'Signed accounts')),
            _twoCol(
              _select(
                t('Akaunti iliyopo', 'Existing account'),
                _accountId,
                _accounts.map((a) => ('${a['id']}', _accountLabel(a))).toList(),
                (v) => setState(() => _accountId = v),
                caption: t('Akaunti iliyopo', 'Existing account'),
              ),
              _textField(
                t('Jina la akaunti mpya', 'New account name'),
                _accountName,
                hint: t('Andika jina pekee', 'Name only'),
                caption: t('Jina la akaunti mpya', 'New account name'),
              ),
            ),
            _actions([
              _button(
                t('Ongeza akaunti', 'Create account'),
                () async {
                  final name = _accountName.text.trim();
                  if (name.isEmpty) {
                    widget.onNotify(
                        t('Ingiza jina la akaunti.', 'Enter an account name.'),
                        isError: true);
                    return;
                  }
                  final result = await _command({
                    'operation': 'CreateAccount',
                    'accountName': name,
                  });
                  if (result?['success'] == true) _accountName.clear();
                },
                primary: true,
                enabled: widget.canConfirmPayments,
              ),
              _button(
                t('Angalia bili za akaunti', 'View account bills'),
                () => setState(() {
                  _tab = 4;
                  _debtAmount.clear();
                }),
                enabled: _account != null,
              ),
              _button(
                t('Chapisha taarifa (Statement)', 'Print statement'),
                () {
                  final acc = _account;
                  if (acc == null) return;
                  final accBills = rows(acc['bills']);
                  _export(
                    'Account statement · ${acc['name']}',
                    ['Bill', 'Original', 'Outstanding'],
                    accBills
                        .map((b) => [
                              '${b['number'] ?? b['orderId']}',
                              money(b['original']),
                              money(b['remaining']),
                            ])
                        .toList(),
                    'print',
                  );
                },
                enabled: _account != null,
              ),
            ]),
            const SizedBox(height: 16),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SizedBox(
                  width: 280,
                  child: TextField(
                    controller: _accountSearchCtrl,
                    decoration: _inputDecoration(
                      hintText: t('Tafuta akaunti / jina...', 'Search account / name...'),
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                for (final (key, lbl) in [
                  ('ALL', t('Zote', 'All')),
                  ('STAFF', t('Wafanyakazi wa Bar', 'Bar Staff')),
                  ('DEBT', t('Zenye deni', 'With debt')),
                ])
                  ChoiceChip(
                    selected: _accountFilter == key,
                    selectedColor: _plumSoft,
                    label: Text(lbl, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                    onSelected: (_) => setState(() => _accountFilter = key),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            if (filteredAccounts.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Text(
                  _accounts.isEmpty
                      ? t('Hakuna akaunti za madeni bado.',
                          'No signed accounts yet.')
                      : t('Hakuna akaunti zinazolingana na kichujio hiki.',
                          'No accounts match this filter.'),
                  style: const TextStyle(color: _muted),
                ),
              )
            else
              for (final a in filteredAccounts) ...[
                InkWell(
                  onTap: () => setState(() {
                    _accountId = '${a['id']}';
                    _tab = 4;
                    _debtAmount.clear();
                  }),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    child: Row(
                      children: [
                        Expanded(
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                '${a['name']}',
                                style: const TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                  color: _ink,
                                ),
                              ),
                              if ('${a['roleLabel'] ?? ''}'.trim().isNotEmpty)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: _plumSoft,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    '${a['roleLabel']}',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: _plum,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        Text(
                          '${t('Deni', 'Outstanding')} · TSh ${money(a['total'])}',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            fontFeatures: _tabular,
                            color: _ink,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const Divider(height: 1, color: _divider),
              ],
          ],
        ),
      );
  }

  // ---------- TAB 4: DEBT PAYMENTS ----------

  Widget _debtView() {
    final total = number(_account?['total']);
    final amount = double.tryParse(_debtAmount.text) ?? 0;
    final accBills = rows(_account?['bills']);

    return _card(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _heading(t('Malipo ya madeni', 'Debt payments')),
          _halfWidth(
            _select(
              t('Akaunti', 'Account'),
              _accountId,
              _accounts.map((a) => ('${a['id']}', _accountLabel(a))).toList(),
              (v) => setState(() {
                _accountId = v;
                _debtAmount.clear();
                _debtReference.clear();
                _lastReceipt = null;
              }),
              caption: t('Akaunti', 'Account'),
            ),
          ),
          _tintedBanner(
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if ((_account?['name'] ?? '').toString().isNotEmpty)
                  Text(
                    '${_account!['name']} · ${t('Jumla ya deni', 'Total outstanding')}',
                    style: const TextStyle(fontSize: 13, color: _muted),
                  ),
                const SizedBox(height: 4),
                Text(
                  '${t('Jumla ya deni', 'Total account debt')}: TSh ${money(total)}',
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    fontFeatures: _tabular,
                    color: _ink,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (accBills.isNotEmpty) ...[
            _table(
              [
                t('Bili', 'Bill'),
                t('Deni la awali', 'Original'),
                t('Iliyobaki', 'Outstanding'),
              ],
              accBills
                  .map((b) => [
                        '${b['number'] ?? b['orderId']}',
                        money(b['original']),
                        money(b['remaining']),
                      ])
                  .toList(),
              numericCols: const {1, 2},
            ),
            const SizedBox(height: 16),
          ],
          _twoCol(
            _textField(
              t('Kiasi kinacholipwa', 'Amount received'),
              _debtAmount,
              numeric: true,
              hint: '0',
              caption: t('Kiasi cha malipo · TSh', 'Amount received · TSh'),
              onChanged: (_) => setState(() {}),
            ),
            _select(
              t('Njia ya malipo', 'Payment method'),
              _method == 'Signed bill' ? 'Cash' : _method,
              [
                ('Cash', t('Taslimu (Cash)', 'Cash')),
                ('M-Pesa', 'M-Pesa'),
              ],
              (v) => setState(() => _method = v!),
              caption: t('Njia ya malipo', 'Payment method'),
            ),
          ),
          _halfWidth(
            _textField(
              t('Kumbukumbu — hiari', 'Reference — optional'),
              _debtReference,
              hint: t('Namba ya muamala (hiari)', 'Optional reference'),
              caption: t('Kumbukumbu — hiari', 'Reference — optional'),
            ),
          ),
          _tintedBanner(
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${t('Malipo', 'Payment')}: TSh ${money(amount)}',
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    fontFeatures: _tabular,
                    color: _ink,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${t('Salio baada ya malipo', 'Balance after payment')}: TSh ${money(total - amount)}',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    fontFeatures: _tabular,
                    color: amount > total ? _danger : _ink,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  t('Ingiza kiasi au chagua Lipa deni lote',
                      'Enter amount or choose Pay full balance'),
                  style: const TextStyle(fontSize: 12.5, color: _muted),
                ),
              ],
            ),
            padding: const EdgeInsets.all(14),
          ),
          const SizedBox(height: 16),
          _actions([
            _button(
              t('Lipa deni lote', 'Pay full balance'),
              () => setState(() => _debtAmount.text = total.toStringAsFixed(0)),
              enabled: total > 0,
            ),
            _button(
              t('Kagua na pokea malipo', 'Review & receive payment'),
              () async {
                if (!amount.isFinite ||
                    amount <= 0 ||
                    amount > total ||
                    _accountId == null) {
                  widget.onNotify(
                    t('Kiasi kisizidi deni.',
                        'Enter a positive amount within the account balance.'),
                    isError: true,
                  );
                  return;
                }
                if (!await _confirm(
                  t('Thibitisha malipo ya deni', 'Confirm debt payment'),
                  '${_account?['name']} · TSh ${money(amount)}\n${t('Itabaki', 'Remaining')}: ${money(total - amount)}',
                )) {
                  return;
                }
                final result = await _command({
                  'operation': 'PayDebt',
                  'accountId': _accountId,
                  'amount': amount,
                  'method': _method == 'Signed bill' ? 'Cash' : _method,
                  'reference': _debtReference.text.trim(),
                });
                if (result?['success'] == true && mounted) {
                  setState(() {
                    _debtAmount.clear();
                    _debtReference.clear();
                  });
                }
              },
              primary: true,
              enabled: widget.canConfirmPayments && total > 0,
            ),
            if (_lastReceipt != null)
              _button(
                t('Chapisha risiti', 'Print receipt'),
                () => _printReceipt(_lastReceipt!),
              ),
          ]),
          const SizedBox(height: 14),
          Text(
            t(
              'Malipo yanapunguza deni la akaunti. Bili za zamani zinalipwa kwanza. Hakuna mauzo mapya yanayoundwa.',
              'Payment reduces the account debt. Oldest bills are paid first; partial payments are allowed. No new sale is created.',
            ),
            style: const TextStyle(fontSize: 12.5, color: _muted),
          ),
        ],
      ),
    );
  }

  // ---------- TAB 5: EXPENSES ----------

  Widget _expenseView() {
    final expenses = _requests.where((r) => r['type'] == 'Expense').toList();

    return _card(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _heading(t('Matumizi', 'Expenses')),
          _twoCol(
            _textField(
              t('Sababu ya matumizi', 'Purpose'),
              _reason,
              hint: t('Mfano: Barafu, umeme', 'e.g. Ice delivery, utilities'),
              caption: t('Sababu ya matumizi', 'Purpose'),
            ),
            _textField(
              t('Anayepokea', 'Payee'),
              _payee,
              hint: t('Jina la mtoa huduma', 'Supplier or staff name'),
              caption: t('Anayepokea', 'Payee'),
            ),
          ),
          _halfWidth(
            _textField(
              t('Kiasi · TSh', 'Amount · TSh'),
              _requestAmount,
              numeric: true,
              hint: 'TSh',
              caption: t('Kiasi', 'Amount'),
            ),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: _button(
              t('Omba kibali cha meneja', 'Request expense approval'),
              () => _sendRequest(type: 'Expense'),
              primary: true,
              enabled: widget.canConfirmPayments,
            ),
          ),
          const SizedBox(height: 20),
          if (expenses.isEmpty)
            Text(
              t('Hakuna maombi ya matumizi bado.', 'No expense requests yet.'),
              style: const TextStyle(color: _muted, fontSize: 13.5),
            )
          else
            for (final r in expenses.reversed) ...[
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${r['reason']} · TSh ${money(r['amount'])}',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              fontFeatures: _tabular,
                              color: _ink,
                            ),
                          ),
                        ),
                        Text(
                          r['status'] == 'Approved'
                              ? t('Meneja ameidhinisha', 'Manager approved')
                              : r['status'] == 'Pending'
                                  ? t('Inasubiri kibali', 'Pending')
                                  : '${r['status']}${(r['decidedByName'] ?? '').toString().isNotEmpty ? ' · ${r['decidedByName']}' : ''}',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: r['status'] == 'Pending' ? _amber : _ink,
                          ),
                        ),
                      ],
                    ),
                    if (r['status'] == 'Approved') ...[
                      const SizedBox(height: 10),
                      _button(
                        t('Thibitisha matumizi yamelipwa',
                            'Confirm approved expense paid'),
                        () async {
                          if (await _confirm(
                            t('Thibitisha malipo', 'Confirm payout'),
                            '${r['reason']} · TSh ${money(r['amount'])}',
                          )) {
                            await _command({
                              'operation': 'PayExpense',
                              'resourceId': r['id'],
                              'method': 'Cash',
                            });
                          }
                        },
                        primary: true,
                        enabled: widget.canConfirmPayments,
                      ),
                    ],
                  ],
                ),
              ),
              const Divider(height: 1, color: _divider),
            ],
        ],
      ),
    );
  }

  Future<void> _sendRequest({String? type}) async {
    final payeeText = _payee.text.trim();
    final reasonBase = _reason.text.trim();
    final combinedReason = (type == 'Expense' && payeeText.isNotEmpty)
        ? (reasonBase.isEmpty ? payeeText : '$reasonBase — $payeeText')
        : reasonBase;

    final result = await _command({
      'operation': 'Request',
      'type': type ?? _requestType,
      'reason': combinedReason,
      'amount': double.tryParse(_requestAmount.text) ?? 0,
      if (_resourceId != null) 'resourceId': _resourceId,
    });
    if (result?['success'] == true) {
      _reason.clear();
      _payee.clear();
      _requestAmount.clear();
    }
  }

  // ---------- TAB 6: MY REQUESTS / MANAGER APPROVALS ----------

  Widget _requestsView({bool manager = false}) {
    final recordOptions = _requestType == 'DebtWriteOff'
        ? _accounts
            .map((a) => ('${a['id']}', '${a['name']} · ${money(a['total'])}'))
            .toList()
        : _requestType == 'PaymentReversal'
            ? rows(_data['payments'])
                .map((p) => (
                      '${p['id']}',
                      '${p['number']} · ${p['method']} · ${money(p['amount'])}'
                    ))
                .toList()
            : _bills
                .map((b) =>
                    ('${b['id']}', '${b['number']} · ${b['waiterName']}'))
                .toList();

    return _card(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _heading(
            manager
                ? t('Idhini za meneja', 'Manager approvals')
                : t('Maombi yangu', 'My requests'),
            subtitle: manager
                ? null
                : t(
                    'Maombi yangu na majibu ya meneja. Keshia hawezi kuidhinisha au kukataa.',
                    'Cashier submits and follows requests only. Approval and rejection belong to managers.',
                  ),
          ),
          if (!manager) ...[
            _twoCol(
              _select(
                t('Aina ya ombi', 'Request type'),
                _requestType,
                [
                  ('Expense', t('Matumizi', 'Expense')),
                  ('Discount', t('Punguzo (Discount)', 'Discount')),
                  ('Correction', t('Marekebisho ya bili', 'Bill correction')),
                  ('CancelBill', t('Futa bili', 'Cancel bill')),
                  ('PaymentReversal', t('Rudisha malipo', 'Payment reversal')),
                  ('DebtWriteOff', t('Futa deni (Write-off)', 'Debt write-off')),
                ],
                (v) => setState(() {
                  _requestType = v!;
                  _resourceId = null;
                }),
                caption: t('Aina ya ombi', 'Request type'),
              ),
              _requestType == 'Expense'
                  ? _fieldBlock(
                      t('Rekodi inayohusika', 'Record to correct'),
                      TextField(
                        enabled: false,
                        decoration: _inputDecoration(
                          hintText: t('Haihitajiki kwa matumizi',
                              'Not required for expenses'),
                        ),
                      ),
                    )
                  : _select(
                      t('Rekodi inayohusika', 'Record to correct'),
                      _resourceId,
                      recordOptions,
                      (v) => setState(() => _resourceId = v),
                      caption: t('Rekodi inayohusika', 'Record to correct'),
                    ),
            ),
            _twoCol(
              _textField(
                t('Kiasi kinachohusika', 'Amount affected'),
                _requestAmount,
                numeric: true,
                hint: 'TSh',
                caption: t('Kiasi kinachohusika', 'Amount affected'),
              ),
              _textField(
                t('Sababu', 'Reason'),
                _reason,
                hint: t('Andika sababu fupi', 'Short reason'),
                caption: t('Sababu', 'Reason'),
              ),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: _button(
                t('Tuma ombi kwa meneja', 'Send request to manager'),
                () => _sendRequest(),
                primary: true,
                enabled: widget.canConfirmPayments,
              ),
            ),
            const SizedBox(height: 18),
          ],
          if (_requests.isEmpty)
            Text(
              t('Hakuna maombi bado.', 'No requests yet.'),
              style: const TextStyle(color: _muted, fontSize: 13.5),
            )
          else
            for (final r in _requests.reversed) ...[
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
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
                                '${r['type']} · ${r['reason']}',
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: _ink,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'TSh ${money(r['amount'])} · ${r['requestedByName'] ?? ''}',
                                style: const TextStyle(
                                    fontSize: 12.5,
                                    fontFeatures: _tabular,
                                    color: _muted),
                              ),
                              if (r['decision'] != null &&
                                  '${r['decision']}'.trim().isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 3),
                                  child: Text(
                                    '${r['decision']}',
                                    style: const TextStyle(
                                        fontSize: 12.5, color: _ink),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          r['status'] == 'Pending'
                              ? t('Inasubiri meneja', 'Pending manager review')
                              : '${r['status']}${(r['decidedByName'] ?? '').toString().isNotEmpty ? ' · ${r['decidedByName']}' : ''}',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: r['status'] == 'Pending' ? _amber : _ink,
                          ),
                        ),
                      ],
                    ),
                    if (manager &&
                        r['status'] == 'Pending' &&
                        r['requestedBy'] != _actorId) ...[
                      const SizedBox(height: 10),
                      _actions([
                        _button(t('Idhinisha', 'Approve'),
                            () => _decide(r, true),
                            primary: true),
                        _button(t('Kataa', 'Reject'), () => _decide(r, false)),
                      ]),
                    ],
                  ],
                ),
              ),
              const Divider(height: 1, color: _divider),
            ],
        ],
      ),
    );
  }

  Future<void> _decide(Map<String, dynamic> request, bool approve) async {
    final decision = await _ask(t('Sababu ya uamuzi', 'Decision reason'));
    if (decision == null || !mounted) return;
    final pin =
        await _ask(t('PIN yako ya meneja', 'Your manager PIN'), secret: true);
    if (pin == null) return;
    await _command({
      'operation': 'Decide',
      'resourceId': request['id'],
      'approve': approve,
      'decision': decision,
      'pin': pin,
    });
  }

  // ---------- TAB 7: REPORTS (8 Cashier Reports) ----------

  static const int _reportPageSize = 15;

  Widget _datePickerField(String caption, DateTime value, bool isFrom) =>
      _fieldBlock(
        caption,
        InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: _busy ? null : () => _pickDate(isFrom),
          child: InputDecorator(
            decoration: _inputDecoration(),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    value.toIso8601String().substring(0, 10),
                    style: const TextStyle(
                      fontSize: 14,
                      fontFeatures: _tabular,
                      color: _ink,
                    ),
                  ),
                ),
                const Icon(Icons.calendar_today_outlined,
                    size: 16, color: _muted),
              ],
            ),
          ),
        ),
      );

  bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  Widget _reportsView() {
    final detailed = _reportView == 'Detailed';
    final dataset = CashierReports.build(
      data: _data,
      reportKey: _reportType,
      detailed: detailed,
      from: _from,
      to: _to,
      sw: widget.isSwahili,
      waiterId: CashierReports.usesWaiterFilter(_reportType) ? _reportWaiter : null,
      method: CashierReports.usesMethodFilter(_reportType, detailed) ? _reportMethod : null,
      accountId: CashierReports.usesAccountFilter(_reportType) ? _reportAccount : null,
      methodLabel: _methodLabel,
    );
    final totalRows = dataset.rows.length;
    final totalPages = max(1, (totalRows / _reportPageSize).ceil());
    final page = _reportPage.clamp(0, totalPages - 1);
    final pageRows = dataset.rows
        .skip(page * _reportPageSize)
        .take(_reportPageSize)
        .toList();
    final highlightOnThisPage =
        dataset.highlightLastRow && page == totalPages - 1 && pageRows.isNotEmpty;

    final now = DateTime.now();
    final yesterday = now.subtract(const Duration(days: 1));
    final weekStart = now.subtract(Duration(days: now.weekday - 1));
    final isToday = _sameDay(_from, now) && _sameDay(_to, now);
    final isYesterday = _sameDay(_from, yesterday) && _sameDay(_to, yesterday);
    final isThisWeek = _sameDay(_from, weekStart) && _sameDay(_to, now);

    final reportOptions = [
      for (final k in CashierReports.keys)
        (k, CashierReports.label(k, widget.isSwahili)),
    ];
    final showWaiter = CashierReports.usesWaiterFilter(_reportType);
    final showMethod = CashierReports.usesMethodFilter(_reportType, detailed);
    final showAccount = CashierReports.usesAccountFilter(_reportType);

    final filterWidgets = <Widget>[
      if (showWaiter)
        _select(
          t('Mhudumu', 'Waiter'),
          _reportWaiter ?? 'all',
          [
            ('all', t('Wahudumu wote', 'All waiters')),
            ..._waiters.map((w) => ('${w['id']}', '${w['name']}')),
          ],
          (v) => setState(() {
            _reportWaiter = v == 'all' ? null : v;
            _reportPage = 0;
          }),
          caption: t('Mhudumu', 'Waiter'),
        ),
      if (showAccount)
        _select(
          t('Akaunti', 'Account'),
          _reportAccount ?? 'all',
          [
            ('all', t('Akaunti zote', 'All accounts')),
            ..._accounts.map((a) => ('${a['id']}', '${a['name']}')),
          ],
          (v) => setState(() {
            _reportAccount = v == 'all' ? null : v;
            _reportPage = 0;
          }),
          caption: t('Akaunti', 'Account'),
        ),
      if (showMethod)
        _select(
          t('Njia ya malipo', 'Method'),
          _reportMethod ?? 'all',
          [
            ('all', t('Njia zote', 'All methods')),
            ('Cash', _methodLabel('Cash')),
            ('M-Pesa', _methodLabel('M-Pesa')),
            ('Mixx by Yas', _methodLabel('Mixx by Yas')),
            ('Airtel Money', _methodLabel('Airtel Money')),
            ('Card', _methodLabel('Card')),
          ],
          (v) => setState(() {
            _reportMethod = v == 'all' ? null : v;
            _reportPage = 0;
          }),
          caption: t('Njia ya malipo', 'Method'),
        ),
    ];

    return _card(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _heading(
            t('Ripoti', 'Reports'),
            trailing: Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  t('Ripoti 8 · Eneo la keshia', 'Reports 8 · Cashier workspace'),
                  style: const TextStyle(fontSize: 12, color: _muted),
                ),
                const SizedBox(width: 4),
                _quickChip(
                  t('Leo', 'Today'),
                  () => setState(() {
                    _from = now;
                    _to = now;
                    _reportPage = 0;
                  }),
                  highlight: isToday,
                ),
                _quickChip(
                  t('Jana', 'Yesterday'),
                  () => setState(() {
                    _from = yesterday;
                    _to = yesterday;
                    _reportPage = 0;
                  }),
                  highlight: isYesterday,
                ),
                _quickChip(
                  t('Wiki hii', 'This week'),
                  () => setState(() {
                    _from = weekStart;
                    _to = now;
                    _reportPage = 0;
                  }),
                  highlight: isThisWeek,
                ),
              ],
            ),
          ),
          _twoCol(
            _select(
              t('Ripoti · aina 8', 'Report · 8 types'),
              _reportType,
              reportOptions,
              (v) => setState(() {
                _reportType = v!;
                _reportPage = 0;
              }),
              caption: t('Ripoti · aina 8', 'Report · 8 types'),
            ),
            _select(
              t('Muonekano', 'View'),
              _reportView,
              [
                ('Summary', t('Muhtasari', 'Summary')),
                ('Detailed', t('Maelezo kamili', 'Detailed')),
              ],
              (v) => setState(() {
                _reportView = v!;
                _reportPage = 0;
              }),
              caption: t('Muonekano', 'View'),
            ),
          ),
          _twoCol(
            _datePickerField(t('Kuanzia tarehe', 'From date'), _from, true),
            _datePickerField(t('Mpaka tarehe', 'To date'), _to, false),
          ),
          if (filterWidgets.length == 1)
            _halfWidth(filterWidgets.first)
          else if (filterWidgets.length >= 2)
            _twoCol(filterWidgets[0], filterWidgets[1]),
          _actions([
            _button(
              t('Onyesha ripoti', 'Show report'),
              () => _load(silent: true),
              primary: true,
            ),
            for (final f in [
              ('pdf', 'PDF'),
              ('xlsx', 'Excel'),
              ('print', t('Chapisha 80 mm', 'Print 80 mm')),
            ])
              _button(
                f.$2,
                () => _export(
                  'Cashier ${dataset.title} ${_from.toIso8601String().substring(0, 10)} to ${_to.toIso8601String().substring(0, 10)}',
                  dataset.headers,
                  dataset.rows,
                  f.$1,
                ),
              ),
          ]),
          const SizedBox(height: 16),
          _tintedBanner(
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  dataset.title,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: _ink,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  dataset.subtitle,
                  style: const TextStyle(fontSize: 12.5, color: _muted),
                ),
                const SizedBox(height: 3),
                Text(
                  dataset.note,
                  style: const TextStyle(fontSize: 12, color: _muted),
                ),
              ],
            ),
            padding: const EdgeInsets.all(14),
          ),
          const SizedBox(height: 8),
          _table(
            dataset.headers,
            pageRows,
            numericCols: dataset.numericCols,
            highlightLastRow: highlightOnThisPage,
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '$totalRows ${t('mistari', 'rows')} · ${t('Ukurasa', 'Page')} ${page + 1} / $totalPages',
                style: const TextStyle(fontSize: 12, color: _muted, fontFeatures: _tabular),
              ),
              Row(
                children: [
                  OutlinedButton(
                    onPressed: page > 0 ? () => setState(() => _reportPage = page - 1) : null,
                    child: Text(t('Nyuma', 'Previous')),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton(
                    onPressed: page + 1 < totalPages ? () => setState(() => _reportPage = page + 1) : null,
                    child: Text(t('Mbele', 'Next')),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _pickDate(bool from) async {
    final value = await showDatePicker(
      context: context,
      initialDate: from ? _from : _to,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (value != null && mounted) {
      setState(() {
        if (from) {
          _from = value;
          if (_to.isBefore(_from)) _to = _from;
        } else {
          _to = value;
          if (_from.isAfter(_to)) _from = _to;
        }
      });
    }
  }

  Future<void> _export(String title, List<String> headers,
      List<List<String>> values, String format) async {
    try {
      await BarBill.report(
        title,
        headers,
        values,
        format,
        paperWidthMm: format == 'print' ? 80 : null,
      );
    } catch (e) {
      widget.onNotify(e.toString(), isError: true);
    }
  }

  Future<void> _testPrinter() async {
    await _export(
      'MAGIQUE POS · 80 mm Printer Test',
      ['Item', 'Status'],
      [
        ['Cashier', _actorName.isEmpty ? 'Cashier' : _actorName],
        ['Paper', '80 mm thermal'],
        ['Time', DateTime.now().toIso8601String().substring(0, 19)],
        ['Result', 'OK'],
      ],
      'print',
    );
  }

  Future<void> _printReceipt(Map<String, dynamic> receipt) => _export(
        'Cashier receipt ${receipt['id']}',
        ['Field', 'Value'],
        [
          ['Cashier', '${receipt['cashierName']}'],
          ['Waiter', '${receipt['waiterName'] ?? ''}'],
          ['Account', '${receipt['accountName'] ?? ''}'],
          ['Type', '${receipt['kind']}'],
          ['Method', '${receipt['method']}'],
          ['TSh', money(receipt['amount'])],
          ['Reference', '${receipt['reference'] ?? ''}'],
          ['Time', '${receipt['createdAt']}'],
        ],
        'print',
      );

  // ---------- TAB 8: CLOSE / SETTINGS ----------

  Widget _closeView() {
    final openSubmissions = _submissions
        .where((s) => s['status'] == 'Open' || s['status'] == 'PendingReview')
        .length;
    final pendingApprovals =
        _requests.where((r) => r['status'] == 'Pending').length;

    return _card(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _heading(t('Funga kazi / Mipangilio', 'Close / Settings')),
          _statusCheckRow(
            t('Makabidhiano yaliyo wazi', 'Open submissions'),
            openSubmissions == 0
                ? t('Sawa (0)', 'Ready (0)')
                : '${t('Inahitaji ukaguzi', 'Review required')} ($openSubmissions)',
            needsAttention: openSubmissions > 0,
          ),
          const Divider(height: 1, color: _divider),
          _statusCheckRow(
            t('Maombi yanayosubiri', 'Pending approvals'),
            pendingApprovals == 0
                ? t('Sawa (0)', 'Ready (0)')
                : '${t('Inahitaji ukaguzi', 'Review required')} ($pendingApprovals)',
            needsAttention: pendingApprovals > 0,
          ),
          const Divider(height: 1, color: _divider),
          const SizedBox(height: 16),
          _actions([
            _button(
              t('Kagua muhtasari wa kufunga', 'Review closing summary'),
              () => setState(() => _tab = 7),
              primary: true,
            ),
            _button(
              t('Funga kazi', 'Finish work'),
              () async {
                if (await _confirm(
                  t('Funga kazi?', 'Finish work?'),
                  t(
                    'Rekodi na madeni vitaendelea kuhifadhiwa.',
                    'Records and outstanding debts remain saved.',
                  ),
                )) {
                  final result = await _command({'operation': 'FinishWork'});
                  if (result?['success'] == true) {
                    widget.onNotify(
                        t('Kazi imefungwa.', 'Work summary closed.'));
                  }
                }
              },
              enabled: widget.canConfirmPayments,
            ),
          ]),
          if (_submissions.isNotEmpty) ...[
            const SizedBox(height: 18),
            _table(
              [t('Mhudumu', 'Waiter'), t('Hali', 'Status'), t('Tofauti', 'Difference')],
              _submissions
                  .map((s) => [
                        '${s['waiterName']}',
                        '${s['status']}',
                        money(s['difference']),
                      ])
                  .toList(),
              numericCols: const {2},
            ),
          ],
          const SizedBox(height: 24),
          _subHeading(t('Kituo cha kazi', 'Workstation')),
          _twoCol(
            _fieldBlock(
              t('Lugha', 'Language'),
              InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: widget.onLanguage,
                child: InputDecorator(
                  decoration: _inputDecoration(),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          widget.isSwahili ? 'Kiswahili' : 'English',
                          style: const TextStyle(fontSize: 14, color: _ink),
                        ),
                      ),
                      const Icon(Icons.keyboard_arrow_down_rounded,
                          color: _ink),
                    ],
                  ),
                ),
              ),
            ),
            _fieldBlock(
              t('Printer ya risiti', 'Receipt printer'),
              InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: widget.onPrinterSettings,
                child: InputDecorator(
                  decoration: _inputDecoration(),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          t('Keshia · 80 mm', 'Cashier · 80 mm'),
                          style: const TextStyle(fontSize: 14, color: _ink),
                        ),
                      ),
                      const Icon(Icons.keyboard_arrow_down_rounded,
                          color: _ink),
                    ],
                  ),
                ),
              ),
            ),
          ),
          _actions([
            _button(
              t('Jaribu printer', 'Test printer'),
              _testPrinter,
              primary: true,
            ),
            if (widget.onPrinterSettings != null)
              _button(
                t('Mipangilio ya printer', 'Printer settings'),
                widget.onPrinterSettings!,
              ),
            if (widget.onLock != null)
              _button(t('Funga skrini', 'Lock screen'), widget.onLock!),
            if (widget.onSignOut != null)
              _button(t('Ondoka', 'Sign out'), widget.onSignOut!),
          ]),
          const SizedBox(height: 24),
          _subHeading(t('Risiti na historia', 'Receipts & history')),
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              t('Chagua risiti kuchapisha NAKALA (COPY).',
                  'Select a receipt to reprint a COPY.'),
              style: const TextStyle(fontSize: 12.5, color: _muted),
            ),
          ),
          _table(
            [
              t('Muda', 'Time'),
              t('Aina', 'Type'),
              t('Mhudumu / Akaunti', 'Waiter / Account'),
              t('Njia', 'Method'),
              'TSh',
            ],
            _receipts.reversed
                .map((r) => [
                      '${r['createdAt']}',
                      '${r['kind']}',
                      '${r['waiterName'] ?? r['accountName'] ?? ''}',
                      _methodLabel('${r['method']}'),
                      money(r['amount']),
                    ])
                .toList(),
            numericCols: const {4},
            onTap: (i) => _printReceipt({
              ..._receipts.reversed.elementAt(i),
              'id': 'COPY ${_receipts.reversed.elementAt(i)['id']}',
            }),
          ),
        ],
      ),
    );
  }

  Widget _statusCheckRow(String label, String status,
          {required bool needsAttention}) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            Expanded(
              child: Text(label,
                  style: const TextStyle(fontSize: 14, color: _ink)),
            ),
            Text(
              status,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: needsAttention ? _amber : _teal,
              ),
            ),
          ],
        ),
      );
}

class _CashierTableRows extends DataTableSource {
  final List<List<String>> values;
  final void Function(int)? onTap;
  _CashierTableRows(this.values, this.onTap);

  @override
  DataRow? getRow(int index) => index >= values.length
      ? null
      : DataRow.byIndex(
          index: index,
          onSelectChanged: onTap == null ? null : (_) => onTap!(index),
          cells: values[index].map((v) => DataCell(Text(v))).toList(),
        );

  @override
  int get rowCount => values.length;

  @override
  bool get isRowCountApproximate => false;

  @override
  int get selectedRowCount => 0;
}
