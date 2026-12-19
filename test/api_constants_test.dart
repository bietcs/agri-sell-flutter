import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:agri_sell/core/constants/api_constants.dart';
import 'package:agri_sell/services/api/api_client.dart';

void main() {
  tearDown(() {
    ApiConstants.clearRuntimeBaseUrl();
  });

  group('ApiConstants.resolveBaseUrl', () {
    test('uses runtimeOverride over envBaseUrl and normalizes trailing slashes', () {
      final url = ApiConstants.resolveBaseUrl(
        runtimeOverride: ' https://runtime.example.com/api/v1/// ',
        envBaseUrl: 'https://env.example.com/api/v1',
        isWeb: false,
        platform: TargetPlatform.android,
      );
      expect(url, 'https://runtime.example.com/api/v1');
    });

    test('uses envBaseUrl over platform defaults and normalizes trailing slashes', () {
      final url = ApiConstants.resolveBaseUrl(
        envBaseUrl: 'https://api.agrisell.com/api/v1/',
        isWeb: true,
        webUri: Uri.parse('http://localhost:5000/'),
      );
      expect(url, 'https://api.agrisell.com/api/v1');
    });

    test('auto-detects same-origin API URL on deployed web hosts', () {
      final url = ApiConstants.resolveBaseUrl(
        envBaseUrl: '',
        isWeb: true,
        webUri: Uri.parse('https://agrisell.example.com/products/123'),
      );
      expect(url, 'https://agrisell.example.com/api/v1');
    });

    test('normalizes custom apiPrefix on deployed web hosts', () {
      final url = ApiConstants.resolveBaseUrl(
        envBaseUrl: '',
        apiPrefix: 'v2/api/',
        isWeb: true,
        webUri: Uri.parse('https://agrisell.example.com:8443/'),
      );
      expect(url, 'https://agrisell.example.com:8443/v2/api');
    });

    test('uses localhost:8080 for local web dev', () {
      final url = ApiConstants.resolveBaseUrl(
        envBaseUrl: '',
        isWeb: true,
        webUri: Uri.parse('http://localhost:54321/'),
      );
      expect(url, 'http://localhost:8080/api/v1');
    });

    test('uses 10.0.2.2:8080 for Android when no override is configured', () {
      final url = ApiConstants.resolveBaseUrl(
        envBaseUrl: '',
        isWeb: false,
        platform: TargetPlatform.android,
      );
      expect(url, 'http://10.0.2.2:8080/api/v1');
    });

    test('uses localhost:8080 for desktop/iOS when no override is configured', () {
      for (final platform in [
        TargetPlatform.iOS,
        TargetPlatform.windows,
        TargetPlatform.macOS,
        TargetPlatform.linux,
      ]) {
        final url = ApiConstants.resolveBaseUrl(
          envBaseUrl: '',
          isWeb: false,
          platform: platform,
        );
        expect(url, 'http://localhost:8080/api/v1');
      }
    });

    test('runtime setBaseUrl updates ApiClient baseUrl', () {
      ApiConstants.setBaseUrl('https://staging.agrisell.com/api/v1/');
      final client = ApiClient();
      client.refreshBaseUrl();

      expect(ApiConstants.baseUrl, 'https://staging.agrisell.com/api/v1');
      expect(client.dio.options.baseUrl, 'https://staging.agrisell.com/api/v1');
    });

    test('resolveMediaUrl resolves relative upload paths and preserves absolute URLs', () {
      ApiConstants.setBaseUrl('https://api.agrisell.com/api/v1');
      expect(
        ApiConstants.resolveMediaUrl('/uploads/products/apple.jpg'),
        'https://api.agrisell.com/api/v1/uploads/products/apple.jpg',
      );
      expect(
        ApiConstants.resolveMediaUrl('https://cdn.example.com/img.png'),
        'https://cdn.example.com/img.png',
      );
      expect(ApiConstants.isProtectedKycUrl('/uploads/kyc/123'), isTrue);
      expect(ApiConstants.isProtectedKycUrl('/uploads/products/123.jpg'), isFalse);
    });
  });
}
