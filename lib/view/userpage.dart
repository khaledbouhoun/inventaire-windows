import 'package:invontaire_win/model/product.dart' show fmtNum;
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:invontaire_win/class/table_sort.dart';
import 'package:invontaire_win/constant/color.dart';
import 'package:invontaire_win/constant/theme.dart';
import 'package:invontaire_win/controllers/user_controller.dart';
import 'package:invontaire_win/functions/app_snackbar.dart';
import 'package:invontaire_win/model/lemplacement.dart';
import 'package:invontaire_win/model/pointage.dart';
import 'package:invontaire_win/model/user.dart';
import 'package:invontaire_win/widgets/widgets.dart';

class UserPage extends StatelessWidget {
  UserPage({super.key});

  UserController get controller => Get.find<UserController>();

  final TextEditingController _search = TextEditingController();
  final RxString _query = ''.obs;

  static const _columns = [
    AppColumn('Utilisateur', flex: 2, minWidth: 200),
    AppColumn.center('Pointage', width: 160),
    AppColumn('Emplacement', flex: 2, minWidth: 160),
    AppColumn.center('Rôle', width: 140),
    AppColumn.center('Statut', width: 110),
    AppColumn.center('Actions', width: 110),
  ];

  /// Trier: one key per column above (null = not sortable).
  static final _sort = TableSort<User>([
    (u) => u.usrNom,
    (u) => Get.find<UserController>().getPointageName(u.usrPntg),
    (u) => Get.find<UserController>().getLemplacementName(u.usrLemp),
    (u) => u.isAdmin ? 'Administrateur' : 'Employé',
    (u) => u.usrPntg != null && u.usrLemp != null ? 'Actif' : 'Incomplet',
    null,
  ]);

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Obx(() => AppPageHeader(
              icon: Icons.group_outlined,
              title: 'Utilisateurs',
              subtitle: Text('${fmtNum(controller.users.length)} agents de comptage'),
              searchController: _search,
              searchHint: 'Rechercher un utilisateur...',
              onSearchChanged: (v) => _query.value = v.trim().toLowerCase(),
              onRefresh: () => controller.fetchUsers(forceRefresh: true),
              refreshing: controller.isLoading.value,
              actions: [
                ElevatedButton.icon(
                  onPressed: () => _openForm(null),
                  icon: const Icon(Icons.person_add_alt_1_outlined, size: 18),
                  label: const Text('Nouvel utilisateur'),
                ),
              ],
            )),
        Expanded(
          child: AppPageBody(
            child: Obx(() {
              final q = _query.value;
              final items = _sort.apply(controller.users.where((u) => q.isEmpty || u.usrNom.toLowerCase().contains(q)));
              // Touch the lists used for name lookups so the table refreshes when they load.
              controller.lemplacementController.lemplacements.length;
              controller.pointageController.pointages.length;
              return AppDataTable(
                columns: _columns,
                sort: _sort,
                rowCount: items.length,
                rowHeight: 52,
                loading: controller.isLoading.value || controller.isLoadingModification.value,
                empty: AppEmptyState(
                  icon: Icons.group_outlined,
                  title: controller.users.isEmpty ? 'Aucun utilisateur' : 'Aucun résultat',
                ),
                footer: Text('${fmtNum(items.length)} utilisateurs', style: AppText.muted),
                onRowTap: (i) => _openForm(items[i]),
                cellsBuilder: (context, i) {
                  final u = items[i];
                  final configured = u.usrPntg != null && u.usrLemp != null;
                  return [
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 15,
                          backgroundColor: AppColor.primarySoft,
                          child: Text(
                            u.usrNom.isEmpty ? '?' : u.usrNom[0].toUpperCase(),
                            style: const TextStyle(color: AppColor.primary, fontWeight: FontWeight.w500, fontSize: 13),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(u.usrNom, overflow: TextOverflow.ellipsis, style: AppText.bodyStrong),
                              Text('ID ${u.usrNo ?? '—'}', style: AppText.muted.copyWith(fontSize: 11, fontFeatures: AppText.tabular)),
                            ],
                          ),
                        ),
                      ],
                    ),
                    AppStatusBadge(
                      label: controller.getPointageName(u.usrPntg),
                      tone: u.usrPntg == null ? AppTone.neutral : (u.usrPntg == 2 ? AppTone.info : AppTone.primary),
                      icon: Icons.checklist_rtl_rounded,
                    ),
                    Row(
                      children: [
                        const Icon(Icons.place_outlined, size: 15, color: AppColor.textMuted),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(controller.getLemplacementName(u.usrLemp), overflow: TextOverflow.ellipsis, style: AppText.body),
                        ),
                      ],
                    ),
                    AppStatusBadge(
                      label: u.isAdmin ? 'Administrateur' : 'Employé',
                      tone: u.isAdmin ? AppTone.violet : AppTone.neutral,
                      icon: u.isAdmin ? Icons.admin_panel_settings_outlined : Icons.person_outline_rounded,
                    ),
                    AppStatusBadge(
                      label: configured ? 'Actif' : 'Incomplet',
                      tone: configured ? AppTone.success : AppTone.warning,
                      dot: true,
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AppRowAction(icon: Icons.edit_outlined, tooltip: 'Modifier', onPressed: () => _openForm(u)),
                        AppRowAction(
                          icon: Icons.delete_outline_rounded,
                          tooltip: 'Supprimer',
                          color: AppColor.danger,
                          onPressed: () => _confirmDelete(u),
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

  void _openForm(User? user) {
    if (user != null) {
      controller.fillForm(user);
    } else {
      controller.clearForm();
    }
    final obscure = true.obs;

    Future<void> submit() async {
      if (controller.nameController.text.trim().isEmpty ||
          controller.selectedPointage.value == null ||
          controller.selectedLemplacement.value == null) {
        showAppSnackbar('Erreur', 'Nom, pointage et emplacement sont obligatoires.');
        return;
      }
      if (user != null) {
        await controller.updateUser(user.usrNo!);
      } else {
        await controller.createUser();
      }
      // The controller clears the form on success.
      if (controller.nameController.text.isEmpty && (Get.isDialogOpen ?? false)) Get.back();
    }

    Get.dialog(
      AppDialog(
        title: user == null ? 'Nouvel utilisateur' : "Modifier l'utilisateur",
        subtitle: user == null ? null : 'ID ${user.usrNo}',
        icon: user == null ? Icons.person_add_alt_1_outlined : Icons.manage_accounts_outlined,
        width: 480,
        actions: [
          OutlinedButton(onPressed: Get.back, child: const Text('Annuler')),
          Obx(() => ElevatedButton(
                onPressed: controller.isLoadingModification.value ? null : submit,
                child: controller.isLoadingModification.value
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : Text(user == null ? 'Créer' : 'Enregistrer'),
              )),
        ],
        child: Column(
          children: [
            AppFormField(
              label: "Nom d'utilisateur",
              child: TextField(
                controller: controller.nameController,
                autofocus: true,
                decoration: const InputDecoration(prefixIcon: Icon(Icons.person_outline_rounded, size: 18)),
              ),
            ),
            AppFormField(
              label: user == null ? 'Mot de passe' : 'Mot de passe (laisser vide pour ne pas changer)',
              child: Obx(() => TextField(
                    controller: controller.passwordController,
                    obscureText: obscure.value,
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.lock_outline_rounded, size: 18),
                      suffixIcon: IconButton(
                        icon: Icon(obscure.value ? Icons.visibility_outlined : Icons.visibility_off_outlined, size: 18),
                        onPressed: obscure.toggle,
                      ),
                    ),
                  )),
            ),
            AppFormField(
              label: 'Rôle',
              child: Obx(() => DropdownButtonFormField<String>(
                    initialValue: controller.selectedRole.value,
                    isExpanded: true,
                    decoration: const InputDecoration(prefixIcon: Icon(Icons.admin_panel_settings_outlined, size: 18)),
                    items: const [
                      DropdownMenuItem(value: 'employee', child: Text('Employé (application mobile)')),
                      DropdownMenuItem(value: 'admin', child: Text('Administrateur (application Windows)')),
                    ],
                    onChanged: (v) => controller.selectedRole.value = v ?? 'employee',
                  )),
            ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: AppFormField(
                    label: 'Pointage',
                    child: Obx(() => DropdownButtonFormField<Pointage>(
                          initialValue: controller.selectedPointage.value,
                          isExpanded: true,
                          decoration: const InputDecoration(prefixIcon: Icon(Icons.checklist_rtl_rounded, size: 18)),
                          hint: const Text('Choisir'),
                          items: [
                            for (final p in controller.pointageController.pointages)
                              DropdownMenuItem(value: p, child: Text(p.pntgNom, overflow: TextOverflow.ellipsis)),
                          ],
                          onChanged: (v) => controller.selectedPointage.value = v,
                        )),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: AppFormField(
                    label: 'Emplacement',
                    child: Obx(() => DropdownButtonFormField<Lemplacement>(
                          initialValue: controller.selectedLemplacement.value,
                          isExpanded: true,
                          decoration: const InputDecoration(prefixIcon: Icon(Icons.place_outlined, size: 18)),
                          hint: const Text('Choisir'),
                          items: [
                            for (final l in controller.lemplacementController.lemplacements)
                              DropdownMenuItem(value: l, child: Text(l.lempNom, overflow: TextOverflow.ellipsis)),
                          ],
                          onChanged: (v) => controller.selectedLemplacement.value = v,
                        )),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ).then((_) => controller.clearForm());
  }

  Future<void> _confirmDelete(User user) async {
    final ok = await AppDialog.confirmDelete(
      title: "Supprimer l'utilisateur",
      message: 'Voulez-vous supprimer "${user.usrNom}" ?\n\nCette action est irréversible.',
    );
    if (ok) await controller.deleteUser(user.usrNo!);
  }
}
