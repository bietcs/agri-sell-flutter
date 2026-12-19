import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../../core/constants/api_constants.dart';
import 'api_client.dart';

class OrderApiService {
  final ApiClient _client = ApiClient();
  String? lastError;

  Future<Map<String, dynamic>?> placeOrder({
    required Map<String, dynamic> addressMap,
    required String paymentMethod,
    required double totalAmount,
    double? customDistance,
    double? customPlatformCharge,
    List<Map<String, dynamic>>? items,
  }) async {
    lastError = null;
    try {
      final response = await _client.post(
        ApiConstants.orders,
        data: {
          'addressMap': addressMap,
          'paymentMethod': paymentMethod,
          'totalAmount': totalAmount,
          'customDistance': customDistance ?? 5.0,
          'customPlatformCharge': customPlatformCharge ?? 10.0,
          if (items != null && items.isNotEmpty) 'items': items,
        },
        options: Options(
          validateStatus: (status) => status != null && status < 500,
        ),
      );

      if ((response.statusCode == 200 || response.statusCode == 201) &&
          response.data != null) {
        final body = response.data;
        return body is Map<String, dynamic> ? (body['data'] as Map<String, dynamic>? ?? body) : null;
      }
      if (response.data is Map) {
        lastError = response.data['error']?.toString() ??
            response.data['message']?.toString() ??
            'Failed to place order (HTTP ${response.statusCode})';
      } else {
        lastError = 'Failed to place order (HTTP ${response.statusCode})';
      }
      debugPrint("Order placement rejected (${response.statusCode}): $lastError");
      return null;
    } on DioException catch (e) {
      if (e.response?.data is Map) {
        lastError = e.response!.data['error']?.toString() ??
            e.response!.data['message']?.toString() ??
            e.message;
      } else {
        lastError = e.message ?? e.toString();
      }
      debugPrint("Error placing order: $e");
      return null;
    } catch (e) {
      lastError = e.toString();
      debugPrint("Error placing order: $e");
      return null;
    }
  }

  Future<List<Map<String, dynamic>>> getBuyerOrders() async {
    try {
      final response = await _client.get(ApiConstants.myOrders);
      if (response.statusCode == 200 && response.data != null) {
        final body = response.data;
        List? list;
        if (body is Map && body.containsKey('data') && body['data'] is List) {
          list = body['data'] as List;
        } else if (body is List) {
          list = body;
        }
        if (list != null) {
          return list
              .whereType<Map>()
              .map((item) => Map<String, dynamic>.from(item))
              .toList();
        }
      }
      return [];
    } catch (e) {
      debugPrint("Error fetching buyer orders: $e");
      return [];
    }
  }

  Future<Map<String, dynamic>?> getOrderById(String orderId) async {
    try {
      final response = await _client.get('${ApiConstants.orders}/$orderId');
      if (response.statusCode == 200 && response.data != null) {
        final body = response.data;
        return body is Map<String, dynamic> ? (body['data'] as Map<String, dynamic>? ?? body) : null;
      }
      return null;
    } catch (e) {
      debugPrint("Error fetching order $orderId: $e");
      return null;
    }
  }
}
