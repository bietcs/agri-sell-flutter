import 'package:flutter/foundation.dart';
import '../../core/constants/api_constants.dart';
import '../../models/category_model.dart';
import '../../models/product.dart';
import 'api_client.dart';

class CatalogApiService {
  final ApiClient _client = ApiClient();

  Future<List<CategoryModel>> getCategories() async {
    try {
      final response = await _client.get(ApiConstants.categories);
      if (response.statusCode == 200 && response.data != null) {
        final raw = response.data;
        final list = (raw is Map<String, dynamic> ? raw['data'] : raw) as List?;
        if (list != null) {
          return list.map((item) {
            final map = item as Map<String, dynamic>;
            return CategoryModel(
              id: map['id']?.toString() ?? '',
              name: map['name']?.toString() ?? '',
              icon: map['icon']?.toString() ?? 'grid_view',
              color: map['color']?.toString() ?? '#4CAF50',
            );
          }).toList();
        }
      }
      return [];
    } catch (e) {
      debugPrint("Error fetching categories from API: $e");
      return [];
    }
  }

  Future<Map<String, dynamic>> getProducts({
    int page = 1,
    int limit = 10,
    String? category,
    String? query,
    double? minPrice,
    double? maxPrice,
    String? sortBy,
    bool parseModels = true,
  }) async {
    try {
      final queryParams = <String, dynamic>{
        'page': page,
        'limit': limit,
      };
      if (category != null && category.isNotEmpty) queryParams['category'] = category;
      if (query != null && query.isNotEmpty) queryParams['q'] = query;
      if (minPrice != null) queryParams['minPrice'] = minPrice;
      if (maxPrice != null) queryParams['maxPrice'] = maxPrice;
      if (sortBy != null && sortBy.isNotEmpty) queryParams['sortBy'] = sortBy;

      final response = await _client.get(
        ApiConstants.products,
        queryParameters: queryParams,
      );

      if (response.statusCode == 200 && response.data != null) {
        final body = response.data;
        final data = body is Map<String, dynamic> ? (body['data'] ?? body) : body;
        final productList = ((data['products'] as List?) ?? []).map((item) {
          final p = Map<String, dynamic>.from(item as Map);
          final resolvedImages = p['images'] is List
              ? (p['images'] as List)
                  .map((e) => ApiConstants.resolveMediaUrl(e?.toString() ?? ''))
                  .where((e) => e.isNotEmpty)
                  .toList()
              : <String>[];
          final rawPrimary = (p['imageUrl'] ?? p['image_url'] ?? '').toString();
          final resolvedPrimary = rawPrimary.isNotEmpty
              ? ApiConstants.resolveMediaUrl(rawPrimary)
              : (resolvedImages.isNotEmpty ? resolvedImages.first : '');
          p['imageUrl'] = resolvedPrimary;
          p['image_url'] = resolvedPrimary;
          p['images'] = resolvedImages;
          return p;
        }).toList();
        final total = (data['total'] as num?)?.toInt() ?? productList.length;

        final products = parseModels
            ? productList.map((p) => _mapJsonToProductModel(p)).toList()
            : <ProductModel>[];

        return {
          'products': products,
          'total': total,
          'raw': productList,
        };
      }
      return {'products': <ProductModel>[], 'total': 0, 'raw': []};
    } catch (e) {
      debugPrint("Error fetching products from API: $e");
      return {'products': <ProductModel>[], 'total': 0, 'raw': []};
    }
  }

  Future<List<Map<String, dynamic>>> getProductList({
    int page = 1,
    int limit = 10,
    String? category,
    String? query,
  }) async {
    final res = await getProducts(page: page, limit: limit, category: category, query: query);
    final rawList = res['raw'] as List?;
    if (rawList != null) {
      return rawList.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    }
    return [];
  }

  Future<Map<String, dynamic>?> getProductRawById(String id) async {
    try {
      final response = await _client.get('${ApiConstants.products}/$id');
      if (response.statusCode == 200 && response.data != null) {
        final body = response.data;
        final data = body is Map<String, dynamic> ? (body['data'] ?? body) : body;
        if (data is Map) {
          return Map<String, dynamic>.from(data);
        }
      }
      return null;
    } catch (e) {
      debugPrint("Error fetching product by ID: $e");
      return null;
    }
  }

  Future<ProductModel?> getProductById(String id) async {
    final raw = await getProductRawById(id);
    if (raw != null) {
      return _mapJsonToProductModel(raw);
    }
    return null;
  }

  Future<List<Map<String, dynamic>>> getProductReviews(String productId) async {
    try {
      final response = await _client.get('${ApiConstants.products}/$productId/reviews');
      if (response.statusCode == 200 && response.data != null) {
        final body = response.data;
        final list = (body is Map<String, dynamic> ? body['data'] : body) as List?;
        if (list != null) {
          return list.map((item) => Map<String, dynamic>.from(item)).toList();
        }
      }
      return [];
    } catch (e) {
      debugPrint("Error fetching reviews: $e");
      return [];
    }
  }

  Future<bool> canRateProduct(String productId) async {
    try {
      final response = await _client.get('${ApiConstants.products}/$productId/can-rate');
      if (response.statusCode == 200 && response.data != null) {
        final body = response.data;
        final data = body is Map<String, dynamic> ? (body['data'] ?? body) : body;
        return data['canRate'] == true;
      }
      return false;
    } catch (e) {
      return false;
    }
  }

  Future<bool> submitReview({
    required String productId,
    required double rating,
    required String review,
  }) async {
    try {
      final response = await _client.post(
        '${ApiConstants.products}/$productId/reviews',
        data: {
          'rating': rating,
          'review': review,
        },
      );
      return response.statusCode == 200 || response.statusCode == 201;
    } catch (e) {
      debugPrint("Error submitting review: $e");
      return false;
    }
  }

  ProductModel _mapJsonToProductModel(Map<String, dynamic> p) {
    final images = p['images'] is List
        ? List<String>.from(p['images'])
            .map((e) => ApiConstants.resolveMediaUrl(e))
            .where((e) => e.isNotEmpty)
            .toList()
        : <String>[];
    final rawPrimary = p['imageUrl']?.toString() ?? '';
    final resolvedPrimary = rawPrimary.isNotEmpty
        ? ApiConstants.resolveMediaUrl(rawPrimary)
        : (images.isNotEmpty ? images[0] : '');

    return ProductModel(
      id: p['id']?.toString() ?? '',
      name: p['name']?.toString() ?? '',
      description: p['description']?.toString() ?? '',
      price: (p['price'] as num?)?.toDouble() ?? 0.0,
      originalPrice: (p['originalPrice'] as num?)?.toDouble(),
      imageUrl: resolvedPrimary,
      images: images,
      supplierName: p['supplierName']?.toString() ?? 'Local Farmer',
      supplierCountry: p['supplierCountry']?.toString() ?? 'India',
      isVerified: p['isVerified'] == true,
      hasTradeAssurance: p['hasTradeAssurance'] == true,
      rating: (p['rating'] as num?)?.toDouble() ?? 0.0,
      reviewCount: (p['reviewCount'] as num?)?.toInt() ?? 0,
      minOrder: (p['minOrder'] as num?)?.toInt() ?? 1,
      unit: p['unit']?.toString() ?? 'kg',
      category: p['category']?.toString() ?? '',
      stock: (p['stock'] as num?)?.toInt() ?? 0,
    );
  }
}
