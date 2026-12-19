import 'package:flutter/foundation.dart';
import '../../core/constants/api_constants.dart';
import 'api_client.dart';

class CartApiService {
  final ApiClient _client = ApiClient();

  Future<Map<String, dynamic>> getCart() async {
    try {
      final response = await _client.get(ApiConstants.cart);
      if (response.statusCode == 200 && response.data != null) {
        final body = response.data;
        return body is Map<String, dynamic> ? (body['data'] as Map<String, dynamic>? ?? body) : {};
      }
      return {};
    } catch (e) {
      debugPrint("Error fetching cart from API: $e");
      return {};
    }
  }

  Future<bool> addToCart(String productId, int quantity) async {
    try {
      final response = await _client.post(
        ApiConstants.cart,
        data: {
          'productId': productId,
          'quantity': quantity,
        },
      );
      return response.statusCode == 200 || response.statusCode == 201;
    } catch (e) {
      debugPrint("Error adding to cart: $e");
      return false;
    }
  }

  Future<bool> updateCartItem(String productId, int quantity) async {
    try {
      final response = await _client.put(
        '${ApiConstants.cart}/$productId',
        data: {
          'quantity': quantity,
        },
      );
      return response.statusCode == 200;
    } catch (e) {
      debugPrint("Error updating cart item: $e");
      return false;
    }
  }

  Future<bool> removeCartItem(String productId) async {
    try {
      final response = await _client.delete('${ApiConstants.cart}/$productId');
      return response.statusCode == 200;
    } catch (e) {
      debugPrint("Error removing cart item: $e");
      return false;
    }
  }

  Future<bool> clearCart() async {
    try {
      final response = await _client.delete(ApiConstants.cart);
      return response.statusCode == 200;
    } catch (e) {
      debugPrint("Error clearing cart: $e");
      return false;
    }
  }

  Future<Map<String, dynamic>> calculateShipping(String buyerState) async {
    try {
      final response = await _client.post(
        ApiConstants.calculateShipping,
        data: {
          'buyerState': buyerState,
        },
      );
      if (response.statusCode == 200 && response.data != null) {
        final body = response.data;
        return body is Map<String, dynamic> ? (body['data'] as Map<String, dynamic>? ?? body) : {};
      }
      return {'deliveryCharge': 50.0, 'isInterstate': false};
    } catch (e) {
      debugPrint("Error calculating shipping: $e");
      return {'deliveryCharge': 50.0, 'isInterstate': false};
    }
  }
}
