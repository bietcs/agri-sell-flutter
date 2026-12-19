import 'package:flutter/foundation.dart';
import '../../core/constants/api_constants.dart';
import 'api_client.dart';

import 'token_storage.dart';

class NotificationApiService {
  final ApiClient _client = ApiClient();

  Future<List<Map<String, dynamic>>> getNotifications() async {
    try {
      final token = await TokenStorage.getAccessToken();
      if (token == null || token.isEmpty) {
        return [];
      }
      final response = await _client.get(ApiConstants.notifications);
      if (response.statusCode == 200 && response.data != null) {
        final body = response.data;
        final list = (body is Map<String, dynamic> ? body['data'] : body) as List?;
        if (list != null) {
          return list.map((item) => Map<String, dynamic>.from(item)).toList();
        }
      }
      return [];
    } catch (e) {
      // Graceful degradation when offline or token is invalid
      return [];
    }
  }

  Future<bool> markAllAsRead() async {
    try {
      final response = await _client.post(ApiConstants.notificationsMarkRead);
      return response.statusCode == 200;
    } catch (e) {
      debugPrint("Error marking notifications as read: $e");
      return false;
    }
  }

  Future<bool> markAsRead(String id) async {
    try {
      final response = await _client.post(ApiConstants.notificationRead(id));
      return response.statusCode == 200;
    } catch (e) {
      debugPrint("Error marking notification $id as read: $e");
      return false;
    }
  }
}
