// Magique Enterprise Data Table
// Standardized Cloudflare/AWS-inspired data table with pagination (10/20/50),
// column sorting, multi-select bulk actions, density toggle, and automatic
// responsive mobile card fallback.

import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/tokens/design_tokens.dart';
import '../../core/utils/responsive.dart';

enum MagiqueTableDensity {
  compact,
  comfortable,
}

/// Represents an interactive action item for a table row (used in compact 3-dots menus or drawers).
class MagiqueRowAction<T> {
  final String label;
  final IconData icon;
  final void Function(T item) onTap;
  final Color? color;
  final bool isDestructive;
  final bool isPrimary;
  final String? tooltip;

  const MagiqueRowAction({
    required this.label,
    required this.icon,
    required this.onTap,
    this.color,
    this.isDestructive = false,
    this.isPrimary = false,
    this.tooltip,
  });
}

/// Compact 3-dots overflow popover menu widget for tabular rows.
class MagiqueRowActionMenu<T> extends StatelessWidget {
  final T item;
  final List<MagiqueRowAction<T>> actions;
  final Widget? primaryAction;

  const MagiqueRowActionMenu({
    super.key,
    required this.item,
    required this.actions,
    this.primaryAction,
  });

  @override
  Widget build(BuildContext context) {
    if (actions.isEmpty && primaryAction == null) return const SizedBox.shrink();

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        if (primaryAction != null) ...[
          primaryAction!,
          const SizedBox(width: 4),
        ],
        if (actions.isNotEmpty)
          Theme(
            data: Theme.of(context).copyWith(
              popupMenuTheme: PopupMenuThemeData(
                color: AppColors.cardSurface,
                surfaceTintColor: Colors.transparent,
                shape: RoundedRectangleBorder(
                  borderRadius: AppRadius.radiusMd,
                  side: const BorderSide(color: AppColors.borderLight),
                ),
                elevation: 4,
                textStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
              ),
            ),
            child: PopupMenuButton<int>(
              tooltip: 'More actions',
              icon: const Icon(Icons.more_vert_rounded, size: 18, color: AppColors.textSecondary),
              padding: EdgeInsets.zero,
              splashRadius: 18,
              position: PopupMenuPosition.under,
              onSelected: (index) {
                if (index >= 0 && index < actions.length) {
                  actions[index].onTap(item);
                }
              },
              itemBuilder: (ctx) {
                return [
                  for (int i = 0; i < actions.length; i++)
                    PopupMenuItem<int>(
                      value: i,
                      height: 36,
                      child: Row(
                        children: [
                          Icon(
                            actions[i].icon,
                            size: 16,
                            color: actions[i].isDestructive
                                ? AppColors.dangerRed
                                : (actions[i].color ?? AppColors.textSecondary),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            actions[i].label,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: actions[i].isDestructive
                                  ? AppColors.dangerRed
                                  : (actions[i].color ?? AppColors.textPrimary),
                            ),
                          ),
                        ],
                      ),
                    ),
                ];
              },
            ),
          ),
      ],
    );
  }
}

class MagiqueTableColumn<T> {
  final String id;
  final String label;
  final bool numeric;
  final bool sortable;
  final bool isActionColumn;
  final int Function(T a, T b)? comparator;
  final Widget Function(BuildContext context, T item) cellBuilder;

  const MagiqueTableColumn({
    required this.id,
    required this.label,
    required this.cellBuilder,
    this.numeric = false,
    this.sortable = false,
    this.isActionColumn = false,
    this.comparator,
  });
}

class MagiqueDataTable<T> extends StatefulWidget {
  final List<T> items;
  final List<MagiqueTableColumn<T>> columns;
  final String Function(T item) itemId;

  final String? title;
  final String? subtitle;
  final bool selectable;
  final List<Widget> Function(
    BuildContext context,
    List<T> selectedItems,
    VoidCallback clearSelection,
  )? bulkActionsBuilder;
  final List<Widget>? toolbarActions;
  final Widget? filterBar;

  final String? searchHint;
  final bool Function(T item, String query)? searchMatcher;

  final void Function(T item)? onRowTap;
  final Widget Function(BuildContext context, T item)? mobileCardBuilder;

  final List<int> availablePageSizes;
  final int initialPageSize;
  final int? initialSortColumnIndex;
  final bool initialSortAscending;
  final MagiqueTableDensity initialDensity;
  final bool showDensityToggle;
  final bool showPagination;

  final bool isSwahili;
  final String? emptyTitle;
  final String? emptySubtitle;
  final VoidCallback? onClearExternalFilters;

  const MagiqueDataTable({
    super.key,
    required this.items,
    required this.columns,
    required this.itemId,
    this.title,
    this.subtitle,
    this.selectable = false,
    this.bulkActionsBuilder,
    this.toolbarActions,
    this.filterBar,
    this.searchHint,
    this.searchMatcher,
    this.onRowTap,
    this.mobileCardBuilder,
    this.availablePageSizes = const [10, 20, 50],
    this.initialPageSize = 10,
    this.initialSortColumnIndex,
    this.initialSortAscending = true,
    this.initialDensity = MagiqueTableDensity.comfortable,
    this.showDensityToggle = true,
    this.showPagination = true,
    this.isSwahili = false,
    this.emptyTitle,
    this.emptySubtitle,
    this.onClearExternalFilters,
  });

  @override
  State<MagiqueDataTable<T>> createState() => _MagiqueDataTableState<T>();
}

class _MagiqueDataTableState<T> extends State<MagiqueDataTable<T>> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _horizontalScrollController = ScrollController();
  String _searchQuery = '';
  int? _sortColumnIndex;
  bool _sortAscending = true;
  late int _rowsPerPage;
  int _currentPage = 0;
  late MagiqueTableDensity _density;
  final Set<String> _selectedIds = <String>{};
  bool _canScrollLeft = false;
  bool _canScrollRight = false;

  @override
  void initState() {
    super.initState();
    _sortColumnIndex = widget.initialSortColumnIndex;
    _sortAscending = widget.initialSortAscending;
    _density = widget.initialDensity;
    _rowsPerPage = widget.availablePageSizes.contains(widget.initialPageSize)
        ? widget.initialPageSize
        : widget.availablePageSizes.first;

    _horizontalScrollController.addListener(_updateScrollIndicators);
    WidgetsBinding.instance.addPostFrameCallback((_) => _updateScrollIndicators());
  }

  void _updateScrollIndicators() {
    if (!_horizontalScrollController.hasClients) return;
    final pos = _horizontalScrollController.position;
    final canLeft = pos.pixels > 2;
    final canRight = pos.pixels < (pos.maxScrollExtent - 2);
    if (canLeft != _canScrollLeft || canRight != _canScrollRight) {
      if (mounted) {
        setState(() {
          _canScrollLeft = canLeft;
          _canScrollRight = canRight;
        });
      }
    }
  }

  @override
  void didUpdateWidget(covariant MagiqueDataTable<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Prune selections that no longer exist in the current item list
    final validIds = widget.items.map(widget.itemId).toSet();
    _selectedIds.removeWhere((id) => !validIds.contains(id));

    // Clamp current page when dataset shrinks
    final total = _filteredAndSortedItems().length;
    final maxPage = total == 0 ? 0 : (total - 1) ~/ _rowsPerPage;
    if (_currentPage > maxPage) {
      _currentPage = maxPage;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) => _updateScrollIndicators());
  }

  @override
  void dispose() {
    _horizontalScrollController.removeListener(_updateScrollIndicators);
    _horizontalScrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  List<T> _filteredAndSortedItems() {
    Iterable<T> result = widget.items;

    if (widget.searchMatcher != null && _searchQuery.trim().isNotEmpty) {
      final q = _searchQuery.trim().toLowerCase();
      result = result.where((item) => widget.searchMatcher!(item, q));
    }

    final list = result.toList();

    if (_sortColumnIndex != null &&
        _sortColumnIndex! >= 0 &&
        _sortColumnIndex! < widget.columns.length) {
      final col = widget.columns[_sortColumnIndex!];
      if (col.sortable && col.comparator != null) {
        list.sort((a, b) {
          final cmp = col.comparator!(a, b);
          return _sortAscending ? cmp : -cmp;
        });
      }
    }

    return list;
  }

  void _clearSelection() {
    if (_selectedIds.isEmpty) return;
    setState(() => _selectedIds.clear());
  }

  void _toggleRowSelection(String id, bool selected) {
    setState(() {
      if (selected) {
        _selectedIds.add(id);
      } else {
        _selectedIds.remove(id);
      }
    });
  }

  void _toggleSelectAllOnPage(List<T> pageItems, bool selectAll) {
    setState(() {
      if (selectAll) {
        for (final item in pageItems) {
          _selectedIds.add(widget.itemId(item));
        }
      } else {
        for (final item in pageItems) {
          _selectedIds.remove(widget.itemId(item));
        }
      }
    });
  }

  double get _rowHeight => _density == MagiqueTableDensity.compact ? 44 : 56;

  @override
  Widget build(BuildContext context) {
    final isMobile = Responsive.isMobile(context);
    final processedItems = _filteredAndSortedItems();
    final totalCount = processedItems.length;
    final totalPages = totalCount == 0 ? 1 : (totalCount / _rowsPerPage).ceil();
    final safePage = _currentPage.clamp(0, totalPages - 1);
    final startIndex = widget.showPagination ? safePage * _rowsPerPage : 0;
    final endIndex = widget.showPagination
        ? math.min(startIndex + _rowsPerPage, totalCount)
        : totalCount;
    final pageItems = totalCount == 0
        ? <T>[]
        : processedItems.sublist(startIndex, endIndex);

    final selectedItems = widget.selectable
        ? processedItems.where((item) => _selectedIds.contains(widget.itemId(item))).toList()
        : <T>[];

    final hasToolbar = widget.title != null ||
        widget.searchMatcher != null ||
        (widget.toolbarActions != null && widget.toolbarActions!.isNotEmpty) ||
        widget.showDensityToggle;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.cardSurface,
        borderRadius: AppRadius.radiusLg,
        border: Border.all(color: AppColors.borderLight),
        boxShadow: AppShadows.card,
      ),
      child: ClipRRect(
        borderRadius: AppRadius.radiusLg,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 1. Contextual Bulk Action Bar (replaces or sits above toolbar when rows are checked)
            if (widget.selectable && selectedItems.isNotEmpty)
              _buildBulkActionBar(context, selectedItems, processedItems),

            // 2. Unified Table Toolbar
            if (hasToolbar)
              _buildToolbar(context, totalCount, isMobile),

            // 3. Optional Inline Filter Bar
            if (widget.filterBar != null)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.base,
                  vertical: AppSpacing.sm,
                ),
                decoration: const BoxDecoration(
                  color: AppColors.subtleSurface,
                  border: Border(bottom: BorderSide(color: AppColors.borderLight)),
                ),
                child: widget.filterBar!,
              ),

            // 4. Table Body or Responsive Mobile Card Fallback
            if (pageItems.isEmpty)
              _buildEmptyState(context)
            else if (isMobile)
              _buildMobileCardList(context, pageItems)
            else
              _buildDesktopTable(context, pageItems),

            // 5. Amazon / Cloudflare Style Pagination Footer
            if (widget.showPagination && totalCount > 0)
              _buildPaginationFooter(
                context: context,
                totalCount: totalCount,
                startIndex: startIndex,
                endIndex: endIndex,
                currentPage: safePage,
                totalPages: totalPages,
                isMobile: isMobile,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildBulkActionBar(
    BuildContext context,
    List<T> selectedItems,
    List<T> allFilteredItems,
  ) {
    final allSelected = selectedItems.length == allFilteredItems.length && allFilteredItems.isNotEmpty;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.base, vertical: AppSpacing.sm + 2),
      decoration: BoxDecoration(
        color: AppColors.primaryBlueTint,
        border: Border(
          bottom: BorderSide(color: AppColors.primaryBlue.withValues(alpha: 0.25)),
        ),
      ),
      child: Wrap(
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.sm,
        crossAxisAlignment: WrapCrossAlignment.center,
        alignment: WrapAlignment.spaceBetween,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.primaryBlue,
                  borderRadius: AppRadius.radiusPill,
                ),
                child: Text(
                  widget.isSwahili
                      ? '${selectedItems.length} vimechaguliwa'
                      : '${selectedItems.length} selected',
                  style: AppTypography.tabularStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              if (!allSelected && allFilteredItems.length > selectedItems.length)
                TextButton(
                  onPressed: () {
                    setState(() {
                      for (final item in allFilteredItems) {
                        _selectedIds.add(widget.itemId(item));
                      }
                    });
                  },
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    foregroundColor: AppColors.primaryBlueDark,
                  ),
                  child: Text(
                    widget.isSwahili
                        ? 'Chagua vyote (${allFilteredItems.length})'
                        : 'Select all ${allFilteredItems.length}',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ),
              TextButton(
                onPressed: _clearSelection,
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  foregroundColor: AppColors.textSecondary,
                ),
                child: Text(
                  widget.isSwahili ? 'Ondoa chaguo' : 'Clear',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          if (widget.bulkActionsBuilder != null)
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              children: widget.bulkActionsBuilder!(context, selectedItems, _clearSelection),
            ),
        ],
      ),
    );
  }

  Widget _buildToolbar(BuildContext context, int totalCount, bool isMobile) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.base, vertical: AppSpacing.md),
      decoration: const BoxDecoration(
        color: AppColors.cardSurface,
        border: Border(bottom: BorderSide(color: AppColors.borderLight)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isCompactToolbar = isMobile || constraints.maxWidth < 560;
          final searchField = widget.searchMatcher != null
              ? SizedBox(
                  width: isCompactToolbar ? constraints.maxWidth : 250,
                  height: 36,
                  child: TextField(
                    controller: _searchController,
                    onChanged: (val) {
                      setState(() {
                        _searchQuery = val;
                        _currentPage = 0;
                      });
                    },
                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500),
                    decoration: InputDecoration(
                      hintText: widget.searchHint ?? (widget.isSwahili ? 'Tafuta...' : 'Search records...'),
                      hintStyle: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                      prefixIcon: const Icon(Icons.search_rounded, size: 16, color: AppColors.textMuted),
                      suffixIcon: _searchQuery.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.close_rounded, size: 14),
                              onPressed: () {
                                _searchController.clear();
                                setState(() {
                                  _searchQuery = '';
                                  _currentPage = 0;
                                });
                              },
                            )
                          : null,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      border: OutlineInputBorder(
                        borderRadius: AppRadius.radiusMd,
                        borderSide: const BorderSide(color: AppColors.borderLight),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: AppRadius.radiusMd,
                        borderSide: const BorderSide(color: AppColors.borderLight),
                      ),
                    ),
                  ),
                )
              : null;

          return Wrap(
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.sm,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            children: [
              if (widget.title != null)
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: constraints.maxWidth),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              widget.title!,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppColors.subtleSurface,
                              borderRadius: AppRadius.radiusPill,
                              border: Border.all(color: AppColors.borderLight),
                            ),
                            child: Text(
                              '$totalCount',
                              style: AppTypography.tabularStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (widget.subtitle != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          widget.subtitle!,
                          style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted),
                        ),
                      ],
                    ],
                  ),
                ),

              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (searchField != null) searchField,

                  if (widget.toolbarActions != null) ...widget.toolbarActions!,

                  if (widget.showDensityToggle && !isMobile)
                    Tooltip(
                      message: _density == MagiqueTableDensity.compact
                          ? (widget.isSwahili ? 'Nafasi ya Kawaida (Comfortable)' : 'Switch to Comfortable Density')
                          : (widget.isSwahili ? 'Nafasi Fupi (Compact)' : 'Switch to Compact Density'),
                      child: InkWell(
                        onTap: () {
                          setState(() {
                            _density = _density == MagiqueTableDensity.compact
                                ? MagiqueTableDensity.comfortable
                                : MagiqueTableDensity.compact;
                          });
                        },
                        borderRadius: AppRadius.radiusMd,
                        child: Container(
                          height: 34,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          decoration: BoxDecoration(
                            color: AppColors.subtleSurface,
                            borderRadius: AppRadius.radiusMd,
                            border: Border.all(color: AppColors.borderLight),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                _density == MagiqueTableDensity.compact
                                    ? Icons.density_small_rounded
                                    : Icons.density_medium_rounded,
                                size: 15,
                                color: AppColors.textSecondary,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                _density == MagiqueTableDensity.compact
                                    ? (widget.isSwahili ? 'Fupi' : 'Compact')
                                    : (widget.isSwahili ? 'Wastani' : 'Standard'),
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildDesktopTable(BuildContext context, List<T> pageItems) {
    final horizontalPadding = _density == MagiqueTableDensity.compact ? 14.0 : 18.0;
    final colSpacing = _density == MagiqueTableDensity.compact ? 18.0 : 24.0;

    return LayoutBuilder(
      builder: (context, constraints) {
        return Stack(
          children: [
            Scrollbar(
              controller: _horizontalScrollController,
              thumbVisibility: true,
              trackVisibility: true,
              child: SingleChildScrollView(
                controller: _horizontalScrollController,
                scrollDirection: Axis.horizontal,
                physics: const ClampingScrollPhysics(),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minWidth: constraints.maxWidth),
                  child: DataTable(
                    showCheckboxColumn: widget.selectable,
                    sortColumnIndex: _sortColumnIndex,
                    sortAscending: _sortAscending,
                    headingRowHeight: 42,
                    dataRowMinHeight: _rowHeight,
                    dataRowMaxHeight: _rowHeight + 10,
                    horizontalMargin: horizontalPadding,
                    columnSpacing: colSpacing,
                    dividerThickness: 0.8,
                    headingRowColor: WidgetStateProperty.all(AppColors.tableHeaderBg),
                    headingTextStyle: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 11,
                      color: AppColors.textSecondary,
                      letterSpacing: 0.45,
                    ),
                    onSelectAll: widget.selectable
                        ? (checked) => _toggleSelectAllOnPage(pageItems, checked ?? false)
                        : null,
                    columns: [
                      for (int i = 0; i < widget.columns.length; i++)
                        DataColumn(
                          numeric: widget.columns[i].numeric,
                          label: Text(widget.columns[i].label),
                          onSort: widget.columns[i].sortable && widget.columns[i].comparator != null
                              ? (colIndex, ascending) {
                                  setState(() {
                                    _sortColumnIndex = colIndex;
                                    _sortAscending = ascending;
                                    _currentPage = 0;
                                  });
                                }
                              : null,
                        ),
                    ],
                    rows: pageItems.map((item) {
                      final id = widget.itemId(item);
                      final isSelected = _selectedIds.contains(id);

                      return DataRow(
                        selected: isSelected,
                        color: WidgetStateProperty.resolveWith<Color?>((states) {
                          if (states.contains(WidgetState.selected)) {
                            return AppColors.primaryBlueTint.withValues(alpha: 0.65);
                          }
                          if (states.contains(WidgetState.hovered)) {
                            return AppColors.primaryBlueTint.withValues(alpha: 0.30);
                          }
                          return null;
                        }),
                        onSelectChanged: widget.selectable
                            ? (selected) => _toggleRowSelection(id, selected ?? false)
                            : null,
                        cells: widget.columns.map((col) {
                          final canTapCell = widget.onRowTap != null && !col.isActionColumn;
                          return DataCell(
                            col.cellBuilder(context, item),
                            onTap: canTapCell ? () => widget.onRowTap!(item) : null,
                          );
                        }).toList(),
                      );
                    }).toList(),
                  ),
                ),
              ),
            ),

            // Left scroll hint gradient + indicator
            if (_canScrollLeft)
              Positioned(
                left: 0,
                top: 0,
                bottom: 0,
                child: IgnorePointer(
                  child: Container(
                    width: 24,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Colors.black.withValues(alpha: 0.08),
                          Colors.transparent,
                        ],
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                      ),
                    ),
                  ),
                ),
              ),

            // Right scroll hint gradient + indicator (signals to user more columns exist)
            if (_canScrollRight)
              Positioned(
                right: 0,
                top: 0,
                bottom: 0,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IgnorePointer(
                      child: Container(
                        width: 32,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              Colors.transparent,
                              Colors.black.withValues(alpha: 0.08),
                            ],
                            begin: Alignment.centerLeft,
                            end: Alignment.centerRight,
                          ),
                        ),
                      ),
                    ),
                    InkWell(
                      onTap: () {
                        if (_horizontalScrollController.hasClients) {
                          _horizontalScrollController.animateTo(
                            _horizontalScrollController.offset + 220,
                            duration: const Duration(milliseconds: 250),
                            curve: Curves.easeOutCubic,
                          );
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                        decoration: BoxDecoration(
                          color: AppColors.primaryBlue.withValues(alpha: 0.12),
                          borderRadius: const BorderRadius.only(
                            topLeft: Radius.circular(8),
                            bottomLeft: Radius.circular(8),
                          ),
                          border: Border.all(color: AppColors.primaryBlue.withValues(alpha: 0.25)),
                        ),
                        child: const Icon(
                          Icons.chevron_right_rounded,
                          size: 18,
                          color: AppColors.primaryBlue,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildMobileCardList(BuildContext context, List<T> pageItems) {
    return Padding(
      padding: AppSpacing.paddingMd,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (int i = 0; i < pageItems.length; i++) ...[
            if (i > 0) const SizedBox(height: AppSpacing.md),
            GestureDetector(
              onTap: widget.onRowTap != null ? () => widget.onRowTap!(pageItems[i]) : null,
              child: widget.mobileCardBuilder != null
                  ? widget.mobileCardBuilder!(context, pageItems[i])
                  : _buildDefaultMobileCard(context, pageItems[i]),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDefaultMobileCard(BuildContext context, T item) {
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
          for (int i = 0; i < widget.columns.length; i++) ...[
            if (i > 0) const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.columns[i].label,
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.textMuted),
                ),
                Flexible(
                  child: widget.columns[i].cellBuilder(context, item),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    final hasInternalSearch = _searchQuery.trim().isNotEmpty;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxl, horizontal: AppSpacing.lg),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: AppSpacing.paddingMd,
            decoration: BoxDecoration(
              color: AppColors.subtleSurface,
              borderRadius: AppRadius.radiusPill,
              border: Border.all(color: AppColors.borderLight),
            ),
            child: const Icon(Icons.table_rows_outlined, size: 28, color: AppColors.textMuted),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            widget.emptyTitle ?? (widget.isSwahili ? 'Hakuna taarifa zilizopatikana' : 'No matching records found'),
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 14.5,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            widget.emptySubtitle ??
                (widget.isSwahili
                    ? 'Badilisha vigezo vya utafutaji au ongeza rekodi mpya.'
                    : 'Try adjusting your search query or active filters.'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12.5, color: AppColors.textMuted),
          ),
          if (hasInternalSearch || widget.onClearExternalFilters != null) ...[
            const SizedBox(height: AppSpacing.md),
            OutlinedButton.icon(
              onPressed: () {
                if (hasInternalSearch) {
                  _searchController.clear();
                  setState(() {
                    _searchQuery = '';
                    _currentPage = 0;
                  });
                }
                widget.onClearExternalFilters?.call();
              },
              icon: const Icon(Icons.filter_alt_off_rounded, size: 15),
              label: Text(widget.isSwahili ? 'Ondoa Vichujio' : 'Clear Filters'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPaginationFooter({
    required BuildContext context,
    required int totalCount,
    required int startIndex,
    required int endIndex,
    required int currentPage,
    required int totalPages,
    required bool isMobile,
  }) {
    final visiblePages = _computeVisiblePages(currentPage, totalPages);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.base, vertical: AppSpacing.md),
      decoration: const BoxDecoration(
        color: AppColors.subtleSurface,
        border: Border(top: BorderSide(color: AppColors.borderLight)),
      ),
      child: Wrap(
        spacing: AppSpacing.base,
        runSpacing: AppSpacing.sm,
        crossAxisAlignment: WrapCrossAlignment.center,
        alignment: WrapAlignment.spaceBetween,
        children: [
          // Range Summary: "Showing 1–10 of 42"
          Text(
            widget.isSwahili
                ? 'Inaonyesha ${startIndex + 1}–$endIndex kati ya $totalCount'
                : 'Showing ${startIndex + 1}–$endIndex of $totalCount',
            style: AppTypography.tabularStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
          ),

          // Page Size Selector (10 / 20 / 50) + Page Navigation
          Wrap(
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.sm,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              // Amazon / Cloudflare Rows-Per-Page Selector
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    widget.isSwahili ? 'Safu kwa ukurasa:' : 'Rows per page:',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Container(
                    height: 32,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      color: AppColors.cardSurface,
                      borderRadius: AppRadius.radiusMd,
                      border: Border.all(color: AppColors.borderLight),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<int>(
                        value: _rowsPerPage,
                        isDense: true,
                        style: AppTypography.tabularStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                        items: widget.availablePageSizes.map((size) {
                          return DropdownMenuItem<int>(
                            value: size,
                            child: Text('$size'),
                          );
                        }).toList(),
                        onChanged: (newSize) {
                          if (newSize == null) return;
                          setState(() {
                            _rowsPerPage = newSize;
                            _currentPage = 0;
                          });
                        },
                      ),
                    ),
                  ),
                ],
              ),

              // Page Controls: |<  <  [1] [2] ... [N]  >  >|
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!isMobile)
                    _PaginationIconButton(
                      icon: Icons.first_page_rounded,
                      tooltip: widget.isSwahili ? 'Ukurasa wa Kwanza' : 'First page',
                      onPressed: currentPage > 0 ? () => setState(() => _currentPage = 0) : null,
                    ),
                  _PaginationIconButton(
                    icon: Icons.chevron_left_rounded,
                    tooltip: widget.isSwahili ? 'Iliyotangulia' : 'Previous page',
                    onPressed: currentPage > 0 ? () => setState(() => _currentPage = currentPage - 1) : null,
                  ),
                  const SizedBox(width: 4),
                  if (isMobile)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Text(
                        '${currentPage + 1} / $totalPages',
                        style: AppTypography.tabularStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    )
                  else
                    for (final entry in visiblePages)
                      if (entry == -1)
                        const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 6),
                          child: Text(
                            '…',
                            style: TextStyle(color: AppColors.textMuted, fontWeight: FontWeight.w700),
                          ),
                        )
                      else
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          child: _PaginationNumberButton(
                            pageNumber: entry + 1,
                            isActive: entry == currentPage,
                            onTap: () => setState(() => _currentPage = entry),
                          ),
                        ),
                  const SizedBox(width: 4),
                  _PaginationIconButton(
                    icon: Icons.chevron_right_rounded,
                    tooltip: widget.isSwahili ? 'Inayofuata' : 'Next page',
                    onPressed: currentPage < totalPages - 1
                        ? () => setState(() => _currentPage = currentPage + 1)
                        : null,
                  ),
                  if (!isMobile)
                    _PaginationIconButton(
                      icon: Icons.last_page_rounded,
                      tooltip: widget.isSwahili ? 'Ukurasa wa Mwisho' : 'Last page',
                      onPressed: currentPage < totalPages - 1
                          ? () => setState(() => _currentPage = totalPages - 1)
                          : null,
                    ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Returns 0-based page indexes to display, using `-1` to denote an ellipsis.
  List<int> _computeVisiblePages(int current, int total) {
    if (total <= 5) {
      return List.generate(total, (i) => i);
    }
    final pages = <int>[0];
    final windowStart = math.max(1, current - 1);
    final windowEnd = math.min(total - 2, current + 1);

    if (windowStart > 1) pages.add(-1);
    for (int i = windowStart; i <= windowEnd; i++) {
      pages.add(i);
    }
    if (windowEnd < total - 2) pages.add(-1);
    pages.add(total - 1);
    return pages;
  }
}

class _PaginationIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  const _PaginationIconButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onPressed,
        borderRadius: AppRadius.radiusMd,
        child: Container(
          width: 30,
          height: 30,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: enabled ? AppColors.cardSurface : Colors.transparent,
            borderRadius: AppRadius.radiusMd,
            border: Border.all(
              color: enabled ? AppColors.borderLight : Colors.transparent,
            ),
          ),
          child: Icon(
            icon,
            size: 17,
            color: enabled ? AppColors.textPrimary : AppColors.textMuted.withValues(alpha: 0.45),
          ),
        ),
      ),
    );
  }
}

class _PaginationNumberButton extends StatelessWidget {
  final int pageNumber;
  final bool isActive;
  final VoidCallback onTap;

  const _PaginationNumberButton({
    required this.pageNumber,
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: AppRadius.radiusMd,
      child: Container(
        constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
        padding: const EdgeInsets.symmetric(horizontal: 8),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isActive ? AppColors.primaryBlue : AppColors.cardSurface,
          borderRadius: AppRadius.radiusMd,
          border: Border.all(
            color: isActive ? AppColors.primaryBlue : AppColors.borderLight,
          ),
        ),
        child: Text(
          '$pageNumber',
          style: AppTypography.tabularStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: isActive ? Colors.white : AppColors.textPrimary,
          ),
        ),
      ),
    );
  }
}
