import 'package:flutter/foundation.dart';
import '../api/catalog_api_service.dart';

class SearchService {
  final CatalogApiService _catalogApi = CatalogApiService();

  /// Performs search on products using the Go backend search API.
  Future<List<Map<String, dynamic>>> searchProducts(String query) async {
    if (query.trim().isEmpty) return [];

    try {
      final res = await _catalogApi.getProducts(query: query.trim(), limit: 50);
      final rawList = (res['raw'] as List?) ?? [];
      return rawList.map((item) => Map<String, dynamic>.from(item as Map)).toList();
    } catch (e) {
      debugPrint("Search error: $e");
      return [];
    }
  }

  /// Get trending categories
  List<Map<String, dynamic>> getTrendingCategories() {
    return [
      {'name': 'Vegetables', 'icon': 'eco'},
      {'name': 'Fruits', 'icon': 'apple'},
      {'name': 'Grains', 'icon': 'grass'},
      {'name': 'Dairy', 'icon': 'water_drop'},
    ];
  }
}
