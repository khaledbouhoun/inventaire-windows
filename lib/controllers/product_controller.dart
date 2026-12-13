import 'package:invontaire_win/class/delete_refusal.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:invontaire_win/class/crud.dart';
import 'package:invontaire_win/constant/linkapi.dart';
import 'package:invontaire_win/model/product.dart';
import 'package:invontaire_win/functions/app_snackbar.dart';

class ProductController extends GetxController {
  final Crud crud = Get.find<Crud>();

  final RxList<Product> products = <Product>[].obs;
  final RxBool isLoading = RxBool(false);
  final RxBool isLoadingMore = RxBool(false);
  final RxBool isSearching = RxBool(false);
  final RxString searchQuery = ''.obs;
  final RxList<Product> filteredProducts = <Product>[].obs;
  final RxList<Product> searchResults = <Product>[].obs;
  final RxBool hasSearched = RxBool(false);

    final TextEditingController productNameController = TextEditingController();
    final ScrollController scrollController = ScrollController();

    // Listen to scroll events for auto-loading
  

  /// prd_no -> prd_qte lookup, rebuilt only when [products] changes.
  Map<String, double> stockByPrdNo = const {};

  // Pagination variables
  final RxInt totalProducts = RxInt(0);
  final RxInt currentLimit = RxInt(100);
  final RxInt currentOffset = RxInt(0);
  static const int defaultLimit = 100;

  /// Server-side order of the paginated list (Trier): a products column
  /// (prd_no, prd_nom, prd_barcode, prd_qte) or null for the default order.
  String? sortField;
  bool sortAscending = true;

  /// Changes the order and reloads the first page in that order.
  Future<void> setSort(String? field, bool ascending) {
    sortField = field;
    sortAscending = ascending;
    return fetchProducts();
  }

  @override
  void onInit() {
    super.onInit();
    ever<List<Product>>(products, (list) {
      stockByPrdNo = {
        for (final p in list)
          if (p.prdQte != null) p.prdNo: p.prdQte!,
      };
    });
    scrollController.addListener(() {
      if (scrollController.position.pixels >= scrollController.position.maxScrollExtent - 500) {
        loadMoreProducts();
      }
    });
    fetchProducts();
  }

  /// Fetch products from API with pagination
  Future<void> fetchProducts({bool loadMore = false}) async {
    try {
      if (loadMore) {
        isLoadingMore.value = true;
      } else {
        isLoading.value = true;
        currentOffset.value = 0; // Reset offset for fresh fetch
      }

      final sortQuery = sortField == null ? '' : '&sort=$sortField&dir=${sortAscending ? 'asc' : 'desc'}';
      final url = '${AppLink.products}/limit?limit=${currentLimit.value}&offset=${currentOffset.value}$sortQuery';
      final response = await crud.get(url);

      if (response.statusCode == 200) {
        final responseBody = response.body;

        if (responseBody is Map<String, dynamic>) {
          final List<dynamic> jsonList = responseBody['data'] is List ? responseBody['data'] : [];
          final newProducts = jsonList.map((json) => Product.fromJson(json)).toList();

          if (loadMore) {
            products.addAll(newProducts);
            currentOffset.value += currentLimit.value;
          } else {
            products.value = newProducts;
          }

          // Update pagination info
          totalProducts.value = responseBody['total'] ?? 0;
        } else {
          showAppSnackbar('Erreur', 'Format de réponse invalide', snackPosition: SnackPosition.BOTTOM);
        }
      } else {
        showAppSnackbar('Erreur', 'Impossible de charger les produits (${response.statusCode})', snackPosition: SnackPosition.BOTTOM);
      }
    } catch (e) {
      showAppSnackbar('Erreur', 'Erreur lors du chargement: $e', snackPosition: SnackPosition.BOTTOM);
    } finally {
      isLoading.value = false;
      isLoadingMore.value = false;
      filteredProducts.assignAll(products);
    }
  }

  /// Load more products (pagination)
  Future<void> loadMoreProducts() async {
    if (isLoadingMore.value || products.length >= totalProducts.value) {
      return; // Don't load if already loading or all products loaded
    }
    await fetchProducts(loadMore: true);
  }

  /// Search products using backend API
  /// Clears the search box and shows the full product list again.
  void resetFilters() {
    productNameController.clear();
    searchQuery.value = '';
    searchProducts();
  }

  Future<void> searchProducts() async {
    final query = searchQuery.value.trim();

    if (query.isEmpty) {
      // Empty query: clear search and show all products
      hasSearched.value = false;
      searchResults.clear();
      filteredProducts.assignAll(products);
      isSearching.value = false;
      return;
    }

    isSearching.value = true;
    isLoading.value = true;

    try {
      // Try backend search first (common API expects a query param named `q`).
      // If backend format is different, backend may return non-200 and we'll fallback to local filtering.
      final response = await crud.get('${AppLink.searchProducts}/$query');

      if (response.statusCode == 200 && response.body is Map<String, dynamic>) {
        final data = response.body['data'] is List ? response.body['data'] as List : <dynamic>[];
        searchResults.value = data.map((json) => Product.fromJson(json)).toList();
      } else {
        // Fallback to local filtering when backend doesn't return proper results
        searchResults.value = [];
      }
    } catch (e) {
      // On error, fallback to local filtering
      searchResults.value = [];
      showAppSnackbar('Erreur', 'Erreur lors de la recherche (local fallback): $e', snackPosition: SnackPosition.BOTTOM);
    } finally {
      hasSearched.value = true;
      // If searchResults is empty, show an empty list (so UI can show "Aucun résultat").
      print("Search results count: ${searchResults.length}");
      filteredProducts.assignAll(searchResults.isEmpty ? <Product>[] : searchResults);
      print("Filtered products count: ${filteredProducts.length}");
      isSearching.value = false;
      isLoading.value = false;
    }
  }

  void clearSearch() {
    searchQuery.value = '';
    searchResults.clear();
    hasSearched.value = false;
    filteredProducts.assignAll(products);
  }

  /// Delete a product
  Future<void> deleteProduct(String prdNo) async {
    try {
      isLoading.value = true;
      final response = await crud.delete('${AppLink.products}/$prdNo');

      if (response.statusCode == 200 || response.statusCode == 204) {
        products.removeWhere((p) => p.prdNo == prdNo);
        showAppSnackbar('Succès', 'Produit supprimé avec succès', snackPosition: SnackPosition.BOTTOM);
      } else {
        showAppSnackbar('Erreur', deleteRefusalMessage('ce produit', response.statusCode ?? 0, response.body), snackPosition: SnackPosition.BOTTOM);
      }
    } catch (e) {
      showAppSnackbar('Erreur', 'Erreur lors de la suppression: $e', snackPosition: SnackPosition.BOTTOM);
    } finally {
      isLoading.value = false;
    }
  }
}
