import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:invontaire_win/class/table_sort.dart';
import 'package:invontaire_win/controllers/settings_controller.dart';
import 'package:invontaire_win/constant/color.dart';
import 'package:invontaire_win/constant/theme.dart';
import 'package:invontaire_win/controllers/invontaire_controller.dart';
import 'package:invontaire_win/controllers/product_controller.dart';
import 'package:invontaire_win/model/invontaire.dart';
import 'package:invontaire_win/model/lemplacement.dart';
import 'package:invontaire_win/model/pointage.dart';
import 'package:invontaire_win/model/product.dart' show formatQte, fmtNum;
import 'package:invontaire_win/model/user.dart';
import 'package:invontaire_win/widgets/widgets.dart';

class InvontairePage extends StatelessWidget {
  const InvontairePage({super.key});

  InvontaireController get controller => Get.find<InvontaireController>();
  ProductController get productController => Get.find<ProductController>();

  static const _columns = [
    AppColumn.fixed('Code', 120),
    AppColumn('Désignation', flex: 3, minWidth: 220),
    AppColumn.numeric('Qté Stock', width: 96),
    AppColumn.numeric('Qté Inventaire', width: 112),
    AppColumn.center('Écart', width: 88),
    AppColumn('Emplacement', flex: 1, minWidth: 120),
    AppColumn.fixed('Pointage', 110),
    AppColumn('Agent', flex: 1, minWidth: 110),
    AppColumn.fixed('Date', 130),
    AppColumn.center('Actions', width: 84),
  ];

  static const _deletedColumns = [
    AppColumn.fixed('Code', 120),
    AppColumn('Désignation', flex: 3, minWidth: 220),
    AppColumn.numeric('Qté Inventaire', width: 112),
    AppColumn('Expression', flex: 1, minWidth: 110),
    AppColumn('Emplacement', flex: 1, minWidth: 120),
    AppColumn.fixed('Pointage', 110),
    AppColumn('Agent', flex: 1, minWidth: 110),
    AppColumn.fixed('Supprimée le', 130),
    AppColumn('Par', flex: 1, minWidth: 100),
    AppColumn.center('Restaurer', width: 90),
  ];

  static double? _stockOf(Invontaire it) => Get.find<ProductController>().stockByPrdNo[it.invPrdNo];

  /// Trier: one key per column of [_columns] (null = not sortable).
  static final _sort = TableSort<Invontaire>([
    (it) => it.invPrdNo,
    (it) => it.invPrdNom,
    _stockOf,
    (it) => it.invQte,
    (it) {
      final s = _stockOf(it);
      return s == null ? null : (it.invQte ?? 0) - s;
    },
    (it) => it.invLempNom,
    (it) => it.invPntgNom,
    (it) => it.invUsrNom,
    (it) => it.invDate,
    null,
  ]);

  /// Trier for the deleted lines ([_deletedColumns]).
  static final _deletedSort = TableSort<Invontaire>([
    (it) => it.invPrdNo,
    (it) => it.invPrdNom,
    (it) => it.invQte,
    (it) => it.invExp,
    (it) => it.invLempNom,
    (it) => it.invPntgNom,
    (it) => it.invUsrNom,
    (it) => it.invDeletedAt,
    (it) => it.invDeletedByNom,
    null,
  ]);

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Obx(() => AppPageHeader(
              icon: Icons.fact_check_outlined,
              title: 'Inventaire',
              subtitle: Text(
                '${fmtNum(controller.filteredList.length)} lignes de comptage'
                '${controller.hasActiveFilters ? ' · filtres actifs' : ''}'
                '${controller.selected.isEmpty ? '' : ' · ${fmtNum(controller.selectedItems.length)} sélectionnée(s)'}',
              ),
              searchController: controller.searchCtrl,
              onSearchChanged: controller.onSearchChanged,
              searchHint: 'Code ou désignation',
              onRefresh: () => controller.fetchInvontaire(),
              refreshing: controller.isLoading.value,
            )),
        Expanded(
          child: Obx(() => AppExcelFabLayer(
            onExport: controller.filteredList.isEmpty ? null : () => _export(context),
            selectedCount: controller.selectedItems.length,
            child: AppPageBody(
            child: Obx(() {
              if (controller.showDeleted.value) {
                return Column(
                  children: [
                    _toolbar(context),
                    const SizedBox(height: 12),
                    Expanded(child: _deletedTable()),
                  ],
                );
              }
              controller.busyInvNo.value; // rebuild the row buttons while an action runs
              final stock = _stockMap();
              final rows = _sort.apply(controller.filteredList);
              return Column(
                children: [
                  _kpis(rows, stock),
                  const SizedBox(height: 12),
                  _toolbar(context),
                  const SizedBox(height: 12),
                  Expanded(child: _table(context, rows, stock)),
                ],
              );
            }),
          ),
          )),
        ),
      ],
    );
  }

  /// prd_no → prd_qte for the products already loaded by ProductController.
  Map<String, double> _stockMap() {
    final m = <String, double>{};
    for (final p in productController.products) {
      if (p.prdQte != null) m[p.prdNo] = p.prdQte!;
    }
    return m;
  }

  Widget _kpis(List<Invontaire> rows, Map<String, double> stock) {
    double counted = 0;
    double theoretical = 0;
    int withStock = 0;
    int gaps = 0;
    for (final r in rows) {
      counted += r.invQte ?? 0;
      final s = stock[r.invPrdNo];
      if (s != null) {
        withStock++;
        theoretical += s;
        if ((r.invQte ?? 0) != s) gaps++;
      }
    }
    final articles = rows.map((e) => e.invPrdNo).toSet().length;

    return AppKpiStrip(
      children: [
        AppKpiCard(
          icon: Icons.list_alt_rounded,
          label: 'Lignes comptées',
          value: fmtNum(rows.length),
          caption: '$articles articles',
        ),
        AppKpiCard(
          icon: Icons.inventory_outlined,
          tone: AppTone.info,
          label: 'Qté théorique',
          value: formatQte(theoretical),
          caption: '$withStock lignes avec stock',
        ),
        AppKpiCard(
          icon: Icons.qr_code_scanner_rounded,
          tone: AppTone.success,
          label: 'Qté inventaire',
          value: formatQte(counted),
        ),
        AppKpiCard(
          icon: Icons.compare_arrows_rounded,
          tone: gaps > 0 ? AppTone.warning : AppTone.success,
          label: 'Écarts',
          value: '$gaps',
          caption: gaps > 0 ? 'à vérifier' : 'aucun',
        ),
      ],
    );
  }

  Widget _toolbar(BuildContext context) {
    final c = controller;
    return AppToolbar(
      trailing: [
        c.showDeleted.value
            ? ElevatedButton.icon(
                onPressed: c.toggleDeleted,
                icon: const Icon(Icons.arrow_back_rounded, size: 16),
                label: const Text('Retour aux comptages'),
              )
            : OutlinedButton.icon(
                onPressed: c.toggleDeleted,
                icon: const Icon(Icons.restore_from_trash_outlined, size: 16),
                label: const Text('Lignes supprimées'),
              ),
      ],
      children: [
        AppFilterDropdown<Pointage>(
          icon: Icons.checklist_rtl_rounded,
          label: 'Pointage',
          width: 170,
          value: c.pointageController.pointages.firstWhereOrNull((e) => e.pntgNo == c.selectedPntgNo.value),
          items: c.pointageController.pointages,
          itemLabel: (e) => e.pntgNom,
          onChanged: (v) {
            c.selectedPntgNo.value = v?.pntgNo;
            c.fetchInvontaire();
          },
        ),
        AppFilterDropdown<Lemplacement>(
          icon: Icons.place_outlined,
          label: 'Emplacement',
          value: c.lemplacementController.lemplacements.firstWhereOrNull((e) => e.lempNo == c.selectedLempNo.value),
          items: c.lemplacementController.lemplacements,
          itemLabel: (e) => e.lempNom,
          onChanged: (v) {
            c.selectedLempNo.value = v?.lempNo;
            c.fetchInvontaire();
          },
        ),
        AppFilterDropdown<User>(
          icon: Icons.person_outline_rounded,
          label: 'Agent',
          width: 170,
          value: c.userController.users.firstWhereOrNull((e) => e.usrNo == c.selectedUsrNo.value),
          items: c.userController.users,
          itemLabel: (e) => e.usrNom,
          onChanged: (v) {
            c.selectedUsrNo.value = v?.usrNo;
            c.fetchInvontaire();
          },
        ),
        AppDateChip(
          label: 'Du',
          value: c.dateFrom.value,
          onTap: () => _pickDate(context, true),
          onClear: () {
            c.dateFrom.value = null;
            c.fetchInvontaire();
          },
        ),
        AppDateChip(
          label: 'Au',
          value: c.dateTo.value,
          onTap: () => _pickDate(context, false),
          onClear: () {
            c.dateTo.value = null;
            c.fetchInvontaire();
          },
        ),
        if (c.hasActiveFilters && !c.showDeleted.value)
          TextButton.icon(
            onPressed: c.resetFilters,
            icon: const Icon(Icons.filter_alt_off_outlined, size: 16),
            label: const Text('Réinitialiser'),
            style: TextButton.styleFrom(foregroundColor: AppColor.danger),
          ),
      ],
    );
  }

  Widget _table(BuildContext context, List<Invontaire> rows, Map<String, double> stock) {
    final sel = controller.selected;
    const key = InvontaireController.keyOf;
    final all = rows.isNotEmpty && rows.every((x) => sel.contains(key(x)));
    final some = rows.any((x) => sel.contains(key(x)));
    final selCount = controller.selectedItems.length;
    return AppDataTable(
      columns: _columns,
      sort: _sort,
      rowCount: rows.length,
      loading: controller.isLoading.value,
      empty: const AppEmptyState(
        icon: Icons.fact_check_outlined,
        title: 'Aucun comptage trouvé',
        message: 'Modifiez les filtres ou actualisez la liste.',
      ),
      leadingHeader: Checkbox(
        tristate: true,
        value: all ? true : (some ? null : false),
        onChanged: (_) => all ? sel.removeAll(rows.map(key)) : sel.addAll(rows.map(key)),
      ),
      leadingCell: (i) => Checkbox(
        value: sel.contains(key(rows[i])),
        onChanged: (v) => v == true ? sel.add(key(rows[i])) : sel.remove(key(rows[i])),
      ),
      isRowSelected: (i) => sel.contains(key(rows[i])),
      footer: Row(
        children: [
          Text('${fmtNum(rows.length)} lignes${selCount > 0 ? ' · ${fmtNum(selCount)} sélectionnée(s)' : ''}', style: AppText.muted),
          const Spacer(),
          if (selCount > 0)
            TextButton(onPressed: sel.clear, child: Text('Désélectionner ($selCount)')),
        ],
      ),
      cellsBuilder: (context, i) {
        final it = rows[i];
        final s = stock[it.invPrdNo];
        final diff = s == null ? null : (it.invQte ?? 0) - s;
        return [
          AppCodeChip(it.invPrdNo ?? '—'),
          Text(cleanDesignation(it.invPrdNom), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.bodyStrong),
          Text(s == null ? '—' : formatQte(s), style: AppText.number.copyWith(color: s == null ? AppColor.textMuted : null)),
          AppQuantityPill(value: it.invQte, tone: AppTone.primary),
          _ecartBadge(diff),
          Text(it.invLempNom ?? '—', overflow: TextOverflow.ellipsis, style: AppText.body),
          AppStatusBadge(label: it.invPntgNom ?? '—', tone: it.invPntgNo == 2 ? AppTone.info : AppTone.neutral, dot: true),
          Text(it.invUsrNom ?? '—', overflow: TextOverflow.ellipsis, style: AppText.body),
          Text(formatDateTime(it.invDate), style: AppText.muted.copyWith(fontFeatures: AppText.tabular)),
          _rowActions(it, s),
        ];
      },
    );
  }

  Widget _rowActions(Invontaire it, double? stock) {
    final busy = controller.busyInvNo.value != null;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        AppRowAction(icon: Icons.visibility_outlined, tooltip: 'Détails', onPressed: () => _details(it, stock)),
        AppRowAction(
          icon: Icons.delete_outline_rounded,
          tooltip: 'Supprimer la ligne',
          color: AppColor.danger,
          onPressed: busy ? null : () => _delete(it),
        ),
      ],
    );
  }

  Widget _deletedTable() {
    final c = controller;
    final rows = _deletedSort.apply(c.deletedLines);
    final busy = c.busyInvNo.value != null;
    return AppDataTable(
      columns: _deletedColumns,
      sort: _deletedSort,
      rowCount: rows.length,
      loading: c.isLoadingDeleted.value,
      empty: const AppEmptyState(
        icon: Icons.delete_sweep_outlined,
        title: 'Aucune ligne supprimée',
        message: 'Les lignes supprimées par un administrateur apparaissent ici et peuvent être restaurées.',
      ),
      footer: Row(
        children: [
          Text('${fmtNum(rows.length)} ligne(s) supprimée(s)', style: AppText.muted),
          const Spacer(),
          TextButton.icon(
            onPressed: c.fetchDeletedLines,
            icon: const Icon(Icons.refresh_rounded, size: 16),
            label: const Text('Actualiser'),
          ),
        ],
      ),
      cellsBuilder: (context, i) {
        final it = rows[i];
        return [
          AppCodeChip(it.invPrdNo ?? '—'),
          Text(cleanDesignation(it.invPrdNom), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.bodyStrong),
          AppQuantityPill(value: it.invQte, tone: AppTone.neutral),
          Text(it.invExp ?? '—', overflow: TextOverflow.ellipsis, style: AppText.code),
          Text(it.invLempNom ?? '—', overflow: TextOverflow.ellipsis, style: AppText.body),
          AppStatusBadge(label: it.invPntgNom ?? '—', tone: AppTone.neutral, dot: true),
          Text(it.invUsrNom ?? '—', overflow: TextOverflow.ellipsis, style: AppText.body),
          Text(formatDateTime(it.invDeletedAt), style: AppText.muted.copyWith(fontFeatures: AppText.tabular)),
          Text(it.invDeletedByNom ?? '—', overflow: TextOverflow.ellipsis, style: AppText.body),
          AppRowAction(
            icon: Icons.restore_rounded,
            tooltip: 'Restaurer la ligne',
            color: AppColor.success,
            onPressed: busy ? null : () => _restore(it),
          ),
        ];
      },
    );
  }

  Future<void> _delete(Invontaire it) async {
    final ok = await AppDialog.confirmDelete(
      title: 'Supprimer la ligne',
      message: '${it.invPrdNo ?? ''} · ${cleanDesignation(it.invPrdNom)}\n'
          'Quantité ${it.invExp ?? '—'} = ${formatQte(it.invQte ?? 0)} · Agent ${it.invUsrNom ?? '—'} · ${it.invLempNom ?? '—'}\n\n'
          'La ligne disparaît des listes et du téléphone de l\'agent. '
          'Vous pourrez la restaurer depuis « Lignes supprimées ».',
    );
    if (ok) await controller.deleteLine(it);
  }

  Future<void> _restore(Invontaire it) => controller.restoreLine(it);

  static Widget _ecartBadge(double? diff) {
    if (diff == null) return const AppStatusBadge(label: '—');
    if (diff == 0) return const AppStatusBadge(label: '0', tone: AppTone.success, icon: Icons.check_rounded);
    return AppStatusBadge(
      label: '${diff > 0 ? '+' : ''}${formatQte(diff)}',
      tone: diff > 0 ? AppTone.warning : AppTone.danger,
    );
  }

  void _details(Invontaire it, double? stock) {
    Widget row(String k, Widget v) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            children: [
              SizedBox(width: 130, child: Text(k, style: AppText.muted)),
              Expanded(child: Align(alignment: Alignment.centerLeft, child: v)),
            ],
          ),
        );
    Get.dialog(AppDialog(
      title: cleanDesignation(it.invPrdNom),
      subtitle: '# ${it.invPrdNo ?? ''}',
      icon: Icons.fact_check_outlined,
      actions: [OutlinedButton(onPressed: Get.back, child: const Text('Fermer'))],
      child: Column(
        children: [
          row('Qté Stock', AppQuantityPill(value: stock, tone: AppTone.info)),
          row('Qté Inventaire', AppQuantityPill(value: it.invQte, tone: AppTone.primary)),
          row('Expression', Text(it.invExp ?? '—', style: AppText.code)),
          row('Emplacement', Text(it.invLempNom ?? '—', style: AppText.body)),
          row('Pointage', Text(it.invPntgNom ?? '—', style: AppText.body)),
          row('Agent', Text(it.invUsrNom ?? '—', style: AppText.body)),
          row('Date', Text(formatDateTime(it.invDate), style: AppText.body)),
          if (it.invCorrected)
            row('Correction', const AppStatusBadge(label: 'Corrigée par un administrateur', tone: AppTone.info)),
        ],
      ),
    ));
  }

  Future<void> _export(BuildContext context) {
    final c = controller;
    String part(String? v) => v == null ? '' : '_$v';
    final name = 'inventaire'
        '${part(c.userController.users.firstWhereOrNull((x) => x.usrNo == c.selectedUsrNo.value)?.usrNom)}'
        '${part(c.lemplacementController.lemplacements.firstWhereOrNull((x) => x.lempNo == c.selectedLempNo.value)?.lempNom)}'
        '${part(c.pointageController.pointages.firstWhereOrNull((x) => x.pntgNo == c.selectedPntgNo.value)?.pntgNom)}'
        '_${DateTime.now().millisecondsSinceEpoch}.xlsx';
    return runExcelExport(
      context,
      defaultFileName: Get.find<SettingsController>().exportFileName(ExportType.inventaire, name),
      export: (path) => c.exportFilteredToExcel(savePath: path, items: c.selectedItems),
    );
  }

  Future<void> _pickDate(BuildContext context, bool isStart) async {
    final c = controller;
    final picked = await showDatePicker(
      context: context,
      initialDate: (isStart ? c.dateFrom.value : c.dateTo.value) ?? DateTime.now(),
      firstDate: isStart ? DateTime(2020) : c.dateFrom.value ?? DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    if (isStart) {
      c.dateFrom.value = picked;
    } else {
      c.dateTo.value = picked;
    }
    c.fetchInvontaire();
  }
}
