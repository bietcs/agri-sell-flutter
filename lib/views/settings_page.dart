import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../controllers/theme_controller.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final themeController = Get.find<ThemeController>();
    final bool isDesktop = MediaQuery.of(context).size.width >= 600;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text("Settings"),
        backgroundColor: theme.cardColor,
        elevation: 0,
      ),
      body: Center(
        child: Container(
          constraints: BoxConstraints(maxWidth: isDesktop ? 800 : double.infinity),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _buildSectionHeader("App Appearance"),
              _buildSettingCard(
                child: Obx(() => ListTile(
                  leading: const Icon(Icons.dark_mode_outlined),
                  title: const Text("Dark Mode"),
                  subtitle: const Text("Switch between light and dark themes"),
                  trailing: Switch(
                    value: themeController.isDarkMode.value,
                    onChanged: (val) => themeController.toggleTheme(),
                  ),
                )),
              ),
              const SizedBox(height: 24),
              _buildSectionHeader("Agri-Alerts Configuration"),
              _buildSettingCard(
                child: Column(
                  children: [
                    _buildToggleTile(
                      icon: Icons.water_drop_outlined,
                      title: "Moisture Alerts",
                      subtitle: "Notify when soil moisture is below 20%",
                      initialValue: true,
                    ),
                    const Divider(height: 1),
                    _buildToggleTile(
                      icon: Icons.grass_outlined,
                      title: "Biomass Reports",
                      subtitle: "Weekly AI pasture growth predictions",
                      initialValue: true,
                    ),
                    const Divider(height: 1),
                    _buildToggleTile(
                      icon: Icons.sensors_off_outlined,
                      title: "Sensor Offline Alerts",
                      subtitle: "Instant alerts if hardware loses connectivity",
                      initialValue: false,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              _buildSectionHeader("Account & Security"),
              _buildSettingCard(
                child: ListTile(
                  leading: const Icon(Icons.lock_outline),
                  title: const Text("Change Password"),
                  trailing: const Icon(Icons.chevron_right, size: 20),
                  onTap: () {},
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        title.toUpperCase(),
        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.grey, letterSpacing: 1.1),
      ),
    );
  }

  Widget _buildSettingCard({required Widget child}) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: child,
    );
  }

  Widget _buildToggleTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool initialValue,
  }) {
    return Material(
      color: Colors.transparent,
      child: ListTile(
        leading: Icon(icon, size: 22),
        title: Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
        subtitle: Text(subtitle, style: const TextStyle(fontSize: 12)),
        trailing: Switch(
          value: initialValue,
          onChanged: (val) {}, // Hook this up to a SettingsController later
        ),
      ),
    );
  }
}