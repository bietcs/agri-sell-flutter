import 'dart:js_interop';
import 'dart:js_interop_unsafe';

/// Reads optional runtime API base URL from `window.APP_CONFIG.apiBaseUrl`
/// defined in `web/config.js`.
String? readWebRuntimeApiBaseUrl() {
  final appConfig = globalContext['APP_CONFIG'];
  if (appConfig == null || !appConfig.isA<JSObject>()) return null;

  final rawUrl = (appConfig as JSObject)['apiBaseUrl'];
  if (rawUrl == null || !rawUrl.isA<JSString>()) return null;

  final value = (rawUrl as JSString).toDart.trim();
  return value.isEmpty ? null : value;
}
