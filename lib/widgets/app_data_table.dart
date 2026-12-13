import 'package:flutter/material.dart';
import 'package:invontaire_win/constant/color.dart';
import 'package:invontaire_win/constant/theme.dart';
import 'package:invontaire_win/class/table_sort.dart';

/// Column definition for [AppDataTable]. Give either a fixed [width] or a
/// [flex] share of the remaining space (with [minWidth] as its floor).
class AppColumn {
  final String label;
  final double? width;
  final int flex;
  final double minWidth;
  final Alignment align;

  const AppColumn(this.label, {this.width, this.flex = 1, this.minWidth = 120, this.align = Alignment.centerLeft});

  const AppColumn.fixed(this.label, double this.width, {this.align = Alignment.centerLeft}) : flex = 0, minWidth = 0;

  const AppColumn.numeric(this.label, {double this.width = 110})
    : flex = 0,
      minWidth = 0,
      align = Alignment.centerRight;

  const AppColumn.center(this.label, {double this.width = 100}) : flex = 0, minWidth = 0, align = Alignment.center;

  bool get isFixed => width != null;
}

/// Desktop data table: sticky header, virtualised rows, hover state,
/// 1px row dividers. Must be given a bounded height (e.g. inside Expanded).
/// Scrolls horizontally when the window is narrower than the column minimums.
class AppDataTable extends StatelessWidget {
  final List<AppColumn> columns;
  final int rowCount;
  final List<Widget> Function(BuildContext context, int index) cellsBuilder;
  final void Function(int index)? onRowTap;
  final bool Function(int index)? isRowSelected;
  final Widget? leadingHeader;
  final Widget Function(int index)? leadingCell;
  final double leadingWidth;
  final double rowHeight;
  final ScrollController? scrollController;
  final Widget? footer;
  final Widget? empty;
  final bool loading;
  final Widget? trailingRow;

  /// Click-to-sort headers (Trier). Its keys follow [columns]; the caller
  /// passes `sort.apply(rows)` as the rows it builds.
  final TableSort? sort;

  const AppDataTable({
    super.key,
    required this.columns,
    required this.rowCount,
    required this.cellsBuilder,
    this.onRowTap,
    this.isRowSelected,
    this.leadingHeader,
    this.leadingCell,
    this.leadingWidth = 44,
    this.rowHeight = 46,
    this.scrollController,
    this.footer,
    this.empty,
    this.loading = false,
    this.trailingRow,
    this.sort,
  });

  double get _minWidth {
    var w = leadingCell != null ? leadingWidth : 0.0;
    for (final c in columns) {
      w += c.isFixed ? c.width! : c.minWidth;
    }
    return w + 32; // horizontal padding
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColor.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColor.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Expanded(
            child: LayoutBuilder(
              builder: (context, c) {
                final minW = _minWidth;
                final table = _buildTable(context);
                if (c.maxWidth >= minW) return table;
                return _ControlledScrollbar(
                  thumbVisibility: true,
                  builder: (ctrl) => SingleChildScrollView(
                    controller: ctrl,
                    scrollDirection: Axis.horizontal,
                    child: SizedBox(width: minW, child: table),
                  ),
                );
              },
            ),
          ),
          if (footer != null)
            Container(
              decoration: const BoxDecoration(
                color: AppColor.surfaceMuted,
                border: Border(top: BorderSide(color: AppColor.border)),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: DefaultTextStyle.merge(
                style: const TextStyle(fontWeight: FontWeight.w700),
                child: footer!,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildTable(BuildContext context) {
    final extra = trailingRow != null ? 1 : 0;
    return Column(
      children: [
        // Sticky header
        Container(
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: AppColor.primarySoft,
            border: Border(bottom: BorderSide(color: AppColor.primary.withValues(alpha: 0.35))),
          ),
          child: Row(
            children: [
              if (leadingCell != null) SizedBox(width: leadingWidth, child: leadingHeader ?? const SizedBox()),
              for (var k = 0; k < columns.length; k++) _headerCell(k),
            ],
          ),
        ),
        if (loading) const LinearProgressIndicator(minHeight: 2),
        Expanded(
          child: rowCount == 0 && !loading
              ? (empty ?? const AppEmptyState())
              : _ControlledScrollbar(
                  controller: scrollController,
                  builder: (ctrl) => ListView.builder(
                    controller: ctrl,
                    itemCount: rowCount + extra,
                    itemExtent: null,
                    itemBuilder: (context, i) {
                      if (i == rowCount) return trailingRow!;
                      final cells = cellsBuilder(context, i);
                      return _HoverRow(
                        height: rowHeight,
                        selected: isRowSelected?.call(i) ?? false,
                        onTap: onRowTap == null ? null : () => onRowTap!(i),
                        child: Row(
                          children: [
                            if (leadingCell != null) SizedBox(width: leadingWidth, child: leadingCell!(i)),
                            for (var k = 0; k < columns.length; k++)
                              _cell(columns[k], k < cells.length ? cells[k] : const SizedBox()),
                          ],
                        ),
                      );
                    },
                  ),
                ),
        ),
      ],
    );
  }

  Widget _headerCell(int k) {
    final col = columns[k];
    final label = Text(
      col.label,
      style: AppText.tableHeader.copyWith(color: AppColor.primaryDark),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
    final sort = this.sort;
    if (sort == null || col.label.isEmpty || !sort.canSort(k)) return _cell(col, label);
    final active = sort.column.value == k;
    final asc = sort.ascending.value;
    return _cell(
      col,
      Tooltip(
        message: active ? (asc ? 'Tri croissant · cliquer pour décroissant' : 'Tri décroissant · cliquer pour annuler') : 'Trier',
        waitDuration: const Duration(milliseconds: 500),
        child: InkWell(
          onTap: () => sort.toggle(k),
          borderRadius: BorderRadius.circular(4),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(child: label),
                const SizedBox(width: 4),
                Icon(
                  active ? (asc ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded) : Icons.unfold_more_rounded,
                  size: 14,
                  color: active ? AppColor.primary : AppColor.slate400,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _cell(AppColumn col, Widget child) {
    final aligned = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Align(alignment: col.align, child: child),
    );
    if (col.isFixed) return SizedBox(width: col.width, child: aligned);
    return Expanded(flex: col.flex, child: aligned);
  }
}

class _HoverRow extends StatefulWidget {
  final double height;
  final bool selected;
  final VoidCallback? onTap;
  final Widget child;
  const _HoverRow({required this.height, required this.selected, required this.onTap, required this.child});

  @override
  State<_HoverRow> createState() => _HoverRowState();
}

class _HoverRowState extends State<_HoverRow> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final bg = widget.selected
        ? AppColor.primarySoft
        : _hover
        ? AppColor.rowHover
        : Colors.transparent;
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      cursor: widget.onTap != null ? SystemMouseCursors.click : MouseCursor.defer,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 500),
          constraints: BoxConstraints(minHeight: widget.height),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          decoration: BoxDecoration(
            color: bg,
            border: Border(
              bottom: const BorderSide(color: AppColor.border, width: 0.8),
              left: BorderSide(color: widget.selected ? AppColor.primary : Colors.transparent, width: 3),
            ),
          ),
          child: widget.child,
        ),
      ),
    );
  }
}

/// Neutral empty-state block used inside tables and panels.
class AppEmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;

  const AppEmptyState({
    super.key,
    this.icon = Icons.inbox_outlined,
    this.title = 'Aucune donnée',
    this.message,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(color: AppColor.neutralSoft, borderRadius: BorderRadius.circular(12)),
              child: Icon(icon, size: 26, color: AppColor.slate400),
            ),
            const SizedBox(height: 12),
            Text(title, style: AppText.bodyStrong),
            if (message != null) ...[
              const SizedBox(height: 4),
              Text(message!, style: AppText.muted, textAlign: TextAlign.center),
            ],
            if (action != null) ...[const SizedBox(height: 14), action!],
          ],
        ),
      ),
    );
  }
}

/// Small square icon button for row actions.
class AppRowAction extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final Color? color;

  const AppRowAction({super.key, required this.icon, required this.tooltip, this.onPressed, this.color});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(6),
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Icon(icon, size: 17, color: onPressed == null ? AppColor.border : (color ?? AppColor.slate500)),
        ),
      ),
    );
  }
}

/// Wrapper giving every page the same canvas padding.
class AppPageBody extends StatelessWidget {
  final Widget child;
  const AppPageBody({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Padding(padding: const EdgeInsets.fromLTRB(24, 16, 24, 20), child: child);
  }
}

/// Scrollbar bound to an explicit controller (owned here unless one is given),
/// so it never falls back to the PrimaryScrollController and asserts with
/// "ScrollController has no ScrollPosition attached".
class _ControlledScrollbar extends StatefulWidget {
  final ScrollController? controller;
  final bool? thumbVisibility;
  final Widget Function(ScrollController controller) builder;

  const _ControlledScrollbar({this.controller, this.thumbVisibility, required this.builder});

  @override
  State<_ControlledScrollbar> createState() => _ControlledScrollbarState();
}

class _ControlledScrollbarState extends State<_ControlledScrollbar> {
  ScrollController? _own;

  ScrollController get _ctrl => widget.controller ?? (_own ??= ScrollController());

  @override
  void dispose() {
    _own?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = _ctrl;
    return Scrollbar(
      controller: ctrl,
      thumbVisibility: widget.thumbVisibility,
      child: ScrollConfiguration(
        behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
        child: widget.builder(ctrl),
      ),
    );
  }
}
