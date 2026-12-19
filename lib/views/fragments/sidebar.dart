import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:agri_sell/controllers/user_role_controller.dart' as agri_sell_role_ctrl;
import 'package:agri_sell/controllers/cart/cart_controller.dart';
import 'package:agri_sell/controllers/wishlist/wishlist_controller.dart';
import 'package:agri_sell/theme/app_theme.dart';

class SidebarController extends GetxController {
  static SidebarController get to {
    if (!Get.isRegistered<SidebarController>()) {
      return Get.put(SidebarController(), permanent: true);
    }
    return Get.find<SidebarController>();
  }

  final RxBool isCollapsed = false.obs;

  @override
  void onInit() {
    super.onInit();
    _loadState();
  }

  Future<void> _loadState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      isCollapsed.value = prefs.getBool('desktop_sidebar_collapsed') ?? false;
    } catch (_) {}
  }

  Future<void> toggleCollapse() async {
    isCollapsed.value = !isCollapsed.value;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('desktop_sidebar_collapsed', isCollapsed.value);
    } catch (_) {}
  }
}

class SidebarFragment extends StatelessWidget {
  final bool forceExpanded;
  const SidebarFragment({super.key, this.forceExpanded = false});

  @override
  Widget build(BuildContext context) {
    final String location = GoRouterState.of(context).uri.toString();
    final theme = Theme.of(context);
    final sidebarCtrl = SidebarController.to;

    // Safely get controllers
    CartController? cartCtrl;
    WishlistController? wishlistCtrl;
    try {
      cartCtrl = Get.find<CartController>();
    } catch (_) {}
    try {
      wishlistCtrl = Get.find<WishlistController>();
    } catch (_) {}

    Widget buildSidebarContent(bool collapsed) {
      return AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeInOut,
        width: collapsed ? 76 : 260,
        decoration: BoxDecoration(
          color: theme.cardColor,
          border: Border(
            right: BorderSide(
              color: theme.dividerColor.withValues(alpha: 0.6),
              width: 1,
            ),
          ),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            // Keep compact icon-only layout while AnimatedContainer is below expanded width
            final bool showCollapsed = collapsed || constraints.maxWidth < 210;

            return ClipRect(
              child: SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: IntrinsicHeight(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _SidebarHeader(
                          isCollapsed: showCollapsed,
                          onToggle: forceExpanded
                              ? () => Navigator.of(context).maybePop()
                              : sidebarCtrl.toggleCollapse,
                          isDrawer: forceExpanded,
                        ),
                        const SizedBox(height: 8),

                        // SECTION 1: MARKETPLACE
                        _SectionHeader(title: "MARKETPLACE", isCollapsed: showCollapsed),
                        _SidebarItem(
                          icon: Icons.storefront_rounded,
                          label: "Home & Harvest",
                          path: '/',
                          isActive: location == '/',
                          isCollapsed: showCollapsed,
                        ),
                        _SidebarItem(
                          icon: Icons.grid_view_rounded,
                          label: "Browse All Crops",
                          path: '/Shopping',
                          isActive: location == '/Shopping',
                          isCollapsed: showCollapsed,
                        ),
                        _SidebarItem(
                          icon: Icons.search_rounded,
                          label: "Search & Filters",
                          path: '/search',
                          isActive: location == '/search',
                          isCollapsed: showCollapsed,
                        ),

                        const SizedBox(height: 12),

                        // SECTION 2: MY ORDERS & SAVED
                        _SectionHeader(title: "MY SHOPPING", isCollapsed: showCollapsed),
                        if (Get.isRegistered<agri_sell_role_ctrl.UserRoleController>())
                          Obx(() {
                            final roleCtrl = Get.find<agri_sell_role_ctrl.UserRoleController>();
                            final bool isLoggedIn = roleCtrl.currentUser.value != null;
                            if (!isLoggedIn) return const SizedBox.shrink();

                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _SidebarItem(
                                  icon: Icons.dashboard_rounded,
                                  label: "Buyer Dashboard",
                                  path: '/buyerDashboard',
                                  isActive: location == '/buyerDashboard',
                                  isCollapsed: showCollapsed,
                                ),
                                _SidebarItem(
                                  icon: Icons.receipt_long_rounded,
                                  label: "My Orders",
                                  path: '/myOrder',
                                  isActive: location == '/myOrder',
                                  isCollapsed: showCollapsed,
                                ),
                              ],
                            );
                          }),
                        _SidebarItem(
                          icon: Icons.favorite_rounded,
                          label: "Wishlist",
                          path: '/wishlist',
                          isActive: location == '/wishlist',
                          isCollapsed: showCollapsed,
                          badge: wishlistCtrl != null
                              ? Obx(() => _buildBadge(wishlistCtrl!.wishlistItems.length, Colors.redAccent, showCollapsed))
                              : null,
                        ),
                        _SidebarItem(
                          icon: Icons.shopping_bag_rounded,
                          label: "Shopping Cart",
                          path: '/cart',
                          isActive: location == '/cart',
                          isCollapsed: showCollapsed,
                          badge: cartCtrl != null
                              ? Obx(() => _buildBadge(cartCtrl!.cartItems.length, AppColors.primary, showCollapsed))
                              : null,
                        ),

                        // SECTION 3: PARTNER & HUBS (Only accessible and visible after sign in)
                        if (Get.isRegistered<agri_sell_role_ctrl.UserRoleController>())
                          Obx(() {
                            final roleCtrl = Get.find<agri_sell_role_ctrl.UserRoleController>();
                            final bool isLoggedIn = roleCtrl.currentUser.value != null;
                            if (!isLoggedIn) return const SizedBox.shrink();

                          final bool isSeller = roleCtrl.isSeller.value;
                          final bool isPartner = roleCtrl.isDeliveryPartner.value;
                          final bool isAdmin = roleCtrl.isAdmin.value;

                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const SizedBox(height: 12),
                              _SectionHeader(title: "PARTNER PORTALS", isCollapsed: showCollapsed),
                              if (isSeller) ...[
                                _SidebarItem(
                                  icon: Icons.storefront_rounded,
                                  label: "Seller Dashboard",
                                  path: '/sellerDashboard',
                                  isActive: location == '/sellerDashboard',
                                  isCollapsed: showCollapsed,
                                ),
                                _SidebarItem(
                                  icon: Icons.receipt_long_rounded,
                                  label: "Seller Orders List",
                                  path: '/sellerOrders',
                                  isActive: location == '/sellerOrders',
                                  isCollapsed: showCollapsed,
                                ),
                                _SidebarItem(
                                  icon: Icons.add_circle_outline_rounded,
                                  label: "Add Product",
                                  path: '/addProduct',
                                  isActive: location == '/addProduct',
                                  isCollapsed: showCollapsed,
                                ),
                                _SidebarItem(
                                  icon: Icons.inventory_2_rounded,
                                  label: "My Products",
                                  path: '/sellerProducts',
                                  isActive: location == '/sellerProducts',
                                  isCollapsed: showCollapsed,
                                ),
                              ] else ...[
                                _SidebarItem(
                                  icon: Icons.store_rounded,
                                  label: roleCtrl.hasAppliedToBeSeller.value
                                      ? "Seller Status"
                                      : "Become a Seller",
                                  path: '/becomeSeller',
                                  isActive: location == '/becomeSeller',
                                  isCollapsed: showCollapsed,
                                ),
                              ],
                              if (isPartner) ...[
                                _SidebarItem(
                                  icon: Icons.two_wheeler_rounded,
                                  label: "Delivery Feed",
                                  path: '/deliveryFeed',
                                  isActive: location == '/deliveryFeed',
                                  isCollapsed: showCollapsed,
                                  badge: Obx(() {
                                    final count = roleCtrl.pendingOrderCount.value;
                                    return count > 0 ? _buildBadge(count, Colors.orange, showCollapsed) : const SizedBox.shrink();
                                  }),
                                ),
                                _SidebarItem(
                                  icon: Icons.local_shipping_rounded,
                                  label: "Active Deliveries",
                                  path: '/activeDeliveries',
                                  isActive: location == '/activeDeliveries',
                                  isCollapsed: showCollapsed,
                                ),
                                _SidebarItem(
                                  icon: Icons.assignment_outlined,
                                  label: "Delivery Details",
                                  path: '/acceptOrderDetails',
                                  isActive: location == '/acceptOrderDetails' || location == '/acceptDeliveryOrder',
                                  isCollapsed: showCollapsed,
                                ),
                                _SidebarItem(
                                  icon: Icons.dashboard_customize_rounded,
                                  label: "Delivery Dashboard",
                                  path: '/deliveryDashboard',
                                  isActive: location == '/deliveryDashboard',
                                  isCollapsed: showCollapsed,
                                ),
                              ] else ...[
                                _SidebarItem(
                                  icon: roleCtrl.hasAppliedToBeDeliveryPartner.value
                                      ? Icons.hourglass_bottom_rounded
                                      : Icons.pedal_bike_rounded,
                                  label: roleCtrl.hasAppliedToBeDeliveryPartner.value
                                      ? "Delivery Status"
                                      : "Become Delivery Partner",
                                  path: '/becomeDeliveryPartner',
                                  isActive: location == '/becomeDeliveryPartner',
                                  isCollapsed: showCollapsed,
                                ),
                              ],
                              if (isAdmin)
                                _SidebarItem(
                                  icon: Icons.admin_panel_settings_rounded,
                                  label: "Admin Panel",
                                  path: '/admin',
                                  isActive: location == '/admin',
                                  isCollapsed: showCollapsed,
                                ),
                            ],
                          );
                        }),

                        const SizedBox(height: 12),

                        // SECTION 4: SUPPORT
                        _SectionHeader(title: "HELP & SUPPORT", isCollapsed: showCollapsed),
                        _SidebarItem(
                          icon: Icons.headset_mic_rounded,
                          label: "Contact Support",
                          path: '/contact',
                          isActive: location == '/contact',
                          isCollapsed: showCollapsed,
                        ),

                        const Spacer(),
                        if (!forceExpanded)
                          _SidebarFooter(
                            isCollapsed: showCollapsed,
                            onToggle: sidebarCtrl.toggleCollapse,
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      );
    }

    if (forceExpanded) {
      return buildSidebarContent(false);
    }

    return Obx(() => buildSidebarContent(sidebarCtrl.isCollapsed.value));
  }

  Widget _buildBadge(int count, Color color, bool isCollapsed) {
    if (count <= 0) return const SizedBox.shrink();
    if (isCollapsed) {
      return Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      );
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        '$count',
        style: const TextStyle(
          color: Colors.white,
          fontSize: 10,
          fontWeight: FontWeight.bold,
          height: 1,
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final bool isCollapsed;
  const _SectionHeader({required this.title, required this.isCollapsed});

  @override
  Widget build(BuildContext context) {
    if (isCollapsed) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 16),
        child: Divider(
          height: 8,
          thickness: 1,
          color: Theme.of(context).dividerColor.withValues(alpha: 0.25),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 6),
      child: Text(
        title,
        style: TextStyle(
          color: Theme.of(context).textTheme.bodySmall?.color,
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.1,
        ),
      ),
    );
  }
}

class _SidebarItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final String path;
  final bool isActive;
  final bool isCollapsed;
  final Widget? badge;

  const _SidebarItem({
    required this.icon,
    required this.label,
    required this.path,
    required this.isActive,
    required this.isCollapsed,
    this.badge,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final Color? unselectedColor = theme.textTheme.bodyMedium?.color?.withValues(alpha: 0.9);
    const Color activeColor = Colors.white;

    final content = AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      padding: EdgeInsets.symmetric(
        horizontal: isCollapsed ? 0 : 14,
        vertical: 10,
      ),
      decoration: BoxDecoration(
        gradient: isActive ? AppColors.buttonGradient : null,
        color: isActive ? null : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        boxShadow: isActive
            ? [
                BoxShadow(
                  color: AppColors.primary.withValues(alpha: 0.28),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ]
            : null,
      ),
      child: isCollapsed
          ? Center(
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Icon(
                    icon,
                    color: isActive ? activeColor : unselectedColor,
                    size: 22,
                  ),
                  if (badge != null)
                    Positioned(
                      right: -3,
                      top: -3,
                      child: badge!,
                    ),
                ],
              ),
            )
          : Row(
              children: [
                Icon(
                  icon,
                  color: isActive ? activeColor : unselectedColor,
                  size: 20,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    label,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: isActive ? activeColor : unselectedColor,
                      fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                      fontSize: 13.5,
                    ),
                  ),
                ),
                if (badge != null) ...[
                  const SizedBox(width: 6),
                  badge!,
                ],
                if (isActive && badge == null) ...[
                  const SizedBox(width: 6),
                  Container(
                    width: 5,
                    height: 5,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                  ),
                ],
              ],
            ),
    );

    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: isCollapsed ? 8 : 14,
        vertical: 2,
      ),
      child: Tooltip(
        message: isCollapsed ? label : '',
        waitDuration: const Duration(milliseconds: 300),
        child: InkWell(
          onTap: () {
            if (path.isNotEmpty) {
              context.go(path);
            }
          },
          borderRadius: BorderRadius.circular(12),
          child: content,
        ),
      ),
    );
  }
}

class _SidebarHeader extends StatelessWidget {
  final bool isCollapsed;
  final VoidCallback onToggle;
  final bool isDrawer;

  const _SidebarHeader({
    required this.isCollapsed,
    required this.onToggle,
    this.isDrawer = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: EdgeInsets.fromLTRB(isCollapsed ? 12 : 18, 18, isCollapsed ? 12 : 14, 14),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: theme.dividerColor.withValues(alpha: 0.6),
            width: 1,
          ),
        ),
      ),
      child: Row(
        mainAxisAlignment: isCollapsed ? MainAxisAlignment.center : MainAxisAlignment.spaceBetween,
        children: [
          if (!isCollapsed)
            Expanded(
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      gradient: AppColors.primaryGradient,
                      borderRadius: BorderRadius.circular(10),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.primary.withValues(alpha: 0.25),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: const Icon(Icons.eco_rounded, color: Colors.white, size: 20),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "AgriSell Hub",
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: theme.textTheme.titleMedium?.color,
                            fontWeight: FontWeight.w900,
                            fontSize: 15,
                            letterSpacing: -0.3,
                          ),
                        ),
                        Text(
                          "Direct Farmer Market",
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: theme.textTheme.bodySmall?.color,
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          IconButton(
            icon: Icon(
              isDrawer
                  ? Icons.close_rounded
                  : (isCollapsed ? Icons.menu_rounded : Icons.menu_open_rounded),
              size: 22,
              color: AppColors.primary,
            ),
            tooltip: isDrawer
                ? "Close menu"
                : (isCollapsed ? "Expand sidebar" : "Collapse sidebar"),
            onPressed: onToggle,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
          ),
        ],
      ),
    );
  }
}

class _SidebarFooter extends StatelessWidget {
  final bool isCollapsed;
  final VoidCallback onToggle;

  const _SidebarFooter({required this.isCollapsed, required this.onToggle});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (isCollapsed) {
      return Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(
              color: theme.dividerColor.withValues(alpha: 0.6),
              width: 1,
            ),
          ),
        ),
        child: Center(
          child: Tooltip(
            message: "Expand sidebar",
            child: InkWell(
              onTap: onToggle,
              borderRadius: BorderRadius.circular(8),
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.keyboard_double_arrow_right_rounded, size: 18, color: AppColors.primary),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(18.0),
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(
            color: theme.dividerColor.withValues(alpha: 0.6),
            width: 1,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                  color: AppColors.primary,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  "100% Quality Verified",
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: theme.textTheme.bodyMedium?.color,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            "v2.0 • AgriSell Platform",
            style: TextStyle(
              color: theme.textTheme.bodySmall?.color,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}
