import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../../core/constants/api_constants.dart';
import '../../models/product.dart';
import 'api_client.dart';

class SellerApiService {
  final ApiClient _client = ApiClient();

  Future<bool> applyAsSeller(Map<String, dynamic> applicationData) async {
    try {
      final response = await _client.post(
        ApiConstants.sellerApply,
        data: applicationData,
        options: Options(
          validateStatus: (status) => status != null && status < 500,
        ),
      );
      if (response.statusCode == 200 || response.statusCode == 201) {
        return true;
      }
      final body = response.data;
      String msg = 'Failed to submit seller application (HTTP ${response.statusCode}).';
      if (body is Map) {
        msg = body['error']?.toString() ?? body['message']?.toString() ?? msg;
      }
      throw Exception(msg);
    } on DioException catch (e) {
      debugPrint("Error applying as seller: $e");
      if (e.response?.data is Map) {
        final msg = e.response!.data['error']?.toString() ??
            e.response!.data['message']?.toString();
        if (msg != null && msg.isNotEmpty) {
          throw Exception(msg);
        }
      }
      rethrow;
    }
  }

  Future<Map<String, dynamic>?> getSellerProfile() async {
    try {
      final response = await _client.get(
        ApiConstants.sellerProfile,
        options: Options(
          validateStatus: (status) =>
              status != null && (status < 300 || status == 404),
        ),
      );
      if (response.statusCode == 200 && response.data != null) {
        final body = response.data;
        if (body is Map<String, dynamic>) {
          final data = body['data'];
          if (data is Map<String, dynamic>) return data;
          if (data == null && body.containsKey('id')) return body;
        }
      }
      return null;
    } on DioException catch (e) {
      if (e.response?.statusCode != 404) {
        debugPrint("Error fetching seller profile: $e");
      }
      return null;
    } catch (e) {
      debugPrint("Error fetching seller profile: $e");
      return null;
    }
  }

  Future<List<ProductModel>> getSellerProducts() async {
    try {
      final response = await _client.get(ApiConstants.sellerProducts);
      if (response.statusCode == 200 && response.data != null) {
        final body = response.data;
        final list = (body is Map<String, dynamic> ? body['data'] : body) as List?;
        if (list != null) {
          return list.map((item) {
            final p = item as Map<String, dynamic>;
            return ProductModel(
              id: p['id']?.toString() ?? '',
              name: p['name']?.toString() ?? '',
              description: p['description']?.toString() ?? '',
              price: (p['price'] as num?)?.toDouble() ?? 0.0,
              originalPrice: (p['originalPrice'] as num?)?.toDouble(),
              imageUrl: ApiConstants.resolveMediaUrl(p['imageUrl']?.toString() ?? (p['images'] is List && (p['images'] as List).isNotEmpty ? p['images'][0].toString() : '')),
              images: p['images'] is List ? List<String>.from(p['images']).map((e) => ApiConstants.resolveMediaUrl(e)).where((e) => e.isNotEmpty).toList() : [],
              supplierName: p['supplierName']?.toString() ?? '',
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
          }).toList();
        }
      }
      return [];
    } catch (e) {
      debugPrint("Error fetching seller products: $e");
      return [];
    }
  }

  Future<bool> createProduct(Map<String, dynamic> productData) async {
    try {
      final response = await _client.post(
        ApiConstants.sellerProducts,
        data: productData,
      );
      return response.statusCode == 200 || response.statusCode == 201;
    } catch (e) {
      debugPrint("Error creating product: $e");
      return false;
    }
  }

  Future<bool> updateProduct(String productId, Map<String, dynamic> productData) async {
    try {
      final response = await _client.put(
        '${ApiConstants.sellerProducts}/$productId',
        data: productData,
      );
      return response.statusCode == 200;
    } catch (e) {
      debugPrint("Error updating product: $e");
      return false;
    }
  }

  Future<bool> deleteProduct(String productId) async {
    try {
      final response = await _client.delete('${ApiConstants.sellerProducts}/$productId');
      return response.statusCode == 200;
    } catch (e) {
      debugPrint("Error deleting product: $e");
      return false;
    }
  }

  Future<List<Map<String, dynamic>>> getSellerOrders() async {
    try {
      final response = await _client.get(ApiConstants.sellerOrders);
      if (response.statusCode == 200 && response.data != null) {
        final body = response.data;
        final list = (body is Map<String, dynamic> ? body['data'] : body) as List?;
        if (list != null) {
          return list.map((item) => Map<String, dynamic>.from(item)).toList();
        }
      }
      return [];
    } catch (e) {
      debugPrint("Error fetching seller orders: $e");
      return [];
    }
  }

  Future<bool> markOrderPacked(String orderId) async {
    try {
      final response = await _client.post(
        ApiConstants.sellerOrderPack(orderId),
        options: Options(
          validateStatus: (status) => status != null && status < 500,
        ),
      );
      return response.statusCode == 200;
    } catch (e) {
      debugPrint("Error marking order packed: $e");
      return false;
    }
  }

  Future<Map<String, dynamic>> handoverOrder({required String orderId, required String otp}) async {
    try {
      final response = await _client.post(
        ApiConstants.sellerOrderHandover(orderId),
        data: {'otp': otp.trim()},
        options: Options(
          validateStatus: (status) => status != null && status < 500,
        ),
      );
      final isSuccess = response.statusCode == 200 || response.statusCode == 201;
      final msg = response.data is Map
          ? (response.data['message'] ?? response.data['error'] ?? (isSuccess ? 'Handover verified' : 'Invalid OTP'))
          : (isSuccess ? 'Handover verified' : 'Failed to verify handover');
      return {'success': isSuccess, 'message': msg};
    } catch (e) {
      debugPrint("Error during handover: $e");
      return {'success': false, 'message': e.toString()};
    }
  }
}
