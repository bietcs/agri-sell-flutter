import 'package:flutter/foundation.dart';
import '../../core/constants/api_constants.dart';
import 'api_client.dart';

class AdminApiService {
  final ApiClient _client = ApiClient();

  Future<Map<String, dynamic>> getDashboardMetrics() async {
    try {
      final response = await _client.get(ApiConstants.adminDashboard);
      if (response.statusCode == 200 && response.data != null) {
        final body = response.data;
        return body is Map<String, dynamic> ? (body['data'] as Map<String, dynamic>? ?? body) : {};
      }
      return {};
    } catch (e) {
      debugPrint("Error fetching admin dashboard metrics: $e");
      return {};
    }
  }

  Future<bool> createCategory(String name, String icon, String color) async {
    try {
      final response = await _client.post(
        ApiConstants.adminCategories,
        data: {'name': name, 'icon': icon, 'color': color},
      );
      return response.statusCode == 200 || response.statusCode == 201;
    } catch (e) {
      debugPrint("Error creating category: $e");
      return false;
    }
  }

  Future<bool> updateCategory(String id, String name, String icon, String color) async {
    try {
      final response = await _client.put(
        '${ApiConstants.adminCategories}/$id',
        data: {'name': name, 'icon': icon, 'color': color},
      );
      return response.statusCode == 200;
    } catch (e) {
      debugPrint("Error updating category: $e");
      return false;
    }
  }

  Future<bool> deleteCategory(String id) async {
    try {
      final response = await _client.delete('${ApiConstants.adminCategories}/$id');
      return response.statusCode == 200;
    } catch (e) {
      debugPrint("Error deleting category: $e");
      return false;
    }
  }

  Future<List<Map<String, dynamic>>> listSellers() async {
    try {
      final response = await _client.get(ApiConstants.adminSellers);
      if (response.statusCode == 200 && response.data != null) {
        final body = response.data;
        final list = (body is Map<String, dynamic> ? body['data'] : body) as List?;
        if (list != null) {
          return list.map((item) => Map<String, dynamic>.from(item)).toList();
        }
      }
      return [];
    } catch (e) {
      debugPrint("Error listing sellers: $e");
      return [];
    }
  }

  Future<bool> approveSeller(String sellerId) async {
    try {
      final response = await _client.post('${ApiConstants.adminSellers}/$sellerId/approve');
      return response.statusCode == 200;
    } catch (e) {
      debugPrint("Error approving seller: $e");
      return false;
    }
  }

  Future<bool> rejectSeller(String sellerId, {String? reason}) async {
    try {
      final response = await _client.post(
        '${ApiConstants.adminSellers}/$sellerId/reject',
        data: {'reason': reason ?? 'Application rejected by administration'},
      );
      return response.statusCode == 200;
    } catch (e) {
      debugPrint("Error rejecting seller: $e");
      return false;
    }
  }

  Future<List<Map<String, dynamic>>> listDeliveryPartners() async {
    try {
      final response = await _client.get(ApiConstants.adminDeliveryPartners);
      if (response.statusCode == 200 && response.data != null) {
        final body = response.data;
        final list = (body is Map<String, dynamic> ? body['data'] : body) as List?;
        if (list != null) {
          return list.map((item) => Map<String, dynamic>.from(item)).toList();
        }
      }
      return [];
    } catch (e) {
      debugPrint("Error listing delivery partners: $e");
      return [];
    }
  }

  Future<bool> approveDeliveryPartner(String partnerId) async {
    try {
      final response = await _client.post('${ApiConstants.adminDeliveryPartners}/$partnerId/approve');
      return response.statusCode == 200;
    } catch (e) {
      debugPrint("Error approving delivery partner: $e");
      return false;
    }
  }

  Future<bool> rejectDeliveryPartner(String partnerId, {String? reason}) async {
    try {
      final response = await _client.post(
        '${ApiConstants.adminDeliveryPartners}/$partnerId/reject',
        data: {'reason': reason ?? 'Application rejected by administration'},
      );
      return response.statusCode == 200;
    } catch (e) {
      debugPrint("Error rejecting delivery partner: $e");
      return false;
    }
  }

  Future<List<Map<String, dynamic>>> getAllOrders() async {
    try {
      final response = await _client.get(ApiConstants.adminOrders);
      if (response.statusCode == 200 && response.data != null) {
        final body = response.data;
        final list = (body is Map<String, dynamic> ? body['data'] : body) as List?;
        if (list != null) {
          return list.map((item) => Map<String, dynamic>.from(item)).toList();
        }
      }
      return [];
    } catch (e) {
      debugPrint("Error fetching all orders for admin: $e");
      return [];
    }
  }
}
