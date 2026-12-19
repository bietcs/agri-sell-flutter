import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../models/category_model.dart';
import '../services/api/catalog_api_service.dart';
import '../services/api/admin_api_service.dart';
import 'product_controller.dart';

class CategoryController extends GetxController {
  static CategoryController get to {
    if (Get.isRegistered<CategoryController>()) {
      return Get.find<CategoryController>();
    }
    return Get.put(CategoryController(), permanent: true);
  }

  final CatalogApiService _catalogApi = CatalogApiService();
  final AdminApiService _adminApi = AdminApiService();

  final RxList<CategoryModel> categories = <CategoryModel>[].obs;
  final RxSet<String> populatedCategoryNames = <String>{}.obs;
  final RxBool isLoading = true.obs;
  final RxBool isLoadingPopulated = true.obs;

  Future<void>? _fetchInFlight;
  Future<void>? _populatedInFlight;
  DateTime? _lastPopulatedFetchAt;

  List<CategoryModel> get nonEmptyCategories {
    if (populatedCategoryNames.isEmpty) return const [];
    return categories
        .where((c) => populatedCategoryNames.contains(c.name.trim().toLowerCase()))
        .toList();
  }

  @override
  void onInit() {
    super.onInit();
    fetchCategories();
  }

  Future<void> fetchCategories({bool forceRefresh = false}) {
    if (_fetchInFlight != null) return _fetchInFlight!;
    final future = _performFetchCategories(forceRefresh: forceRefresh).whenComplete(() {
      _fetchInFlight = null;
    });
    _fetchInFlight = future;
    return future;
  }

  Future<void> _performFetchCategories({bool forceRefresh = false}) async {
    if (categories.isEmpty) {
      isLoading.value = true;
    }
    try {
      final fetched = await _catalogApi.getCategories();
      if (fetched.isEmpty) {
        _setFallbackCategories();
      } else {
        categories.assignAll(fetched);
      }
      await refreshPopulatedCategories(forceRefresh: forceRefresh);
    } catch (e) {
      debugPrint("Error fetching categories: $e");
      if (categories.isEmpty) {
        _setFallbackCategories();
      }
    } finally {
      isLoading.value = false;
    }
  }

  /// Determines which categories currently contain at least one product without
  /// firing per-category fan-out requests.
  Future<void> refreshPopulatedCategories({bool forceRefresh = false}) {
    if (!forceRefresh &&
        _lastPopulatedFetchAt != null &&
        populatedCategoryNames.isNotEmpty &&
        DateTime.now().difference(_lastPopulatedFetchAt!) <
            const Duration(minutes: 2)) {
      isLoadingPopulated.value = false;
      return Future.value();
    }
    if (_populatedInFlight != null) return _populatedInFlight!;

    final future = _performRefreshPopulatedCategories().whenComplete(() {
      _populatedInFlight = null;
    });
    _populatedInFlight = future;
    return future;
  }

  Future<void> _performRefreshPopulatedCategories() async {
    isLoadingPopulated.value = true;
    try {
      final Set<String> active = {};

      // Seed immediately from already-loaded ProductController items if available
      if (Get.isRegistered<ProductController>()) {
        try {
          final pc = ProductController.to;
          for (final doc in [...pc.freshProducts, ...pc.latestProducts]) {
            final cat = (doc['category'] ?? '').toString().trim().toLowerCase();
            if (cat.isNotEmpty) active.add(cat);
          }
          if (active.isNotEmpty) {
            populatedCategoryNames.assignAll(active);
          }
        } catch (_) {}
      }

      // Single lightweight scan (skipping ProductModel allocation) to capture all active categories
      final res = await _catalogApi.getProducts(
        page: 1,
        limit: 100,
        parseModels: false,
      );
      final rawList = (res['raw'] as List?) ?? [];

      for (final item in rawList) {
        if (item is Map) {
          final cat = (item['category'] ?? '').toString().trim().toLowerCase();
          if (cat.isNotEmpty) active.add(cat);
        }
      }

      populatedCategoryNames.assignAll(active);
      _lastPopulatedFetchAt = DateTime.now();
    } catch (e) {
      debugPrint("Error refreshing populated categories: $e");
    } finally {
      isLoadingPopulated.value = false;
    }
  }

  void _setFallbackCategories() {
    final List<Map<String, dynamic>> fallback = [
      {'name': 'Vegetables', 'icon': 'eco', 'color': '#4CAF50'},
      {'name': 'Fruits', 'icon': 'apple', 'color': '#F44336'},
      {'name': 'Grains', 'icon': 'grains', 'color': '#8BC34A'},
      {'name': 'Dairy', 'icon': 'dairy', 'color': '#2196F3'},
      {'name': 'Flowers', 'icon': 'flowers', 'color': '#E91E63'},
      {'name': 'Poultry', 'icon': 'poultry', 'color': '#FF9800'},
      {'name': 'Lumber', 'icon': 'lumber', 'color': '#795548'},
      {'name': 'Livestock', 'icon': 'livestock', 'color': '#FF5722'},
      {'name': 'Seaweed', 'icon': 'seaweed', 'color': '#00BCD4'},
      {'name': 'Organic', 'icon': 'organic', 'color': '#FFC107'},
      {'name': 'Spices', 'icon': 'spices', 'color': '#FF5722'},
    ];
    categories.assignAll(
      fallback
          .map((data) => CategoryModel(
                id: data['name']!,
                name: data['name']!,
                icon: data['icon']!,
                color: data['color']!,
              ))
          .toList(),
    );
  }

  Future<bool> addCategory(String name, String icon, String color) async {
    try {
      final success = await _adminApi.createCategory(name, icon, color);
      if (success) {
        await fetchCategories(forceRefresh: true);
      }
      return success;
    } catch (e) {
      debugPrint("Error adding category: $e");
      return false;
    }
  }

  Future<bool> updateCategory(
      String id, String name, String icon, String color) async {
    try {
      final success = await _adminApi.updateCategory(id, name, icon, color);
      if (success) {
        await fetchCategories(forceRefresh: true);
      }
      return success;
    } catch (e) {
      debugPrint("Error updating category: $e");
      return false;
    }
  }

  Future<bool> deleteCategory(String id) async {
    try {
      final success = await _adminApi.deleteCategory(id);
      if (success) {
        await fetchCategories(forceRefresh: true);
      }
      return success;
    } catch (e) {
      debugPrint("Error deleting category: $e");
      return false;
    }
  }
}
