import 'package:dio/browser.dart';
import 'package:dio/dio.dart';

/// Enables browser credentials (`HttpOnly` cookies) for same-origin and CORS API requests.
void configurePlatformHttpClient(Dio dio) {
  dio.httpClientAdapter = BrowserHttpClientAdapter(withCredentials: true);
}
