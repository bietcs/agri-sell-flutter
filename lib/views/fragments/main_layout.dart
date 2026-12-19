import 'package:flutter/material.dart';
import 'package:agri_sell/views/fragments/bottom_nav_fragment.dart';
import 'package:agri_sell/views/fragments/header.dart';
import 'package:agri_sell/views/fragments/sidebar.dart';

class MainLayout extends StatelessWidget {
  final Widget child; // Dynamic page content (Home, Contact Us, etc.)

  const MainLayout({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final double screenWidth = MediaQuery.of(context).size.width;
    final bool isMobile = screenWidth < 800;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: const HeaderFragment(),
      // Drawer on mobile/tablet to access full sidebar links
      drawer: isMobile ? const Drawer(child: SidebarFragment(forceExpanded: true)) : null,
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        bottom: true,
        child: Row(
          children: [
            if (!isMobile) const SidebarFragment(), // Desktop Left Sidebar
            Expanded(
              child: child, // Dynamic main content
            ),
          ],
        ),
      ),
      bottomNavigationBar: isMobile ? const BottomNavFragment() : null,
    );
  }
}
