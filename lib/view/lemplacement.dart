import 'package:invontaire_win/model/product.dart' show fmtNum;
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:invontaire_win/class/table_sort.dart';
import 'package:invontaire_win/constant/color.dart';
import 'package:invontaire_win/constant/theme.dart';
import 'package:invontaire_win/controllers/lemplacement_controller.dart';
import 'package:invontaire_win/controllers/user_controller.dart';
import 'package:invontaire_win/model/lemplacement.dart';
import 'package:invontaire_win/widgets/widgets.dart';

class LemplacementPage extends StatelessWidget {
  LemplacementPage({super.key});

  LemplacementController get controller => Get.find<LemplacementController>();
  UserController get userController => Get.find<UserController>();

  final TextEditingController _search = TextEditingController();

  static const _columns = [
    AppColumn.fixed('N°', 90),
    AppColumn('Emplacement', flex: 3, minWidth: 220),
    AppColumn.center('Agents affectés', width: 140),
    AppColumn.center('Actions', width: 110),
  ];

  /// Trier: one key per column above (null = not sortable).
  static final _sort = TableSort<Lemplacement>([
    (l) => l.lempNo,
    (l) => l.lempNom,
    (l) => Get.find<UserController>().users.where((u) => u.usrLemp == l.lempNo).length,
    null,
  ]);

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Obx(() => AppPageHeader(
              icon: Icons.place_outlined,
              title: 'Emplacements',
              subtitle: Text('${fmtNum(controller.lemplacements.length)} emplacements configurés'),
              searchController: _search,
              searchHint: 'Rechercher un emplacement...',
              onSearchChanged: (v) => controller.searchQuery.value = v,
              onRefresh: () => controller.fetchLemplacements(forceRefresh: true),
              refreshing: controller.isLoading.value,
              actions: [
                ElevatedButton.icon(
                  onPressed: () => _openForm(null),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Nouvel emplacement'),
                ),
              ],
            )),
        Expanded(
          child: AppPageBody(
            child: Obx(() {
              final items = _sort.apply(controller.filteredLemplacements);
              final users = userController.users;
              return AppDataTable(
                columns: _columns,
                sort: _sort,
                rowCount: items.length,
                loading: controller.isLoading.value || controller.isLoadingModification.value,
                empty: AppEmptyState(
                  icon: Icons.place_outlined,
                  title: controller.lemplacements.isEmpty ? 'Aucun emplacement' : 'Aucun résultat',
                  action: controller.lemplacements.isEmpty
                      ? ElevatedButton.icon(
                          onPressed: () => _openForm(null),
                          icon: const Icon(Icons.add_rounded, size: 18),
                          label: const Text('Nouvel emplacement'),
                        )
                      : null,
                ),
                footer: Text('${fmtNum(items.length)} emplacements', style: AppText.muted),
                onRowTap: (i) => _openForm(items[i]),
                cellsBuilder: (context, i) {
                  final l = items[i];
                  final n = users.where((u) => u.usrLemp == l.lempNo).length;
                  return [
                    AppCodeChip('${l.lempNo ?? '—'}'),
                    Row(
                      children: [
                        const Icon(Icons.place_outlined, size: 16, color: AppColor.primary),
                        const SizedBox(width: 8),
                        Expanded(child: Text(l.lempNom, overflow: TextOverflow.ellipsis, style: AppText.bodyStrong)),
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
                        AppRowAction(icon: Icons.edit_outlined, tooltip: 'Modifier', onPressed: () => _openForm(l)),
                        AppRowAction(
                          icon: Icons.delete_outline_rounded,
                          tooltip: 'Supprimer',
                          color: AppColor.danger,
                          onPressed: () => _confirmDelete(l),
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

  void _openForm(Lemplacement? item) {
    if (item != null) {
      controller.editLemplacement(item);
    } else {
      controller.clearForm();
    }
    Future<void> submit() async {
      final hadName = controller.lemplacementNameController.text.trim().isNotEmpty;
      if (item != null) {
        await controller.updateLemplacement(item.lempNo!);
      } else {
        await controller.createLemplacement();
      }
      // The controller clears the field on success.
      if (hadName && controller.lemplacementNameController.text.isEmpty && (Get.isDialogOpen ?? false)) Get.back();
    }

    Get.dialog(
      AppDialog(
        title: item == null ? 'Nouvel emplacement' : 'Modifier l’emplacement',
        subtitle: item == null ? null : 'N° ${item.lempNo}',
        icon: Icons.place_outlined,
        actions: [
          OutlinedButton(onPressed: Get.back, child: const Text('Annuler')),
          Obx(() => ElevatedButton(
                onPressed: controller.isLoadingModification.value ? null : submit,
                child: Text(item == null ? 'Créer' : 'Enregistrer'),
              )),
        ],
        child: AppFormField(
          label: "Nom de l'emplacement",
          child: TextField(
            controller: controller.lemplacementNameController,
            autofocus: true,
            decoration: const InputDecoration(
              hintText: 'Ex. Magasin A, Rayon 3...',
              prefixIcon: Icon(Icons.place_outlined, size: 18),
            ),
            onSubmitted: (_) => submit(),
          ),
        ),
      ),
    ).then((_) => controller.clearForm());
  }

  Future<void> _confirmDelete(Lemplacement item) async {
    final ok = await AppDialog.confirmDelete(
      title: 'Supprimer l’emplacement',
      message: 'Voulez-vous supprimer "${item.lempNom}" ?\n\nCette action est irréversible.',
    );
    if (ok) await controller.deleteLemplacement(item.lempNo!);
  }
}
