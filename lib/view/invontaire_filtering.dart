import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:invontaire_win/class/table_sort.dart';
import 'package:invontaire_win/controllers/settings_controller.dart';
import 'package:invontaire_win/constant/color.dart';
import 'package:invontaire_win/constant/theme.dart';
import 'package:invontaire_win/controllers/invontaire_filtering_controller.dart';
import 'package:invontaire_win/controllers/product_controller.dart';
import 'package:invontaire_win/model/invontaire.dart';
import 'package:invontaire_win/model/invontairefiltering.dart';
import 'package:invontaire_win/model/lemplacement.dart';
import 'package:invontaire_win/model/pointage.dart';
import 'package:invontaire_win/model/user.dart';
import 'package:invontaire_win/model/product.dart' show formatQte, fmtNum;
import 'package:invontaire_win/widgets/widgets.dart';

class InvontaireFilteringPage extends StatelessWidget {
  const InvontaireFilteringPage({super.key});

  InvontaireFilteringController get controller => Get.find<InvontaireFilteringController>();
  ProductController get productController => Get.find<ProductController>();

  static const _columns = [
    AppColumn.fixed('Code', 120),
    AppColumn('Désignation', flex: 3, minWidth: 220),
    AppColumn('Emplacement', flex: 1, minWidth: 120),
    AppColumn.numeric('Qté Stock', width: 96),
    AppColumn.numeric('Pointage 1', width: 100),
    AppColumn.numeric('Pointage 2', width: 100),
    AppColumn.center('Écart P2−P1', width: 116),
    AppColumn.center('Statut', width: 128),
    AppColumn.center('', width: 50),
  ];

  /// Trier: one key per column above (null = not sortable).
  static final _sort = TableSort<InvontaireFiltering>([
    (x) => x.invFelPrdNo,
    (x) => x.invFelPrdNom,
    (x) => x.invFelLempNom,
    (x) => Get.find<ProductController>().stockByPrdNo[x.invFelPrdNo],
    (x) => x.invFelP1,
    (x) => x.invFelP2,
    (x) => etatBucket(x) == EtatFilter.nonScanne ? null : x.invFelP2! - x.invFelP1!,
    (x) => etatBucket(x).label,
    null,
  ]);

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Obx(
          () => AppPageHeader(
            icon: Icons.analytics_outlined,
            title: 'État Inventaire',
            subtitle: Text('Comparaison Pointage 1 / Pointage 2 · ${fmtNum(controller.invontaireFilterings.length)} articles'
                '${controller.selected.isEmpty ? '' : ' · ${fmtNum(controller.selectedItems.length)} sélectionnée(s)'}'),
            searchController: controller.searchCtrl,
            onSearchChanged: controller.onSearchChanged,
            searchHint: 'Code ou désignation',
            onRefresh: () => controller.fetchFilteringInvontaire(reset: true),
            refreshing: controller.isLoading.value,
            searchWidth: 240,
          ),
        ),
        Expanded(
          child: Obx(() => AppExcelFabLayer(
            onExport: controller.filteredListFiltering.isEmpty ? null : () => _export(context),
            selectedCount: controller.selectedItems.length,
            child: AppPageBody(
            child: Obx(() {
              // Buckets/counts are precomputed in the controller when the
              // list changes, so rebuilds don't re-scan every row.
              controller.filteredListFiltering.length; // subscribe
              final counts = controller.etatCounts;
              final tab = controller.tab.value;
              final rows = _sort.apply(controller.rowsFor(tab));
              final stock = productController.stockByPrdNo;

              return Column(
                children: [
                  _summary(counts),
                  const SizedBox(height: 12),
                  AppToolbar(
                    children: [
                      AppSegmentedTabs<EtatFilter>(
                        values: EtatFilter.values,
                        selected: tab,
                        label: (f) => f.label,
                        count: (f) => counts[f]!,
                        onChanged: (f) => controller.tab.value = f,
                      ),
                      AppFilterDropdown<Lemplacement>(
                        icon: Icons.place_outlined,
                        label: 'Emplacement',
                        value: controller.lemplacementController.lemplacements.firstWhereOrNull(
                          (e) => e.lempNo == controller.selectedLempNo.value,
                        ),
                        items: controller.lemplacementController.lemplacements,
                        itemLabel: (e) => e.lempNom,
                        onChanged: (v) {
                          controller.selectedLempNo.value = v?.lempNo;
                          controller.fetchFilteringInvontaire(reset: false);
                        },
                      ),
                      AppFilterDropdown<User>(
                        icon: Icons.person_outline_rounded,
                        label: 'Utilisateur',
                        width: 170,
                        value: controller.userController.users.firstWhereOrNull(
                          (e) => e.usrNo == controller.selectedUsrNo.value,
                        ),
                        items: controller.userController.users,
                        itemLabel: (e) => e.usrNom,
                        onChanged: (v) {
                          controller.selectedUsrNo.value = v?.usrNo;
                          controller.fetchFilteringInvontaire();
                        },
                      ),
                      AppFilterDropdown<Pointage>(
                        icon: Icons.checklist_rtl_rounded,
                        label: 'Pointage',
                        width: 170,
                        value: controller.pointageController.pointages.firstWhereOrNull(
                          (e) => e.pntgNo == controller.selectedPntgNo.value,
                        ),
                        items: controller.pointageController.pointages,
                        itemLabel: (e) => e.pntgNom,
                        onChanged: (v) {
                          controller.selectedPntgNo.value = v?.pntgNo;
                          controller.fetchFilteringInvontaire();
                        },
                      ),
                      AppDateChip(
                        label: 'Du',
                        value: controller.dateFrom.value,
                        onTap: () => _pickDate(context, true),
                        onClear: () {
                          controller.dateFrom.value = null;
                          controller.fetchFilteringInvontaire();
                        },
                      ),
                      AppDateChip(
                        label: 'Au',
                        value: controller.dateTo.value,
                        onTap: () => _pickDate(context, false),
                        onClear: () {
                          controller.dateTo.value = null;
                          controller.fetchFilteringInvontaire();
                        },
                      ),
                      if (controller.hasActiveFilters)
                        TextButton.icon(
                          onPressed: controller.resetFilters,
                          icon: const Icon(Icons.filter_alt_off_outlined, size: 16),
                          label: const Text('Réinitialiser'),
                          style: TextButton.styleFrom(foregroundColor: AppColor.danger),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Expanded(child: _table(rows, stock)),
                ],
              );
            }),
          ),
          )),
        ),
      ],
    );
  }

  Widget _summary(Map<EtatFilter, int> counts) {
    AppKpiCard card(EtatFilter f, IconData icon, AppTone tone) => AppKpiCard(
      icon: icon,
      tone: tone,
      label: f.label,
      value: fmtNum(counts[f] ?? 0),
      vivid: true,
      selected: controller.tab.value == f,
      onTap: () => controller.tab.value = controller.tab.value == f ? EtatFilter.tous : f,
    );
    return AppKpiStrip(
      minCardWidth: 170,
      children: [
        card(EtatFilter.tous, Icons.inventory_2_outlined, AppTone.primary),
        card(EtatFilter.conforme, Icons.check_circle_outline_rounded, AppTone.success),
        card(EtatFilter.surstock, Icons.trending_up_rounded, AppTone.warning),
        card(EtatFilter.manquant, Icons.trending_down_rounded, AppTone.danger),
        card(EtatFilter.nonScanne, Icons.help_outline_rounded, AppTone.neutral),
      ],
    );
  }

  Widget _table(List<InvontaireFiltering> rows, Map<String, double> stock) {
    final sel = controller.selected;
    const key = InvontaireFilteringController.keyOf;
    final all = rows.isNotEmpty && rows.every((x) => sel.contains(key(x)));
    final some = rows.any((x) => sel.contains(key(x)));
    final selCount = controller.selectedItems.length;
    return AppDataTable(
      columns: _columns,
      sort: _sort,
      rowCount: rows.length,
      loading: controller.isLoading.value,
      empty: const AppEmptyState(
        icon: Icons.analytics_outlined,
        title: 'Aucun article dans cette vue',
        message: 'Changez d’onglet ou d’emplacement.',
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
          Text('${fmtNum(rows.length)} articles affichés${selCount > 0 ? ' · ${fmtNum(selCount)} sélectionnée(s)' : ''}', style: AppText.muted),
          const Spacer(),
          if (selCount > 0)
            TextButton(onPressed: sel.clear, child: Text('Désélectionner ($selCount)')),
        ],
      ),
      onRowTap: (i) => _details(rows[i], stock[rows[i].invFelPrdNo]),
      cellsBuilder: (context, i) {
        final x = rows[i];
        final b = etatBucket(x);
        final d = b == EtatFilter.nonScanne ? null : x.invFelP2! - x.invFelP1!;
        final s = stock[x.invFelPrdNo];
        return [
          AppCodeChip(x.invFelPrdNo ?? '—'),
          Text(
            cleanDesignation(x.invFelPrdNom),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppText.bodyStrong,
          ),
          Text(_lempLabel(x), overflow: TextOverflow.ellipsis, style: AppText.body),
          Text(
            s == null ? '—' : formatQte(s),
            style: AppText.number.copyWith(color: s == null ? AppColor.textMuted : null),
          ),
          AppQuantityPill(value: x.invFelP1, tone: AppTone.primary, filled: true),
          AppQuantityPill(value: x.invFelP2, tone: AppTone.violet, filled: true),
          d == null
              ? const AppStatusBadge(label: '—')
              : AppStatusBadge(
                  label: d == 0 ? '0' : '${d > 0 ? '+' : ''}${formatQte(d)}',
                  tone: _tone(b),
                  icon: d == 0 ? Icons.check_rounded : (d > 0 ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded),
                  solid: d != 0,
                ),
          AppStatusBadge(label: b.label, tone: _tone(b), dot: true, solid: b != EtatFilter.nonScanne),
          const Icon(Icons.chevron_right_rounded, size: 18, color: AppColor.textMuted),
        ];
      },
    );
  }

  /// "Tous" when the article was counted in several emplacements.
  static String _lempLabel(InvontaireFiltering x) {
    final names = {
      for (final it in [...?x.invFelListInvP1, ...?x.invFelListInvP2])
        if ((it.invLempNom ?? '').isNotEmpty) it.invLempNom!,
    };
    if (names.length > 1) return 'Tous';
    if (names.length == 1) return names.first;
    return x.invFelLempNom ?? '—';
  }

  static AppTone _tone(EtatFilter b) => switch (b) {
    EtatFilter.conforme => AppTone.success,
    EtatFilter.surstock => AppTone.warning,
    EtatFilter.manquant => AppTone.danger,
    _ => AppTone.neutral,
  };

  void _details(InvontaireFiltering x, double? stock) {
    final b = etatBucket(x);
    final tone = _tone(b);
    final d = b == EtatFilter.nonScanne ? null : x.invFelP2! - x.invFelP1!;

    Widget figure(String title, double? value, AppTone t, IconData icon, {String? caption}) => Expanded(
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: t.bg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: t.fg.withValues(alpha: 0.35)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(icon, size: 16, color: t.fg),
                    const SizedBox(width: 8),
                    Text(title, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: t.fg)),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  value == null ? '—' : formatQte(value),
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w600,
                    color: value == null ? AppColor.textMuted : t.fg,
                    fontFeatures: AppText.tabular,
                  ),
                ),
                if (caption != null) Text(caption, style: AppText.muted),
              ],
            ),
          ),
        );

    Widget list(String title, List<Invontaire>? items, AppTone t) => Expanded(
          child: Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              border: Border.all(color: t.fg.withValues(alpha: 0.35)),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  color: t.fg,
                  child: Row(
                    children: [
                      Text(title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.white)),
                      const Spacer(),
                      Text(
                        '${fmtNum(items?.length ?? 0)} comptage(s)',
                        style: TextStyle(fontSize: 12, color: Colors.white.withValues(alpha: 0.85)),
                      ),
                    ],
                  ),
                ),
                if (items == null || items.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(12),
                    child: Text('Non scanné', style: AppText.muted),
                  )
                else
                  for (final it in items)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: const BoxDecoration(
                        border: Border(top: BorderSide(color: AppColor.border)),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(it.invUsrNom ?? '—', style: AppText.bodyStrong),
                                Text('${it.invLempNom ?? '—'} · ${it.invExp ?? ''} · ${formatDateTime(it.invDate)}', style: AppText.muted),
                              ],
                            ),
                          ),
                          AppQuantityPill(value: it.invQte, tone: t, filled: true),
                        ],
                      ),
                    ),
              ],
            ),
          ),
        );

    final ecartText = d == null ? 'Non scanné' : (d == 0 ? 'Conforme' : '${d > 0 ? '+' : ''}${formatQte(d)}');
    final stockGap = (stock != null && x.invFelP2 != null) ? x.invFelP2! - stock : null;

    Get.dialog(
      AppDialog(
        title: cleanDesignation(x.invFelPrdNom),
        subtitle: '${x.invFelPrdNo ?? ''} · ${_lempLabel(x)}',
        icon: Icons.analytics_outlined,
        width: 760,
        actions: [OutlinedButton(onPressed: Get.back, child: const Text('Fermer'))],
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                figure('Qté stock', stock, AppTone.neutral, Icons.inventory_outlined,
                    caption: stockGap == null ? null : 'P2 vs stock : ${stockGap > 0 ? '+' : ''}${formatQte(stockGap)}'),
                const SizedBox(width: 12),
                figure('Pointage 1', x.invFelP1, AppTone.primary, Icons.looks_one_outlined),
                const SizedBox(width: 12),
                figure('Pointage 2', x.invFelP2, AppTone.violet, Icons.looks_two_outlined),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: tone.fg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Icon(
                    d == null
                        ? Icons.help_outline_rounded
                        : d == 0
                            ? Icons.check_circle_outline_rounded
                            : (d > 0 ? Icons.trending_up_rounded : Icons.trending_down_rounded),
                    color: Colors.white,
                    size: 20,
                  ),
                  const SizedBox(width: 12),
                  const Text('Écart P2 − P1', style: TextStyle(fontSize: 14, color: Colors.white)),
                  const Spacer(),
                  Text(
                    ecartText,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                      fontFeatures: AppText.tabular,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(b.label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.white)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                list('Pointage 1', x.invFelListInvP1, AppTone.primary),
                const SizedBox(width: 12),
                list('Pointage 2', x.invFelListInvP2, AppTone.violet),
              ],
            ),
          ],
        ),
      ),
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
    c.fetchFilteringInvontaire();
  }

  Future<void> _export(BuildContext context) {
    final lemp = controller.lemplacementController.lemplacements
        .firstWhereOrNull((x) => x.lempNo == controller.selectedLempNo.value)
        ?.lempNom;
    return runExcelExport(
      context,
      defaultFileName: Get.find<SettingsController>().exportFileName(
        ExportType.etat,
        'etat_inventaire${lemp == null ? '' : '_$lemp'}_${DateTime.now().millisecondsSinceEpoch}.xlsx',
      ),
      export: (path) => controller.exportFilteredToExcel(savePath: path, items: controller.selectedItems),
    );
  }
}
