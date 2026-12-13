import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:invontaire_win/class/table_sort.dart';
import 'package:invontaire_win/constant/color.dart';
import 'package:invontaire_win/constant/theme.dart';
import 'package:invontaire_win/controllers/gestqr_controller.dart';
import 'package:invontaire_win/controllers/product_controller.dart';
import 'package:invontaire_win/model/gestqr.dart';
import 'package:invontaire_win/model/product.dart';
import 'package:invontaire_win/view/upload.dart';
import 'package:invontaire_win/widgets/widgets.dart';
import 'package:qr_flutter/qr_flutter.dart';

class ProductPage extends GetView<ProductController> {
  ProductPage({super.key});

  final RxBool _grid = false.obs;

  static const _columns = [
    AppColumn.fixed('Code (#)', 140),
    AppColumn('Désignation', flex: 4, minWidth: 260),
    AppColumn.fixed('Code-barres', 150),
    AppColumn.center('Qté Stock', width: 110),
    AppColumn.center('QR', width: 70),
    AppColumn.center('Actions', width: 120),
  ];

  /// Server column of each sortable table column (same order as [_columns]).
  static const _sortFields = ['prd_no', 'prd_nom', 'prd_barcode', 'prd_qte', null, null];

  /// Trier: sorted by the server too, so "load more" pages follow the order.
  static final TableSort<Product> _sort = TableSort<Product>(
    [(p) => p.prdNo, (p) => p.prdNom, (p) => p.prdBarcode, (p) => p.prdQte, null, null],
    onChanged: () {
      final col = _sort.column.value;
      Get.find<ProductController>().setSort(col == null ? null : _sortFields[col], _sort.ascending.value);
    },
  );

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Obx(() => AppPageHeader(
              icon: Icons.inventory_2_outlined,
              title: 'Articles',
              subtitle: Text(
                controller.hasSearched.value
                    ? '${fmtNum(controller.filteredProducts.length)} résultats · ${fmtNum(controller.totalProducts.value)} articles au total'
                    : '${fmtNum(controller.products.length)} / ${fmtNum(controller.totalProducts.value)} articles chargés',
              ),
              searchController: controller.productNameController,
              searchHint: 'Recherche par code ou nom...',
              onSearchChanged: (val) async {
                controller.searchQuery.value = val;
                await controller.searchProducts();
              },
              onSearchCleared: controller.clearSearch,
              onRefresh: () {
                controller.productNameController.clear();
                controller.clearSearch();
                controller.fetchProducts();
              },
              refreshing: controller.isLoading.value,
              actions: [
                _viewToggle(),
                ElevatedButton.icon(
                  onPressed: () => Get.to(() => const Upload()),
                  icon: const Icon(Icons.upload_file_rounded, size: 17),
                  label: const Text('Importer CSV'),
                ),
              ],
            )),
        Expanded(
          child: AppPageBody(
            child: Obx(() {
              final items = _sort.apply(controller.filteredProducts);
              if (_grid.value) return _gridView(items);
              return AppDataTable(
                columns: _columns,
                sort: _sort,
                rowCount: items.length,
                rowHeight: 50,
                scrollController: controller.scrollController,
                loading: controller.isLoading.value,
                empty: AppEmptyState(
                  icon: Icons.inventory_2_outlined,
                  title: controller.products.isEmpty ? "Aucun produit pour l'instant" : 'Aucun résultat',
                  message: controller.products.isEmpty ? 'Importez un fichier CSV pour commencer.' : null,
                  action: controller.products.isEmpty
                      ? ElevatedButton.icon(
                          onPressed: () => Get.to(() => const Upload()),
                          icon: const Icon(Icons.upload_file_rounded, size: 17),
                          label: const Text('Importer CSV'),
                        )
                      : null,
                ),
                trailingRow: controller.isLoadingMore.value
                    ? const Padding(
                        padding: EdgeInsets.all(14),
                        child: Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))),
                      )
                    : null,
                footer: _paginationFooter(),
                cellsBuilder: (context, i) {
                  final p = items[i];
                  return [
                    AppCodeChip(p.prdNo),
                    Text(cleanDesignation(p.prdNom), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.bodyStrong),
                    (p.prdBarcode ?? '').isEmpty ? const Text('—', style: AppText.muted) : AppCodeChip(p.prdBarcode!),
                    AppQuantityPill(value: p.prdQte),
                    InkWell(
                      onTap: () => _showQr(p),
                      child: QrImageView(data: _qrData(p), size: 30, padding: EdgeInsets.zero),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AppRowAction(icon: Icons.visibility_outlined, tooltip: 'Détails', onPressed: () => _showQr(p)),
                        AppRowAction(icon: Icons.print_outlined, tooltip: 'Imprimer étiquette', onPressed: () => _print(p)),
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

  Widget _viewToggle() {
    Widget btn(bool grid, IconData icon, String tip) => Tooltip(
          message: tip,
          child: InkWell(
            onTap: () => _grid.value = grid,
            borderRadius: BorderRadius.circular(6),
            child: Container(
              width: 32,
              height: 30,
              decoration: BoxDecoration(
                color: _grid.value == grid ? AppColor.surface : Colors.transparent,
                borderRadius: BorderRadius.circular(6),
                border: _grid.value == grid ? Border.all(color: AppColor.border) : null,
              ),
              child: Icon(icon, size: 17, color: _grid.value == grid ? AppColor.primary : AppColor.slate500),
            ),
          ),
        );
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppColor.neutralSoft,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColor.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          btn(false, Icons.table_rows_outlined, 'Vue tableau'),
          btn(true, Icons.grid_view_rounded, 'Vue grille'),
        ],
      ),
    );
  }

  Widget _paginationFooter() {
    final loaded = controller.products.length;
    final total = controller.totalProducts.value;
    final hasMore = loaded < total;
    return Row(
      children: [
        Text(
          controller.hasSearched.value
              ? '${fmtNum(controller.filteredProducts.length)} résultats de recherche'
              : 'Affichage de $loaded sur $total articles',
          style: AppText.muted.copyWith(fontFeatures: AppText.tabular),
        ),
        const Spacer(),
        if (hasMore && !controller.hasSearched.value)
          OutlinedButton.icon(
            onPressed: controller.isLoadingMore.value ? null : controller.loadMoreProducts,
            icon: const Icon(Icons.expand_more_rounded, size: 17),
            label: Text('Charger ${ProductController.defaultLimit} de plus'),
          ),
      ],
    );
  }

  Widget _gridView(List<Product> items) {
    if (items.isEmpty) {
      return const AppEmptyState(icon: Icons.inventory_2_outlined, title: 'Aucun résultat');
    }
    return Column(
      children: [
        Expanded(
          child: GridView.builder(
            controller: controller.scrollController,
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 360,
              mainAxisExtent: 112,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
            ),
            itemCount: items.length,
            itemBuilder: (context, i) {
              final p = items[i];
              return Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColor.surface,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColor.border),
                ),
                child: Row(
                  children: [
                    QrImageView(data: _qrData(p), size: 64, padding: EdgeInsets.zero),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          AppCodeChip(p.prdNo),
                          const SizedBox(height: 2),
                          Text(cleanDesignation(p.prdNom), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.bodyStrong),
                          const Spacer(),
                          Row(
                            children: [
                              const Text('QTÉ ', style: AppText.sectionLabel),
                              AppQuantityPill(value: p.prdQte),
                              const Spacer(),
                              AppRowAction(icon: Icons.print_outlined, tooltip: 'Imprimer étiquette', onPressed: () => _print(p)),
                              AppRowAction(
                                icon: Icons.delete_outline_rounded,
                                tooltip: 'Supprimer',
                                color: AppColor.danger,
                                onPressed: () => _confirmDelete(p),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: AppColor.surface,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppColor.border),
          ),
          child: _paginationFooter(),
        ),
      ],
    );
  }

  static String _qrData(Product p) => p.prdqr.isNotEmpty ? p.prdqr : p.prdNo;

  void _showQr(Product p) {
    Get.dialog(AppDialog(
      title: cleanDesignation(p.prdNom),
      subtitle: '# ${p.prdNo}',
      icon: Icons.qr_code_2_rounded,
      width: 420,
      actions: [
        OutlinedButton(onPressed: Get.back, child: const Text('Fermer')),
        ElevatedButton.icon(
          onPressed: () => _print(p),
          icon: const Icon(Icons.print_outlined, size: 16),
          label: const Text('Imprimer'),
        ),
      ],
      child: Column(
        children: [
          Center(child: QrImageView(data: _qrData(p), size: 180)),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text('QTÉ STOCK  ', style: AppText.sectionLabel),
              AppQuantityPill(value: p.prdQte),
            ],
          ),
        ],
      ),
    ));
  }

  /// Prints a 50×30 mm label through the existing Étiquettes PDF pipeline.
  void _print(Product p) {
    Get.find<GestqrController>().printSingle(
      Gestqr(gqrPrdNo: p.prdNo, gqrPrdNom: cleanDesignation(p.prdNom)),
    );
  }

  Future<void> _confirmDelete(Product product) async {
    final ok = await AppDialog.confirmDelete(
      title: 'Confirmer la suppression',
      message: 'Voulez-vous supprimer "${cleanDesignation(product.prdNom)}" ?\n\nCette action est irréversible.',
    );
    if (!ok) return;
    await controller.deleteProduct(product.prdNo);
    // Keep the visible list in sync once the product is gone.
    if (!controller.products.any((x) => x.prdNo == product.prdNo)) {
      controller.filteredProducts.removeWhere((x) => x.prdNo == product.prdNo);
    }
  }
}
