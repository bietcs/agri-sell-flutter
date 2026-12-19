import 'package:shared_preferences/shared_preferences.dart';

class RememberMePrefs {
  static const String _keyRememberMe = "remember_me";
  static const String _keySavedPhone = "saved_phone";

  // Save preferences
  static Future<void> savePreferences(bool value, String phone) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyRememberMe, value);
    if (value) {
      await prefs.setString(_keySavedPhone, phone);
    } else {
      await prefs.remove(_keySavedPhone);
    }
  }

  // Load preferences
  static Future<Map<String, dynamic>> getPreferences() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    return {
      'rememberMe': prefs.getBool(_keyRememberMe) ?? false,
      'phone': prefs.getString(_keySavedPhone) ?? "",
    };
  }
}