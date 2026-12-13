import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:invontaire_win/class/table_sort.dart';
import 'package:invontaire_win/constant/color.dart';
import 'package:invontaire_win/constant/theme.dart';
import 'package:invontaire_win/controllers/gestqr_controller.dart';
import 'package:invontaire_win/controllers/settings_controller.dart';
import 'package:invontaire_win/model/gestqr.dart';
import 'package:invontaire_win/model/lemplacement.dart';
import 'package:invontaire_win/model/product.dart' show fmtNum;
import 'package:invontaire_win/model/user.dart';
import 'package:invontaire_win/widgets/widgets.dart';
import 'package:qr_flutter/qr_flutter.dart';

class GestqrPage extends StatelessWidget {
  GestqrPage({super.key});

  GestqrController get controller => Get.find<GestqrController>();

  /// Selected rows (owned by the controller so resetFilters clears them).
  RxSet<String> get _selected => controller.selected;

  /// Row shown in the preview pane.
  final Rxn<Gestqr> _focused = Rxn<Gestqr>();

  static String _key(Gestqr g) => GestqrController.keyOf(g);

  static const _columns = [
    AppColumn.fixed('Code', 120),
    AppColumn('Désignation', flex: 3, minWidth: 200),
    AppColumn('Emplacement', flex: 1, minWidth: 100),
    AppColumn('Agent', flex: 1, minWidth: 90),
    AppColumn.fixed('Date', 130),
  ];

  /// Trier: one key per column above.
  static final _sort = TableSort<Gestqr>([
    (g) => g.gqrPrdNo,
    (g) => g.gqrPrdNom,
    (g) => g.gqrLempNom,
    (g) => g.gqrUsrNom,
    (g) => g.gqrDate,
  ]);

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Obx(
          () => AppPageHeader(
            icon: Icons.qr_code_2_rounded,
            title: 'Étiquettes',
            subtitle: Text(
              '${fmtNum(controller.filteredList.length)} étiquettes · ${fmtNum(_selected.length)} sélectionnée(s)',
            ),
            searchController: controller.searchCtrl,
            searchHint: 'Rechercher produit, ID...',
            onSearchChanged: controller.onSearchChanged,
            onSearchSubmitted: controller.onSearchChanged,
            onRefresh: controller.fetchGestqr,
            refreshing: controller.isLoading.value,
          ),
        ),
        Expanded(
          child: Obx(
            () => AppExcelFabLayer(
              onExport: controller.filteredList.isEmpty ? null : () => _export(context),
              selectedCount: controller.selectedItems.length,
              child: AppPageBody(
                child: Obx(() {
                  final rows = _sort.apply(controller.filteredList);
                  return Column(
                    children: [
                      _toolbar(context),
                      const SizedBox(height: 12),
                      Expanded(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(flex: 6, child: _table(rows)),
                            const SizedBox(width: 16),
                            Expanded(flex: 4, child: _previewPane(rows)),
                          ],
                        ),
                      ),
                    ],
                  );
                }),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _toolbar(BuildContext context) {
    final c = controller;

    return AppToolbar(
      trailing: [
        if (c.hasActiveFilters)
          TextButton.icon(
            onPressed: c.resetFilters,
            icon: const Icon(Icons.filter_alt_off_outlined, size: 16),
            label: const Text('Réinitialiser'),
            style: TextButton.styleFrom(foregroundColor: AppColor.danger),
          ),
      ],
      children: [
        AppFilterDropdown<Lemplacement>(
          icon: Icons.place_outlined,
          label: 'Emplacement',
          value: c.lemplacementController.lemplacements.firstWhereOrNull((e) => e.lempNo == c.selectedLempNo.value),
          items: c.lemplacementController.lemplacements,
          itemLabel: (e) => e.lempNom,
          onChanged: (v) {
            c.selectedLempNo.value = v?.lempNo;
            c.fetchGestqr();
          },
        ),
        AppFilterDropdown<User>(
          icon: Icons.person_outline_rounded,
          label: 'Utilisateur',
          width: 170,
          value: c.userController.users.firstWhereOrNull((e) => e.usrNo == c.selectedUsrNo.value),
          items: c.userController.users,
          itemLabel: (e) => e.usrNom,
          onChanged: (v) {
            c.selectedUsrNo.value = v?.usrNo;
            c.fetchGestqr();
          },
        ),
        AppDateChip(
          label: 'Date début',
          value: c.dateFrom.value,
          onTap: () => _pickDate(context, true),
          onClear: () {
            c.dateFrom.value = null;
            c.fetchGestqr();
          },
        ),
        AppDateChip(
          label: 'Date fin',
          value: c.dateTo.value,
          onTap: () => _pickDate(context, false),
          onClear: () {
            c.dateTo.value = null;
            c.fetchGestqr();
          },
        ),
      ],
    );
  }

  Widget _table(List<Gestqr> rows) {
    final allSelected = rows.isNotEmpty && rows.every((g) => _selected.contains(_key(g)));
    final someSelected = rows.any((g) => _selected.contains(_key(g)));
    return AppDataTable(
      columns: _columns,
      sort: _sort,
      rowCount: rows.length,
      loading: controller.isLoading.value,
      empty: const AppEmptyState(
        icon: Icons.qr_code_2_rounded,
        title: 'Aucune étiquette',
        message: 'Ajustez les filtres puis actualisez.',
      ),
      leadingHeader: Checkbox(
        tristate: true,
        value: allSelected ? true : (someSelected ? null : false),
        onChanged: (_) {
          if (allSelected) {
            _selected.removeAll(rows.map(_key));
          } else {
            _selected.addAll(rows.map(_key));
          }
        },
      ),
      leadingCell: (i) => Checkbox(
        value: _selected.contains(_key(rows[i])),
        onChanged: (v) => v == true ? _selected.add(_key(rows[i])) : _selected.remove(_key(rows[i])),
      ),
      isRowSelected: (i) => _focused.value != null && _key(_focused.value!) == _key(rows[i]),
      onRowTap: (i) => _focused.value = rows[i],
      footer: Row(
        children: [
          Text('${fmtNum(rows.length)} étiquettes', style: AppText.muted),
          const Spacer(),
          if (_selected.isNotEmpty)
            TextButton(onPressed: _selected.clear, child: Text('Désélectionner (${fmtNum(_selected.length)})')),
        ],
      ),
      cellsBuilder: (context, i) {
        final g = rows[i];
        return [
          AppCodeChip(g.gqrPrdNo ?? '—'),
          Text(cleanDesignation(g.gqrPrdNom), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.bodyStrong),
          Text(g.gqrLempNom ?? '—', overflow: TextOverflow.ellipsis, style: AppText.body),
          Text(g.gqrUsrNom ?? '—', overflow: TextOverflow.ellipsis, style: AppText.body),
          Text(formatDateTime(g.gqrDate), style: AppText.muted.copyWith(fontFeatures: AppText.tabular)),
        ];
      },
    );
  }

  Widget _previewPane(List<Gestqr> rows) {
    final selectedItems = rows.where((g) => _selected.contains(_key(g))).toList();
    final preview =
        _focused.value ?? (selectedItems.isNotEmpty ? selectedItems.first : (rows.isNotEmpty ? rows.first : null));

    return Container(
      decoration: BoxDecoration(
        color: AppColor.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColor.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: const BoxDecoration(
              color: AppColor.surfaceMuted,
              border: Border(bottom: BorderSide(color: AppColor.border)),
            ),
            child: const Row(
              children: [
                Icon(Icons.visibility_outlined, size: 16),
                SizedBox(width: 8),
                Text('Aperçu étiquette', style: AppText.tableHeader),
                Spacer(),
                Text('50 × 30 mm', style: AppText.muted),
              ],
            ),
          ),
          Expanded(
            child: preview == null
                ? const AppEmptyState(icon: Icons.qr_code_2_rounded, title: 'Aucune étiquette à prévisualiser')
                : SingleChildScrollView(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      children: [
                        _LabelPreview(item: preview),
                        const SizedBox(height: 16),
                        _infoRow('Code', AppCodeChip(preview.gqrPrdNo ?? '—')),
                        _infoRow('Emplacement', Text(preview.gqrLempNom ?? '—', style: AppText.body)),
                        _infoRow('Agent', Text(preview.gqrUsrNom ?? '—', style: AppText.body)),
                        _infoRow('Date', Text(formatDateTime(preview.gqrDate), style: AppText.body)),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _infoRow(String k, Widget v) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      children: [
        SizedBox(width: 110, child: Text(k, style: AppText.muted)),
        Expanded(
          child: Align(alignment: Alignment.centerLeft, child: v),
        ),
      ],
    ),
  );

  Future<void> _export(BuildContext context) {
    final c = controller;
    final user = c.userController.users.firstWhereOrNull((x) => x.usrNo == c.selectedUsrNo.value)?.usrNom;
    final lemp = c.lemplacementController.lemplacements
        .firstWhereOrNull((x) => x.lempNo == c.selectedLempNo.value)
        ?.lempNom;
    return runExcelExport(
      context,
      defaultFileName: Get.find<SettingsController>().exportFileName(
        ExportType.etiquettes,
        'etiquettes${user == null ? '' : '_$user'}${lemp == null ? '' : '_$lemp'}_${DateTime.now().millisecondsSinceEpoch}.xlsx',
      ),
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
    c.fetchGestqr();
  }
}

/// On-screen replica of the 50×30 mm PDF label layout.
class _LabelPreview extends StatelessWidget {
  final Gestqr item;
  const _LabelPreview({required this.item});

  @override
  Widget build(BuildContext context) {
    Widget box(String t) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(border: Border.all(color: AppColor.slate700)),
        ),
        const SizedBox(width: 4),
        Text(t, style: const TextStyle(fontSize: 11, color: AppColor.slate700)),
      ],
    );
    return AspectRatio(
      aspectRatio: 5 / 3,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: AppColor.borderStrong),
          boxShadow: [
            BoxShadow(color: AppColor.slate900.withValues(alpha: 0.06), blurRadius: 10, offset: const Offset(0, 3)),
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 1,
              child: QrImageView(data: item.gqrPrdNo ?? '', padding: EdgeInsets.zero),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.gqrPrdNom ?? 'Inconnu',
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColor.slate900),
                  ),
                  const SizedBox(height: 4),
                  Text('ID: ${item.gqrPrdNo ?? ''}', style: AppText.code.copyWith(fontSize: 11)),
                  const Spacer(),
                  Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [box('P1'), box('P2')]),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
