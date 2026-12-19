import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

class TokenStorage {
  static const String _accessTokenKey = 'access_token';
  static const String _refreshTokenKey = 'refresh_token';
  static const String _userProfileKey = 'user_profile';

  static const _secureStorage = FlutterSecureStorage();

  // In-memory cache (used as the sole token store on Web so tokens never touch localStorage)
  static String? _cachedAccessToken;
  static String? _cachedRefreshToken;
  static Map<String, dynamic>? _cachedUserProfile;

  static Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
    Map<String, dynamic>? user,
  }) async {
    _cachedAccessToken = accessToken;
    if (!kIsWeb && refreshToken.isNotEmpty) {
      _cachedRefreshToken = refreshToken;
    }
    if (user != null) {
      _cachedUserProfile = Map<String, dynamic>.from(user);
    }

    // On Web, rely on HttpOnly cookies for refresh_token and memory for access_token;
    // never persist sensitive tokens or PII in browser localStorage.
    if (!kIsWeb) {
      try {
        await _secureStorage.write(key: _accessTokenKey, value: accessToken);
        if (refreshToken.isNotEmpty) {
          await _secureStorage.write(key: _refreshTokenKey, value: refreshToken);
        }
      } catch (e) {
        if (kDebugMode) {
          debugPrint("SecureStorage write unavailable; keeping tokens in memory only: $e");
        }
      }

      if (user != null) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_userProfileKey, jsonEncode(user));
      }
    }
  }

  static Future<String?> getAccessToken() async {
    if (_cachedAccessToken != null && _cachedAccessToken!.isNotEmpty) {
      return _cachedAccessToken;
    }
    if (kIsWeb) {
      return null;
    }
    try {
      _cachedAccessToken = await _secureStorage.read(key: _accessTokenKey);
    } catch (e) {
      if (kDebugMode) {
        debugPrint("SecureStorage read error: $e");
      }
    }
    return _cachedAccessToken;
  }

  static Future<String?> getRefreshToken() async {
    if (kIsWeb) {
      // Refresh token on Web lives in an HttpOnly cookie managed by the server.
      return null;
    }
    if (_cachedRefreshToken != null && _cachedRefreshToken!.isNotEmpty) {
      return _cachedRefreshToken;
    }
    try {
      _cachedRefreshToken = await _secureStorage.read(key: _refreshTokenKey);
    } catch (e) {
      if (kDebugMode) {
        debugPrint("SecureStorage refresh read error: $e");
      }
    }
    return _cachedRefreshToken;
  }

  static Future<Map<String, dynamic>?> getUserProfile() async {
    if (_cachedUserProfile != null) return _cachedUserProfile;
    if (kIsWeb) return null;

    final prefs = await SharedPreferences.getInstance();
    final userStr = prefs.getString(_userProfileKey);
    if (userStr != null && userStr.isNotEmpty) {
      try {
        final decoded = jsonDecode(userStr);
        if (decoded is Map) {
          _cachedUserProfile = Map<String, dynamic>.from(decoded);
        }
      } catch (e) {
        if (kDebugMode) {
          debugPrint("Error parsing cached user profile: $e");
        }
      }
    }
    return _cachedUserProfile;
  }

  static Future<void> clear() async {
    _cachedAccessToken = null;
    _cachedRefreshToken = null;
    _cachedUserProfile = null;
    if (!kIsWeb) {
      try {
        await _secureStorage.delete(key: _accessTokenKey);
        await _secureStorage.delete(key: _refreshTokenKey);
      } catch (_) {}
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_accessTokenKey);
    await prefs.remove(_refreshTokenKey);
    await prefs.remove(_userProfileKey);
  }
}
