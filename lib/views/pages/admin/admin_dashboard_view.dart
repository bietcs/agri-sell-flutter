import 'package:agri_sell/views/pages/admin/admin_overview_tab.dart';
import 'package:agri_sell/views/pages/admin/admin_sellers_tab.dart';
import 'package:agri_sell/views/pages/admin/admin_delivery_tab.dart';
import 'package:agri_sell/views/pages/admin/admin_orders_tab.dart';
import 'package:agri_sell/views/pages/admin/admin_categories_tab.dart';
import 'package:agri_sell/controllers/user_role_controller.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';

class AdminDashboardView extends StatefulWidget {
  const AdminDashboardView({super.key});

  @override
  State<AdminDashboardView> createState() => _AdminDashboardViewState();
}

class _AdminDashboardViewState extends State<AdminDashboardView> with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 5, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final roleCtrl = Get.find<UserRoleController>();

    return Obx(() {
      if (!roleCtrl.isAdmin.value) {
        return Scaffold(
          backgroundColor: theme.scaffoldBackgroundColor,
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.shield_outlined, size: 72, color: Colors.orangeAccent),
                  const SizedBox(height: 16),
                  const Text(
                    "Admin Privileges Required",
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    "You must have administrator privileges to access this page.",
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.grey, fontSize: 14),
                  ),
                  const SizedBox(height: 24),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                    ),
                    onPressed: () => context.go('/'),
                    icon: const Icon(Icons.home),
                    label: const Text("Go to Home"),
                  ),
                ],
              ),
            ),
          ),
        );
      }

      return Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        appBar: AppBar(
          title: const Text('Admin Dashboard', style: TextStyle(fontWeight: FontWeight.bold)),
          centerTitle: true,
          elevation: 0,
          bottom: TabBar(
            controller: _tabController,
            isScrollable: true,
            tabs: const [
              Tab(icon: Icon(Icons.dashboard_rounded), text: "Overview"),
              Tab(icon: Icon(Icons.store), text: "Sellers"),
              Tab(icon: Icon(Icons.two_wheeler), text: "Delivery"),
              Tab(icon: Icon(Icons.receipt_long), text: "Orders"),
              Tab(icon: Icon(Icons.category), text: "Categories"),
            ],
            indicatorColor: Colors.blueAccent,
            labelColor: Colors.blueAccent,
            unselectedLabelColor: Colors.grey,
          ),
        ),
        body: TabBarView(
          controller: _tabController,
          children: [
            AdminOverviewTab(onSelectTab: (index) => _tabController.animateTo(index)),
            const AdminSellersTab(),
            const AdminDeliveryTab(),
            const AdminOrdersTab(),
            const AdminCategoriesTab(),
          ],
        ),
      );
    });
  }
}
