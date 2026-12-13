import 'package:invontaire_win/model/product.dart' show fmtNum;
import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:invontaire_win/class/table_sort.dart';
import 'package:invontaire_win/constant/color.dart';
import 'package:invontaire_win/constant/theme.dart';
import 'package:invontaire_win/controllers/settings_controller.dart';
import 'package:invontaire_win/controllers/upload_controller.dart';
import 'package:invontaire_win/model/productimport.dart';
import 'package:invontaire_win/widgets/widgets.dart';

class Upload extends StatefulWidget {
  const Upload({super.key});

  @override
  State<Upload> createState() => _UploadState();
}

class _UploadState extends State<Upload> {
  final controller = Get.find<UploadController>();
  bool _dragging = false;
  String _filter = 'all';

  static const _columns = [
    AppColumn.fixed('ID', 140),
    AppColumn('Désignation', flex: 3, minWidth: 240),
    AppColumn.center('Qté', width: 90),
    AppColumn.fixed('Code-barres', 150),
    AppColumn.center('Statut', width: 130),
    AppColumn('Détails', flex: 2, minWidth: 200),
  ];

  /// Trier: one key per column above.
  static final _sort = TableSort<Reason>([
    (r) => r.prdNo,
    (r) => r.prdNom,
    (r) => r.prdQte,
    (r) => r.prdBarcode,
    (r) => _statuses[r.status]?.$1 ?? r.status,
    (r) => r.reason,
  ]);

  static const _statuses = <String, (String, AppTone, IconData)>{
    'success': ('Créé', AppTone.success, Icons.add_circle_outline_rounded),
    'updated': ('Mis à jour', AppTone.info, Icons.sync_rounded),
    'skipped': ('Ignoré', AppTone.warning, Icons.skip_next_rounded),
    'failed': ('Échec', AppTone.danger, Icons.error_outline_rounded),
  };

  @override
  void dispose() {
    // Leaving the page forgets the file, its preview and the results: the
    // next visit starts empty. An import still running is left to finish.
    if (!controller.isLoading.value) controller.clearAll();
    super.dispose();
  }

  void _setFilter(String f) {
    setState(() => _filter = f);
    controller.filterReasons(f);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColor.canvas,
      body: Column(
        children: [
          AppPageHeader(
            onBack: Get.back,
            icon: Icons.upload_file_rounded,
            title: 'Importer des articles',
            subtitle: const Text('Import CSV : création et mise à jour du catalogue'),
          ),
          Expanded(
            child: AppPageBody(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _dropZone(),
                  Obx(() => controller.csvHeaders.isEmpty
                      ? const SizedBox.shrink()
                      : Padding(padding: const EdgeInsets.only(top: 12), child: _mappingPanel())),
                  Obx(() => controller.warnings.isEmpty
                      ? const SizedBox.shrink()
                      : Container(
                          margin: const EdgeInsets.only(top: 12),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColor.warningSoft,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: AppColor.warning),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.warning_amber_rounded, color: AppColor.warning),
                              const SizedBox(width: 8),
                              Expanded(child: Text(controller.warnings.join('\n'), style: AppText.body)),
                            ],
                          ),
                        )),
                  const SizedBox(height: 12),
                  Obx(() => _kpis(controller.reasons.toList())),
                  const SizedBox(height: 12),
                  Expanded(child: Obx(_results)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _dropZone() {
    return DropTarget(
      onDragDone: (detail) {
        setState(() => _dragging = false);
        if (detail.files.isNotEmpty) {
          controller.handleDroppedFile(detail.files.first.path);
          _setFilter('all');
        }
      },
      onDragEntered: (_) => setState(() => _dragging = true),
      onDragExited: (_) => setState(() => _dragging = false),
      child: Obx(() {
        final hasFile = controller.selectedFilePath.value != null;
        final loading = controller.isLoading.value;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          decoration: BoxDecoration(
            color: _dragging ? AppColor.primarySoft : AppColor.surface,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: _dragging ? AppColor.primary : (hasFile ? AppColor.primary.withValues(alpha: 0.4) : AppColor.borderStrong),
              width: _dragging ? 1.6 : 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(color: AppColor.primarySoft, borderRadius: BorderRadius.circular(10)),
                child: Icon(hasFile ? Icons.description_outlined : Icons.cloud_upload_outlined, color: AppColor.primary),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (hasFile)
                      Row(
                        children: [
                          Flexible(child: Text(controller.selectedFileName.value, style: AppText.bodyStrong, overflow: TextOverflow.ellipsis)),
                          const SizedBox(width: 8),
                          const AppStatusBadge(label: 'Prêt', tone: AppTone.success, icon: Icons.check_rounded),
                        ],
                      )
                    else
                      const Text('Glisser-déposer le fichier CSV ici ou cliquer sur Parcourir', style: AppText.bodyStrong),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Text('Format attendu : ', style: AppText.muted),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                          decoration: BoxDecoration(color: AppColor.neutralSoft, borderRadius: BorderRadius.circular(4)),
                          child: Text(
                            () {
                              final st = Get.find<SettingsController>();
                              final bc = st.barcodeColumn.value;
                              return '${st.codeColumn.value}, ${st.designationColumn.value}, ${st.qteColumn.value}${bc.isEmpty ? '' : ', $bc'}';
                            }(),
                            style: AppText.code,
                          ),
                        ),
                        if (controller.statusMessage.value.isNotEmpty) ...[
                          const SizedBox(width: 12),
                          Flexible(
                            child: Text(
                              controller.statusMessage.value,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.muted.copyWith(fontStyle: FontStyle.italic),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              OutlinedButton.icon(
                onPressed: loading ? null : controller.selectFile,
                icon: const Icon(Icons.folder_open_outlined, size: 17),
                label: Text(hasFile ? 'Changer' : 'Parcourir'),
              ),
              if (hasFile) ...[
                const SizedBox(width: 8),
                Tooltip(
                  message: 'Effacer',
                  child: OutlinedButton(
                    onPressed: loading
                        ? null
                        : () {
                            controller.clearAll();
                            _setFilter('all');
                          },
                    style: OutlinedButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(38, 38)),
                    child: const Icon(Icons.close_rounded, size: 17),
                  ),
                ),
              ],
              const SizedBox(width: 8),
              ElevatedButton.icon(
                onPressed: hasFile && !loading && controller.mappingComplete
                    ? () async {
                        await controller.import();
                        _setFilter('all');
                      }
                    : null,
                icon: loading
                    ? const SizedBox(width: 15, height: 15, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Icon(Icons.play_arrow_rounded, size: 18),
                label: Text(loading ? 'Import en cours...' : "Lancer l'import"),
              ),
            ],
          ),
        );
      }),
    );
  }

  /// Lets the user pick which CSV header feeds Code / Désignation / Quantité,
  /// with a preview of the first rows. Pre-filled from Paramètres.
  Widget _mappingPanel() {
    final headers = controller.csvHeaders.toList();
    Widget field(String label, RxString target, {bool required = true}) {
      final value = target.value.isEmpty ? null : target.value;
      final missing = required && value == null;
      return SizedBox(
        width: 240,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(required ? '$label *' : label, style: AppText.muted),
            const SizedBox(height: 4),
            DropdownButtonFormField<String?>(
              initialValue: value,
              key: ValueKey('$label-$value-${headers.join('|')}'),
              isExpanded: true,
              isDense: true,
              decoration: InputDecoration(
                enabledBorder: missing
                    ? OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: const BorderSide(color: AppColor.danger),
                      )
                    : null,
              ),
              hint: const Text('Choisir une colonne', style: AppText.muted),
              items: [
                if (!required) const DropdownMenuItem<String?>(value: null, child: Text('— Aucune —')),
                for (final h in headers) DropdownMenuItem<String?>(value: h, child: Text(h, overflow: TextOverflow.ellipsis)),
              ],
              onChanged: (v) => target.value = v ?? '',
            ),
          ],
        ),
      );
    }

    final preview = controller.csvPreview.toList();
    final idx = {
      'Code': headers.indexOf(controller.codeColumn.value),
      'Désignation': headers.indexOf(controller.designationColumn.value),
      'Quantité': headers.indexOf(controller.qteColumn.value),
      'Code-barres': headers.indexOf(controller.barcodeColumn.value),
    };

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColor.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColor.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.view_column_outlined, size: 18),
              const SizedBox(width: 8),
              const Text('Colonnes du fichier CSV', style: AppText.bodyStrong),
              const SizedBox(width: 8),
              Text('${fmtNum(headers.length)} colonnes détectées', style: AppText.muted),
              const Spacer(),
              TextButton(onPressed: controller.applyDefaultMapping, child: const Text('Valeurs des paramètres')),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: controller.saveMappingAsDefault,
                icon: const Icon(Icons.save_outlined, size: 16),
                label: const Text('Enregistrer par défaut'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 16,
            runSpacing: 12,
            children: [
              field('Code (prd_no)', controller.codeColumn),
              field('Désignation (prd_nom)', controller.designationColumn),
              field('Quantité (prd_qte)', controller.qteColumn, required: false),
              // Existing barcode of the product (barcode clients): the
              // phones scan it to find the product.
              field('Code-barres (prd_barcode)', controller.barcodeColumn, required: false),
            ],
          ),
          if (Get.find<SettingsController>().barcodeMode && controller.barcodeColumn.value.isEmpty) ...[
            const SizedBox(height: 8),
            const Text(
              'Client en mode code-barres : choisissez la colonne Code-barres pour que les téléphones retrouvent les articles au scan.',
              style: TextStyle(color: AppColor.warning, fontSize: 12.5),
            ),
          ],
          if (preview.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              decoration: BoxDecoration(
                border: Border.all(color: AppColor.border),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Table(
                columnWidths: const {0: FixedColumnWidth(160), 1: FlexColumnWidth(), 2: FixedColumnWidth(100), 3: FixedColumnWidth(170)},
                children: [
                  TableRow(
                    decoration: const BoxDecoration(color: AppColor.primarySoft),
                    children: [
                      for (final k in idx.keys)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          child: Text(k, style: AppText.tableHeader.copyWith(color: AppColor.primaryDark)),
                        ),
                    ],
                  ),
                  for (final r in preview)
                    TableRow(
                      decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppColor.border))),
                      children: [
                        for (final i in idx.values)
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            child: Text(
                              i < 0 || i >= r.length ? '—' : r[i],
                              overflow: TextOverflow.ellipsis,
                              style: i < 0 ? AppText.muted : AppText.code,
                            ),
                          ),
                      ],
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _kpis(List<Reason> reasons) {
    int count(String s) => reasons.where((r) => r.status == s).length;
    return AppKpiStrip(
      minCardWidth: 170,
      children: [
        AppKpiCard(
          icon: Icons.list_alt_rounded,
          label: 'Total',
          value: fmtNum(reasons.length),
          selected: _filter == 'all' && reasons.isNotEmpty,
          onTap: reasons.isEmpty ? null : () => _setFilter('all'),
        ),
        for (final e in _statuses.entries)
          AppKpiCard(
            icon: e.value.$3,
            tone: e.value.$2,
            label: switch (e.key) {
              'success' => 'Créés',
              'updated' => 'Mis à jour',
              'skipped' => 'Ignorés',
              _ => 'Échecs',
            },
            value: fmtNum(count(e.key)),
            selected: _filter == e.key,
            onTap: reasons.isEmpty ? null : () => _setFilter(_filter == e.key ? 'all' : e.key),
          ),
      ],
    );
  }

  Widget _results() {
    final rows = _sort.apply(controller.filteredReasons);
    return AppDataTable(
      columns: _columns,
      sort: _sort,
      rowCount: rows.length,
      loading: controller.isLoading.value,
      empty: AppEmptyState(
        icon: Icons.table_chart_outlined,
        title: controller.reasons.isEmpty ? 'Aucun résultat pour le moment' : 'Aucune ligne pour ce filtre',
        message: controller.reasons.isEmpty ? "Sélectionnez un fichier CSV puis lancez l'import." : null,
      ),
      footer: Text(
        controller.reasons.isEmpty ? 'En attente d’import' : '${fmtNum(rows.length)} / ${fmtNum(controller.reasons.length)} lignes',
        style: AppText.muted,
      ),
      cellsBuilder: (context, i) {
        final r = rows[i];
        final st = _statuses[r.status];
        return [
          AppCodeChip(r.prdNo ?? '—'),
          Text(cleanDesignation(r.prdNom), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.bodyStrong),
          AppQuantityPill(value: r.prdQte),
          (r.prdBarcode ?? '').isEmpty ? const Text('—', style: AppText.muted) : AppCodeChip(r.prdBarcode!),
          AppStatusBadge(label: st?.$1 ?? (r.status ?? '—'), tone: st?.$2 ?? AppTone.neutral, icon: st?.$3),
          Tooltip(
            message: r.reason ?? '',
            child: Text(r.reason ?? '—', maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.muted),
          ),
        ];
      },
    );
  }
}
