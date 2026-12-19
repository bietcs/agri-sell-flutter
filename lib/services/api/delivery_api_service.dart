import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../../core/constants/api_constants.dart';
import 'api_client.dart';

class DeliveryApiService {
  final ApiClient _client = ApiClient();

  Future<bool> applyAsDeliveryPartner(Map<String, dynamic> data) async {
    try {
      final response = await _client.post(
        ApiConstants.deliveryApply,
        data: data,
        options: Options(
          validateStatus: (status) => status != null && status < 500,
        ),
      );
      if (response.statusCode == 200 || response.statusCode == 201) {
        return true;
      }
      final body = response.data;
      String msg = 'Failed to submit delivery partner application.';
      if (body is Map) {
        msg = body['error']?.toString() ?? body['message']?.toString() ?? msg;
      }
      throw Exception(msg);
    } on DioException catch (e) {
      debugPrint("Error applying as delivery partner: $e");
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

  Future<Map<String, dynamic>?> getDeliveryProfile() async {
    try {
      final response = await _client.get(
        ApiConstants.deliveryProfile,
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
        debugPrint("Error fetching delivery profile: $e");
      }
      return null;
    } catch (e) {
      debugPrint("Error fetching delivery profile: $e");
      return null;
    }
  }

  Future<List<Map<String, dynamic>>> getAvailableFeed() async {
    try {
      final response = await _client.get(
        ApiConstants.deliveryFeed,
        options: Options(
          validateStatus: (status) => status != null && status < 500,
        ),
      );
      if (response.statusCode == 200 && response.data != null) {
        final body = response.data;
        final list = (body is Map<String, dynamic> ? body['data'] : body) as List?;
        if (list != null) {
          return list.map((item) => Map<String, dynamic>.from(item)).toList();
        }
      }
      if (response.statusCode == 403 || response.statusCode == 401) {
        final body = response.data;
        final msg = body is Map
            ? (body['error']?.toString() ??
                body['message']?.toString() ??
                'Only admin-verified delivery partners can view delivery requests.')
            : 'Only admin-verified delivery partners can view delivery requests.';
        throw Exception(msg);
      }
      return [];
    } catch (e) {
      debugPrint("Error fetching delivery feed: $e");
      rethrow;
    }
  }

  Future<List<Map<String, dynamic>>> getActiveDeliveries() async {
    try {
      final response = await _client.get(ApiConstants.deliveryActive);
      if (response.statusCode == 200 && response.data != null) {
        final body = response.data;
        final list = (body is Map<String, dynamic> ? body['data'] : body) as List?;
        if (list != null) {
          return list.map((item) => Map<String, dynamic>.from(item)).toList();
        }
      }
      return [];
    } catch (e) {
      debugPrint("Error fetching active deliveries: $e");
      return [];
    }
  }

  Future<Map<String, dynamic>> acceptOrder(String orderId) async {
    try {
      final response = await _client.post(
        ApiConstants.deliveryOrderAccept(orderId),
        options: Options(
          validateStatus: (status) => status != null && status < 500,
        ),
      );
      final isSuccess = response.statusCode == 200 || response.statusCode == 201;
      final body = response.data;
      String msg = isSuccess ? 'Order accepted successfully' : 'Failed to accept order';
      String? pickupOtp;
      if (body is Map) {
        msg = body['message'] ?? body['error'] ?? msg;
        pickupOtp = body['pickup_otp']?.toString() ?? body['data']?['pickup_otp']?.toString();
      }
      return {
        'success': isSuccess,
        'message': msg,
        'pickup_otp': pickupOtp,
      };
    } on DioException catch (e) {
      debugPrint("Error accepting order: $e");
      String msg = 'Failed to accept order';
      if (e.response?.data is Map) {
        msg = e.response!.data['error'] ?? e.response!.data['message'] ?? msg;
      } else if (e.message != null && e.message!.isNotEmpty) {
        msg = e.message!;
      }
      return {'success': false, 'message': msg};
    } catch (e) {
      debugPrint("Unexpected error accepting order: $e");
      return {'success': false, 'message': e.toString()};
    }
  }

  Future<bool> markOutForDelivery(String orderId) async {
    try {
      final response = await _client.post(ApiConstants.deliveryOrderOutForDelivery(orderId));
      return response.statusCode == 200;
    } catch (e) {
      debugPrint("Error marking order out for delivery: $e");
      return false;
    }
  }

  Future<bool> completeDelivery(String orderId, String otp) async {
    try {
      final response = await _client.post(
        ApiConstants.deliveryOrderComplete(orderId),
        data: {'otp': otp.trim()},
      );
      return response.statusCode == 200;
    } catch (e) {
      debugPrint("Error completing delivery: $e");
      return false;
    }
  }

  Future<Map<String, dynamic>?> getDashboardStats() async {
    try {
      final response = await _client.get(ApiConstants.deliveryDashboard);
      if (response.statusCode == 200 && response.data != null) {
        final body = response.data;
        if (body is Map<String, dynamic>) {
          final data = body['data'];
          if (data is Map<String, dynamic>) return data;
          return body;
        }
      }
      return null;
    } catch (e) {
      debugPrint("Error fetching delivery dashboard: $e");
      return null;
    }
  }
}
