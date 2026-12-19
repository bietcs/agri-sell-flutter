import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../../core/constants/api_constants.dart';
import 'api_client_stub.dart' if (dart.library.js_interop) 'api_client_web.dart';
import 'token_storage.dart';

class ApiClient {
  static final ApiClient _instance = ApiClient._internal();
  factory ApiClient() => _instance;

  late final Dio dio;
  Completer<String?>? _refreshTokenCompleter;
  DateTime? _lastRefreshFailureAt;

  /// Clears the short negative-cache cooldown after a login/signup succeeds.
  void resetRefreshCooldown() {
    _lastRefreshFailureAt = null;
  }

  static bool _isPublicAuthPath(String path) {
    return path.startsWith(ApiConstants.authLogin) ||
        path.startsWith(ApiConstants.authRegister) ||
        path.startsWith('/auth/otp/') ||
        path.startsWith(ApiConstants.authGoogle) ||
        path.startsWith(ApiConstants.authRefresh) ||
        path.startsWith(ApiConstants.authLogout);
  }

  static bool _isSameApiHost(RequestOptions options) {
    final path = options.path.trim();
    if (!path.startsWith('http://') && !path.startsWith('https://')) {
      return true;
    }
    final target = Uri.tryParse(path);
    final apiBase = Uri.tryParse(ApiConstants.baseUrl);
    if (target == null || apiBase == null || !apiBase.hasAuthority) {
      return false;
    }
    return target.scheme == apiBase.scheme &&
        target.host == apiBase.host &&
        target.port == apiBase.port;
  }

  /// Syncs Dio's baseUrl with [ApiConstants.baseUrl].
  void refreshBaseUrl() {
    dio.options.baseUrl = ApiConstants.baseUrl;
  }

  /// Attempts to restore an access token using a refresh token (or HttpOnly cookie on Web).
  Future<bool> restoreSession() async {
    final token = await _refreshAccessToken();
    return token != null && token.isNotEmpty;
  }

  ApiClient._internal() {
    dio = Dio(
      BaseOptions(
        baseUrl: ApiConstants.baseUrl,
        connectTimeout: ApiConstants.connectTimeout,
        receiveTimeout: ApiConstants.receiveTimeout,
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      ),
    );
    configurePlatformHttpClient(dio);

    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final currentBaseUrl = ApiConstants.baseUrl;
          if (dio.options.baseUrl != currentBaseUrl) {
            dio.options.baseUrl = currentBaseUrl;
            options.baseUrl = currentBaseUrl;
          }

          // Let Dio generate multipart/form-data with boundary for FormData uploads
          if (options.data is FormData) {
            options.headers.remove(Headers.contentTypeHeader);
            options.headers.remove('Content-Type');
            options.contentType = null;
          }

          // Attach Bearer token ONLY for non-public routes targeting our own API host
          if (!_isPublicAuthPath(options.path) && _isSameApiHost(options)) {
            final token = await TokenStorage.getAccessToken();
            if (token != null && token.isNotEmpty) {
              options.headers['Authorization'] = 'Bearer $token';
            }
          }
          return handler.next(options);
        },
        onError: (DioException error, handler) async {
          // Avoid infinite refresh loops if this is already a retried request
          final isRetry = error.requestOptions.extra['isRetry'] == true;

          // Handle 401 Unauthorized with token refresh
          if (!isRetry &&
              error.response?.statusCode == 401 &&
              _isSameApiHost(error.requestOptions) &&
              !_isPublicAuthPath(error.requestOptions.path)) {
            try {
              final newAccessToken = await _refreshAccessToken();
              if (newAccessToken != null) {
                // Retry failed request with new access token
                final options = error.requestOptions;
                options.headers['Authorization'] = 'Bearer $newAccessToken';
                options.extra['isRetry'] = true;
                final response = await dio.fetch(options);
                return handler.resolve(response);
              } else {
                await TokenStorage.clear();
              }
            } catch (refreshErr) {
              if (kDebugMode) {
                debugPrint("Token refresh retry failed: $refreshErr");
              }
              await TokenStorage.clear();
            }
          }
          return handler.next(error);
        },
      ),
    );
  }

  Future<String?> _refreshAccessToken() async {
    // If a refresh is already in flight, await its completion to prevent stampede
    if (_refreshTokenCompleter != null) {
      return _refreshTokenCompleter!.future;
    }

    // Avoid repeated /auth/refresh calls during startup when guest session already returned unauthenticated.
    if (_lastRefreshFailureAt != null &&
        DateTime.now().difference(_lastRefreshFailureAt!) < const Duration(seconds: 5)) {
      return null;
    }

    _refreshTokenCompleter = Completer<String?>();

    try {
      final refreshToken = await TokenStorage.getRefreshToken();
      if (!kIsWeb && (refreshToken == null || refreshToken.isEmpty)) {
        _refreshTokenCompleter!.complete(null);
        return null;
      }

      // Use a clean Dio instance to avoid interceptor recursion
      final cleanDio = Dio(BaseOptions(
        baseUrl: ApiConstants.baseUrl,
        connectTimeout: ApiConstants.connectTimeout,
        receiveTimeout: ApiConstants.receiveTimeout,
      ));
      configurePlatformHttpClient(cleanDio);

      final response = await cleanDio.post(
        ApiConstants.authRefresh,
        data: refreshToken != null && refreshToken.isNotEmpty
            ? {'refresh_token': refreshToken}
            : <String, dynamic>{},
        options: Options(
          headers: {
            'Content-Type': 'application/json',
          },
        ),
      );

      if (response.statusCode == 200 && response.data != null) {
        final newAccess = response.data['access_token'] as String?;
        final newRefresh =
            response.data['refresh_token'] as String? ?? refreshToken ?? '';
        Map<String, dynamic>? user;
        if (response.data['user'] is Map) {
          user = Map<String, dynamic>.from(response.data['user'] as Map);
        } else {
          user = await TokenStorage.getUserProfile();
        }

        if (newAccess != null && newAccess.isNotEmpty) {
          _lastRefreshFailureAt = null;
          await TokenStorage.saveTokens(
            accessToken: newAccess,
            refreshToken: newRefresh,
            user: user,
          );
          _refreshTokenCompleter!.complete(newAccess);
          return newAccess;
        }
      }
      _lastRefreshFailureAt = DateTime.now();
      _refreshTokenCompleter!.complete(null);
      return null;
    } catch (_) {
      _lastRefreshFailureAt = DateTime.now();
      _refreshTokenCompleter!.complete(null);
      return null;
    } finally {
      _refreshTokenCompleter = null;
    }
  }

  // HTTP Helper Methods
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) =>
      dio.get<T>(path, queryParameters: queryParameters, options: options);

  Future<Response<T>> post<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) =>
      dio.post<T>(path, data: data, queryParameters: queryParameters, options: options);

  Future<Response<T>> put<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) =>
      dio.put<T>(path, data: data, queryParameters: queryParameters, options: options);

  Future<Response<T>> delete<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) =>
      dio.delete<T>(path, data: data, queryParameters: queryParameters, options: options);
}
