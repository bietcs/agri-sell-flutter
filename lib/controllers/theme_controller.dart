import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:agri_sell/services/theme_service.dart';

class ThemeController extends GetxController {
  static const String _prefKey = 'is_dark_mode';

  // Default to Light Mode with fresh light-green produce palette
  var isDarkMode = false.obs;

  @override
  void onInit() {
    super.onInit();
    _loadThemePreference();
  }

  Future<void> _loadThemePreference() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getBool(_prefKey);
      if (saved != null && saved != isDarkMode.value) {
        isDarkMode.value = saved;
        Get.changeThemeMode(saved ? ThemeMode.dark : ThemeMode.light);
      }
    } catch (_) {}
  }

  Future<void> toggleTheme() async {
    isDarkMode.value = !isDarkMode.value;
    Get.changeTheme(
      isDarkMode.value ? ThemeService.darkTheme : ThemeService.lightTheme,
    );
    Get.changeThemeMode(isDarkMode.value ? ThemeMode.dark : ThemeMode.light);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefKey, isDarkMode.value);
    } catch (_) {}
  }
}
