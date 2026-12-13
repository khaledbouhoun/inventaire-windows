import 'package:invontaire_win/model/product.dart' show fmtNum;
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:invontaire_win/class/table_sort.dart';
import 'package:invontaire_win/constant/color.dart';
import 'package:invontaire_win/constant/theme.dart';
import 'package:invontaire_win/controllers/pointage_controller.dart';
import 'package:invontaire_win/controllers/user_controller.dart';
import 'package:invontaire_win/model/pointage.dart';
import 'package:invontaire_win/widgets/widgets.dart';

class PointagePage extends StatelessWidget {
  PointagePage({super.key});

  PointageController get controller => Get.find<PointageController>();
  UserController get userController => Get.find<UserController>();

  final TextEditingController _search = TextEditingController();

  static const _columns = [
    AppColumn.fixed('N°', 90),
    AppColumn('Pointage', flex: 3, minWidth: 220),
    AppColumn.center('Agents affectés', width: 140),
    AppColumn.center('Actions', width: 110),
  ];

  /// Trier: one key per column above (null = not sortable).
  static final _sort = TableSort<Pointage>([
    (p) => p.pntgNo,
    (p) => p.pntgNom,
    (p) => Get.find<UserController>().users.where((u) => u.usrPntg == p.pntgNo).length,
    null,
  ]);

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Obx(() => AppPageHeader(
              icon: Icons.checklist_rtl_rounded,
              title: 'Pointages',
              subtitle: Text('${fmtNum(controller.pointages.length)} campagnes de comptage'),
              searchController: _search,
              searchHint: 'Rechercher un pointage...',
              onSearchChanged: (v) => controller.searchQuery.value = v,
              onRefresh: () => controller.fetchPointages(forceRefresh: true),
              refreshing: controller.isLoading.value,
              actions: [
                ElevatedButton.icon(
                  onPressed: () => _openForm(null),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Nouveau pointage'),
                ),
              ],
            )),
        Expanded(
          child: AppPageBody(
            child: Obx(() {
              final items = _sort.apply(controller.filteredPointages);
              final users = userController.users;
              return AppDataTable(
                columns: _columns,
                sort: _sort,
                rowCount: items.length,
                loading: controller.isLoading.value || controller.isLoadingModification.value,
                empty: AppEmptyState(
                  icon: Icons.checklist_rtl_rounded,
                  title: controller.pointages.isEmpty ? 'Aucun pointage' : 'Aucun résultat',
                  action: controller.pointages.isEmpty
                      ? ElevatedButton.icon(
                          onPressed: () => _openForm(null),
                          icon: const Icon(Icons.add_rounded, size: 18),
                          label: const Text('Nouveau pointage'),
                        )
                      : null,
                ),
                footer: Text('${fmtNum(items.length)} pointages', style: AppText.muted),
                onRowTap: (i) => _openForm(items[i]),
                cellsBuilder: (context, i) {
                  final p = items[i];
                  final n = users.where((u) => u.usrPntg == p.pntgNo).length;
                  return [
                    AppCodeChip('${p.pntgNo ?? '—'}'),
                    Row(
                      children: [
                        AppStatusBadge(label: 'P${p.pntgNo ?? ''}', tone: p.pntgNo == 2 ? AppTone.info : AppTone.primary),
                        const SizedBox(width: 10),
                        Expanded(child: Text(p.pntgNom, overflow: TextOverflow.ellipsis, style: AppText.bodyStrong)),
                      ],
                    ),
                    AppStatusBadge(
                      label: '${fmtNum(n)} agent${n > 1 ? 's' : ''}',
                      tone: n > 0 ? AppTone.info : AppTone.neutral,
                      icon: Icons.person_outline_rounded,
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AppRowAction(icon: Icons.edit_outlined, tooltip: 'Modifier', onPressed: () => _openForm(p)),
                        AppRowAction(
                          icon: Icons.delete_outline_rounded,
                          tooltip: 'Supprimer',
                          color: AppColor.danger,
                          onPressed: () => _confirmDelete(p),
                        ),
                      ],
                    ),
                  ];
                },
              );
            }),
          ),
        ),
      ],
    );
  }

  void _openForm(Pointage? item) {
    if (item != null) {
      controller.editPointage(item);
    } else {
      controller.clearForm();
    }
    Future<void> submit() async {
      final hadName = controller.pointageNameController.text.trim().isNotEmpty;
      if (item != null) {
        await controller.updatePointage(item.pntgNo!);
      } else {
        await controller.createPointage();
      }
      // The controller clears the field on success.
      if (hadName && controller.pointageNameController.text.isEmpty && (Get.isDialogOpen ?? false)) Get.back();
    }

    Get.dialog(
      AppDialog(
        title: item == null ? 'Nouveau pointage' : 'Modifier le pointage',
        subtitle: item == null ? null : 'N° ${item.pntgNo}',
        icon: Icons.checklist_rtl_rounded,
        actions: [
          OutlinedButton(onPressed: Get.back, child: const Text('Annuler')),
          Obx(() => ElevatedButton(
                onPressed: controller.isLoadingModification.value ? null : submit,
                child: Text(item == null ? 'Créer' : 'Enregistrer'),
              )),
        ],
        child: AppFormField(
          label: 'Nom du pointage',
          child: TextField(
            controller: controller.pointageNameController,
            autofocus: true,
            decoration: const InputDecoration(
              hintText: 'Ex. Premier comptage',
              prefixIcon: Icon(Icons.checklist_rtl_rounded, size: 18),
            ),
            onSubmitted: (_) => submit(),
          ),
        ),
      ),
    ).then((_) => controller.clearForm());
  }

  Future<void> _confirmDelete(Pointage item) async {
    final ok = await AppDialog.confirmDelete(
      title: 'Supprimer le pointage',
      message: 'Voulez-vous supprimer "${item.pntgNom}" ?\n\nCette action est irréversible.',
    );
    if (ok) await controller.deletePointage(item.pntgNo!);
  }
}
