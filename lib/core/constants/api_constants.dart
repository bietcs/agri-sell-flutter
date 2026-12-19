import 'package:flutter/foundation.dart';
import 'api_config_stub.dart' if (dart.library.js_interop) 'api_config_web.dart';

class ApiConstants {
  static const String _envBaseUrl = String.fromEnvironment('API_BASE_URL');
  static const String _envApiPrefix = String.fromEnvironment(
    'API_PREFIX',
    defaultValue: '/api/v1',
  );
  static const int _envTimeoutSeconds = int.fromEnvironment(
    'API_TIMEOUT_SECONDS',
    defaultValue: 20,
  );

  static String? _runtimeBaseUrl;

  static Duration get connectTimeout => Duration(seconds: _envTimeoutSeconds);
  static Duration get receiveTimeout => Duration(seconds: _envTimeoutSeconds);

  /// Sets an in-memory runtime base URL override (e.g. from settings or tests).
  static void setBaseUrl(String? url) {
    final trimmed = url?.trim();
    _runtimeBaseUrl = (trimmed == null || trimmed.isEmpty) ? null : trimmed;
  }

  /// Clears any in-memory runtime base URL override.
  static void clearRuntimeBaseUrl() {
    _runtimeBaseUrl = null;
  }

  /// Resolves the active API base URL with the following precedence:
  /// 1. In-memory runtime override (`setBaseUrl`) or Web `window.APP_CONFIG.apiBaseUrl`
  /// 2. Compile-time `--dart-define=API_BASE_URL=...` (or `--dart-define-from-file`)
  /// 3. On Web (non-localhost): same-origin `<origin><API_PREFIX>` (e.g. `https://example.com/api/v1`)
  /// 4. Local development defaults (`10.0.2.2:8080` on Android, `localhost:8080` elsewhere)
  static String get baseUrl => resolveBaseUrl(
        runtimeOverride: _runtimeBaseUrl ?? (kIsWeb ? readWebRuntimeApiBaseUrl() : null),
        webUri: kIsWeb ? Uri.base : null,
      );

  @visibleForTesting
  static String resolveBaseUrl({
    String? runtimeOverride,
    String envBaseUrl = _envBaseUrl,
    String apiPrefix = _envApiPrefix,
    bool isWeb = kIsWeb,
    TargetPlatform? platform,
    Uri? webUri,
  }) {
    final normalizedPrefix = _normalizePrefix(apiPrefix);

    if (runtimeOverride != null && runtimeOverride.trim().isNotEmpty) {
      return _normalizeBaseUrl(runtimeOverride);
    }

    if (envBaseUrl.trim().isNotEmpty) {
      return _normalizeBaseUrl(envBaseUrl);
    }

    if (isWeb) {
      if (webUri != null &&
          (webUri.scheme == 'http' || webUri.scheme == 'https') &&
          !_isLocalHost(webUri.host)) {
        return _normalizeBaseUrl('${webUri.origin}$normalizedPrefix');
      }
      return _normalizeBaseUrl('http://localhost:8080$normalizedPrefix');
    }

    final targetPlatform = platform ?? defaultTargetPlatform;
    switch (targetPlatform) {
      case TargetPlatform.android:
        return _normalizeBaseUrl('http://10.0.2.2:8080$normalizedPrefix');
      case TargetPlatform.iOS:
      case TargetPlatform.macOS:
      case TargetPlatform.windows:
      case TargetPlatform.linux:
      case TargetPlatform.fuchsia:
        return _normalizeBaseUrl('http://localhost:8080$normalizedPrefix');
    }
  }

  static bool _isLocalHost(String host) {
    final normalized = host.trim().toLowerCase();
    return normalized.isEmpty ||
        normalized == 'localhost' ||
        normalized == '127.0.0.1' ||
        normalized == '::1';
  }

  static String _normalizePrefix(String prefix) {
    var trimmed = prefix.trim();
    if (trimmed.isEmpty) return '';
    if (!trimmed.startsWith('/')) {
      trimmed = '/$trimmed';
    }
    while (trimmed.endsWith('/') && trimmed.length > 1) {
      trimmed = trimmed.substring(0, trimmed.length - 1);
    }
    return trimmed == '/' ? '' : trimmed;
  }

  static String _normalizeBaseUrl(String url) {
    var trimmed = url.trim();
    while (trimmed.endsWith('/') && trimmed.length > 1) {
      trimmed = trimmed.substring(0, trimmed.length - 1);
    }
    return trimmed;
  }

  // Endpoints
  static const String authRegister = '/auth/register';
  static const String authLogin = '/auth/login';
  static const String authLogout = '/auth/logout';
  static const String authOtpRequest = '/auth/otp/request';
  static const String authOtpVerify = '/auth/otp/verify';
  static const String authGoogle = '/auth/google';
  static const String authRefresh = '/auth/refresh';
  static const String profile = '/profile';

  static const String uploadsKyc = '/uploads/kyc';
  static const String uploadsProducts = '/uploads/products';

  /// Resolves relative backend media paths (e.g. `/uploads/products/...`) against [baseUrl].
  static String resolveMediaUrl(String url) {
    final trimmed = url.trim();
    if (trimmed.isEmpty) return '';
    if (trimmed.startsWith('http://') ||
        trimmed.startsWith('https://') ||
        trimmed.startsWith('data:')) {
      return trimmed;
    }

    final currentBase = baseUrl;
    final prefix = _normalizePrefix(_envApiPrefix);
    if (prefix.isNotEmpty &&
        currentBase.endsWith(prefix) &&
        trimmed.startsWith('$prefix/')) {
      final originBase = currentBase.substring(0, currentBase.length - prefix.length);
      return '$originBase$trimmed';
    }

    if (trimmed.startsWith('/')) {
      return '$currentBase$trimmed';
    }
    return '$currentBase/$trimmed';
  }

  static bool isProtectedKycUrl(String url) {
    return url.contains('/uploads/kyc/');
  }

  static const String categories = '/categories';
  static const String products = '/products';

  static const String cart = '/cart';
  static const String calculateShipping = '/cart/calculate-shipping';

  static const String orders = '/orders';
  static const String myOrders = '/orders/my';

  static const String notifications = '/notifications';
  static const String notificationsMarkRead = '/notifications/mark-read';
  static String notificationRead(String id) => '$notifications/$id/read';

  static const String sellerApply = '/seller/apply';
  static const String sellerProfile = '/seller/profile';
  static const String sellerProducts = '/seller/products';
  static const String sellerOrders = '/seller/orders';
  static String sellerOrderPack(String orderId) => '$sellerOrders/$orderId/pack';
  static String sellerOrderHandover(String orderId) => '$sellerOrders/$orderId/handover';

  static const String deliveryApply = '/delivery/apply';
  static const String deliveryProfile = '/delivery/profile';
  static const String deliveryFeed = '/delivery/feed';
  static const String deliveryActive = '/delivery/active';
  static const String deliveryDashboard = '/delivery/dashboard';
  static const String deliveryOrders = '/delivery/orders';
  static String deliveryOrderAccept(String orderId) => '$deliveryOrders/$orderId/accept';
  static String deliveryOrderOutForDelivery(String orderId) => '$deliveryOrders/$orderId/out-for-delivery';
  static String deliveryOrderComplete(String orderId) => '$deliveryOrders/$orderId/complete';

  static const String adminDashboard = '/admin/dashboard';
  static const String adminCategories = '/admin/categories';
  static const String adminSellers = '/admin/sellers';
  static const String adminDeliveryPartners = '/admin/delivery-partners';
  static const String adminOrders = '/admin/orders';
}
