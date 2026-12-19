import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../../core/constants/api_constants.dart';
import 'api_client.dart';
import 'token_storage.dart';

class AuthApiService {
  final ApiClient _client = ApiClient();

  String _parseError(dynamic data, String fallback) {
    if (data == null) return fallback;
    if (data is Map) {
      return data['error']?.toString() ??
          data['message']?.toString() ??
          fallback;
    }
    if (data is String) {
      try {
        final decoded = jsonDecode(data);
        if (decoded is Map) {
          return decoded['error']?.toString() ??
              decoded['message']?.toString() ??
              data.trim();
        }
      } catch (_) {}
      final trimmed = data.trim();
      return trimmed.isNotEmpty ? trimmed : fallback;
    }
    return fallback;
  }

  Future<Map<String, dynamic>?> _persistAuthResponse(dynamic raw) async {
    if (raw == null) return null;
    final data = raw is Map ? Map<String, dynamic>.from(raw) : <String, dynamic>{};
    final accessToken = data['access_token']?.toString();
    final refreshToken = data['refresh_token']?.toString() ?? '';
    Map<String, dynamic>? user;
    if (data['user'] is Map) {
      user = Map<String, dynamic>.from(data['user'] as Map);
    }

    if (accessToken != null && accessToken.isNotEmpty) {
      _client.resetRefreshCooldown();
      await TokenStorage.saveTokens(
        accessToken: accessToken,
        refreshToken: refreshToken,
        user: user,
      );
      return user;
    }
    return null;
  }

  Future<Map<String, dynamic>?> login(String email, String password) async {
    try {
      final response = await _client.post(
        ApiConstants.authLogin,
        data: {
          'email': email.trim(),
          'password': password.trim(),
        },
      );

      if (response.statusCode == 200) {
        return await _persistAuthResponse(response.data);
      }
      return null;
    } on DioException catch (e) {
      if (kDebugMode) debugPrint("Login error: ${e.response?.data ?? e.message}");
      final errorMsg = _parseError(e.response?.data, 'Invalid credentials');
      throw Exception(errorMsg);
    }
  }

  Future<Map<String, dynamic>> requestEmailOtp(String email) async {
    try {
      final response = await _client.post(
        ApiConstants.authOtpRequest,
        data: {'email': email.trim()},
      );

      if (response.statusCode == 200 && response.data is Map) {
        return Map<String, dynamic>.from(response.data as Map);
      }
      return <String, dynamic>{};
    } on DioException catch (e) {
      if (kDebugMode) debugPrint("Request OTP error: ${e.response?.data ?? e.message}");
      final errorMsg = _parseError(e.response?.data, 'Failed to send verification code');
      throw Exception(errorMsg);
    }
  }

  Future<Map<String, dynamic>?> verifyEmailOtp(String email, String otp) async {
    try {
      final response = await _client.post(
        ApiConstants.authOtpVerify,
        data: {
          'email': email.trim(),
          'otp': otp.trim(),
        },
      );

      if (response.statusCode == 200) {
        return await _persistAuthResponse(response.data);
      }
      return null;
    } on DioException catch (e) {
      if (kDebugMode) debugPrint("Verify OTP error: ${e.response?.data ?? e.message}");
      final errorMsg = _parseError(e.response?.data, 'Invalid or expired OTP');
      throw Exception(errorMsg);
    }
  }

  Future<Map<String, dynamic>?> signInWithGoogleTokens({
    String? idToken,
    String? accessToken,
    String? firebaseIdToken,
  }) async {
    try {
      final response = await _client.post(
        ApiConstants.authGoogle,
        data: {
          if (idToken != null && idToken.isNotEmpty) 'id_token': idToken,
          if (accessToken != null && accessToken.isNotEmpty)
            'access_token': accessToken,
          if (firebaseIdToken != null && firebaseIdToken.isNotEmpty)
            'firebase_id_token': firebaseIdToken,
        },
      );

      if (response.statusCode == 200) {
        return await _persistAuthResponse(response.data);
      }
      return null;
    } on DioException catch (e) {
      if (kDebugMode) debugPrint("Google Sign-In API error: ${e.response?.data ?? e.message}");
      final errorMsg =
          _parseError(e.response?.data, 'Google authentication failed');
      throw Exception(errorMsg);
    }
  }

  Future<Map<String, dynamic>?> register({
    required String email,
    required String password,
    required String fullName,
    required String phone,
  }) async {
    try {
      final response = await _client.post(
        ApiConstants.authRegister,
        data: {
          'email': email.trim(),
          'password': password.trim(),
          'full_name': fullName.trim(),
          'phone': phone.trim(),
        },
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        return await _persistAuthResponse(response.data);
      }
      return null;
    } on DioException catch (e) {
      if (kDebugMode) debugPrint("Register error: ${e.response?.data ?? e.message}");
      final errorMsg = _parseError(e.response?.data, 'Registration failed');
      throw Exception(errorMsg);
    }
  }

  Future<Map<String, dynamic>?> getProfile() async {
    try {
      final response = await _client.get(ApiConstants.profile);
      if (response.statusCode == 200 && response.data != null) {
        final raw = response.data;
        final data = raw is Map ? Map<String, dynamic>.from(raw) : null;
        if (data != null) {
          Map<String, dynamic>? user;
          if (data['data'] is Map) {
            user = Map<String, dynamic>.from(data['data'] as Map);
          } else if (data['user'] is Map) {
            user = Map<String, dynamic>.from(data['user'] as Map);
          } else if (data.containsKey('id') || data.containsKey('email')) {
            user = data;
          }

          if (user != null) {
            final accessToken = await TokenStorage.getAccessToken();
            final refreshToken = await TokenStorage.getRefreshToken();
            if (accessToken != null && accessToken.isNotEmpty) {
              await TokenStorage.saveTokens(
                accessToken: accessToken,
                refreshToken: refreshToken ?? '',
                user: user,
              );
            }
            return user;
          }
        }
      }
      return null;
    } catch (e) {
      if (kDebugMode) debugPrint("GetProfile error: $e");
      return null;
    }
  }

  Future<void> logout() async {
    try {
      final refreshToken = await TokenStorage.getRefreshToken();
      await _client.post(
        ApiConstants.authLogout,
        data: refreshToken != null && refreshToken.isNotEmpty
            ? {'refresh_token': refreshToken}
            : <String, dynamic>{},
      );
    } catch (e) {
      if (kDebugMode) {
        debugPrint("Logout API notice: $e");
      }
    } finally {
      await TokenStorage.clear();
    }
  }

  Future<bool> isLoggedIn() async {
    final token = await TokenStorage.getAccessToken();
    if (token != null && token.isNotEmpty) {
      return true;
    }
    if (kIsWeb) {
      return await _client.restoreSession();
    }
    return false;
  }

  Future<Map<String, dynamic>?> getCurrentUser() async {
    return await TokenStorage.getUserProfile();
  }
}
