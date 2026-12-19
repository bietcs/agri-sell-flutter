import 'package:agri_sell/controllers/cart/cart_controller.dart';
import 'package:agri_sell/controllers/wishlist/wishlist_controller.dart';
import 'package:agri_sell/controllers/user_role_controller.dart';
import 'package:agri_sell/services/api/auth_api_service.dart';
import 'package:agri_sell/services/auth/auth_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import '../../controllers/theme_controller.dart';
import '../../theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:agri_sell/services/notifications/notification_service.dart';
import '../widgets/notification_icon.dart';

class HeaderFragment extends StatelessWidget implements PreferredSizeWidget {
  const HeaderFragment({super.key});

  @override
  Widget build(BuildContext context) {
    final double screenWidth = MediaQuery.of(context).size.width;
    final bool isMobile = screenWidth < 768;
    final theme = Theme.of(context);
    // Use try-catch for GetX lookups to prevent fatal crashes if controllers aren't ready
    late ThemeController themeController;
    late CartController cartCtrl;
    late WishlistController wishlistCtrl;

    try {
      themeController = Get.find<ThemeController>();
      cartCtrl = Get.find<CartController>();
      wishlistCtrl = Get.find<WishlistController>();
    } catch (e) {
      return AppBar(
        title: const Text("AgriSell"),
        backgroundColor: theme.cardColor,
      );
    }

    return Container(
      decoration: BoxDecoration(
        gradient: AppColors.headerGradient,
        border: Border(
          bottom: BorderSide(
            color: Colors.white.withValues(alpha: 0.12),
            width: 1,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.primaryDark.withValues(alpha: 0.28),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: SafeArea(
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: isMobile ? 12 : 24,
            vertical: 8,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Mobile drawer trigger
              if (isMobile) ...[
                IconButton(
                  icon: const Icon(Icons.menu_rounded, size: 24, color: Colors.white),
                  onPressed: () => Scaffold.of(context).openDrawer(),
                  tooltip: 'Menu',
                  style: IconButton.styleFrom(
                    padding: const EdgeInsets.all(8),
                    minimumSize: const Size(40, 40),
                  ),
                ),
                const SizedBox(width: 4),
              ],

              // 1. BRAND LOGO & IDENTITY
              Flexible(
                flex: isMobile ? 1 : 0,
                fit: isMobile ? FlexFit.tight : FlexFit.loose,
                child: Align(
                  alignment: Alignment.centerLeft,
                  widthFactor: isMobile ? null : 1,
                  child: InkWell(
                    onTap: () => context.go('/'),
                    borderRadius: BorderRadius.circular(12),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: AppColors.primary.withValues(alpha: 0.3),
                                width: 2,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: AppColors.primary.withValues(alpha: 0.15),
                                  blurRadius: 8,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: ClipOval(
                              child: Image.asset(
                                'assets/images/app-logo.jpg',
                                fit: BoxFit.cover,
                                cacheWidth: 96,
                                cacheHeight: 96,
                                errorBuilder: (_, _, _) => Container(
                                  color: AppColors.primary,
                                  child: const Icon(Icons.eco_rounded, color: Colors.white, size: 22),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Flexible(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text.rich(
                                  TextSpan(
                                    style: TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: isMobile ? 18 : 20,
                                      letterSpacing: -0.5,
                                    ),
                                    children: const [
                                      TextSpan(
                                        text: "Agri",
                                        style: TextStyle(color: Colors.white),
                                      ),
                                      TextSpan(
                                        text: "Sell",
                                        style: TextStyle(color: AppColors.primaryBright),
                                      ),
                                    ],
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                if (!isMobile)
                                  const Text(
                                    "FARM FRESH DIRECT",
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: Color(0xFFBAE6FD),
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 1.2,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              // 2. SEARCH BAR (Desktop & Tablet)
              if (!isMobile) ...[
                SizedBox(width: screenWidth < 1050 ? 12 : 28),
                Expanded(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: 560, minWidth: screenWidth < 900 ? 50 : 100),
                      child: const _HeaderSearchField(),
                    ),
                  ),
                ),
                SizedBox(width: screenWidth < 1050 ? 10 : 20),
              ],

              // 3. ACTION CONTROLS
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Search icon on mobile
                  if (isMobile)
                    IconButton(
                      icon: const Icon(Icons.search_rounded, size: 22, color: Colors.white),
                      onPressed: () => context.push('/search'),
                      tooltip: 'Search Marketplace',
                    ),

                  // Notification & Alert Icons (Protected: only visible when signed in)
                  if (Get.isRegistered<UserRoleController>())
                    Obx(() {
                      final roleCtrl = Get.find<UserRoleController>();
                      final firebaseUser =
                          Firebase.apps.isNotEmpty ? FirebaseAuth.instance.currentUser : null;
                      final bool isLoggedIn =
                          roleCtrl.currentUser.value != null || firebaseUser != null;
                      if (!isLoggedIn) return const SizedBox.shrink();

                      return Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (screenWidth >= 650) const _SoundToggleIcon(),
                          const _DeliveryNotificationIcon(),
                          const NotificationIcon(color: Colors.white),
                        ],
                      );
                    }),

                  // Dark/Light Mode Switch (shown when width permits; also in drawer)
                  if (!isMobile || screenWidth >= 480)
                    Obx(() => IconButton(
                      icon: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 300),
                        child: Icon(
                          themeController.isDarkMode.value
                              ? Icons.light_mode_rounded
                              : Icons.dark_mode_rounded,
                          key: ValueKey(themeController.isDarkMode.value),
                          size: 20,
                          color: themeController.isDarkMode.value
                              ? const Color(0xFFFBBF24)
                              : Colors.white,
                        ),
                      ),
                      tooltip: themeController.isDarkMode.value ? 'Light Mode' : 'Dark Mode',
                      onPressed: () => themeController.toggleTheme(),
                    )),

                  // Wishlist Icon (shown when width permits; also in drawer)
                  if (!isMobile || screenWidth >= 400)
                    Obx(() => _buildIconButtonWithBadge(
                      icon: Icons.favorite_border_rounded,
                      activeIcon: Icons.favorite_rounded,
                      count: wishlistCtrl.wishlistItems.length,
                      badgeColor: Colors.redAccent,
                      iconColor: Colors.white,
                      tooltip: 'Wishlist',
                      onTap: () => context.go('/wishlist'),
                    )),

                  const SizedBox(width: 2),

                  // Cart Icon with Modern Pill Badge
                  Obx(() => _buildIconButtonWithBadge(
                    icon: Icons.shopping_bag_outlined,
                    activeIcon: Icons.shopping_bag_rounded,
                    count: cartCtrl.cartItems.length,
                    badgeColor: AppColors.secondary,
                    iconColor: Colors.white,
                    tooltip: 'Shopping Cart',
                    onTap: () => context.go('/cart'),
                  )),

                  // User Profile or Sign-in (Desktop & Tablet)
                  if (!isMobile) ...[
                    const SizedBox(width: 8),
                    Container(
                      height: 28,
                      width: 1,
                      color: Colors.white.withValues(alpha: 0.22),
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                    ),
                    const SizedBox(width: 4),
                    if (Get.isRegistered<UserRoleController>())
                      Obx(() {
                        final roleCtrl = Get.find<UserRoleController>();
                        final apiUser = roleCtrl.currentUser.value;
                        final firebaseUser =
                            Firebase.apps.isNotEmpty ? FirebaseAuth.instance.currentUser : null;

                        if (apiUser != null || firebaseUser != null) {
                          return _UserProfileDropdown(
                            user: firebaseUser,
                            apiUser: apiUser,
                            firebaseUser: firebaseUser,
                          );
                        } else {
                          return const _UserSignIn();
                        }
                      })
                    else
                      const _UserSignIn(),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Size get preferredSize => const Size.fromHeight(72);

  Widget _buildIconButtonWithBadge({
    required IconData icon,
    required IconData activeIcon,
    required int count,
    required Color badgeColor,
    Color? iconColor,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(8.0),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Icon(
                count > 0 ? activeIcon : icon,
                size: 22,
                color: count > 0 ? (iconColor ?? badgeColor) : iconColor,
              ),
              if (count > 0)
                Positioned(
                  right: -6,
                  top: -5,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                    decoration: BoxDecoration(
                      color: badgeColor,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.white, width: 1.5),
                      boxShadow: [
                        BoxShadow(
                          color: badgeColor.withValues(alpha: 0.4),
                          blurRadius: 4,
                          offset: const Offset(0, 1),
                        ),
                      ],
                    ),
                    constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                    child: Text(
                      count > 99 ? '99+' : '$count',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                        height: 1,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeaderSearchField extends StatelessWidget {
  const _HeaderSearchField();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bool isDark = theme.brightness == Brightness.dark;

    return InkWell(
      onTap: () => context.push('/search'),
      borderRadius: BorderRadius.circular(14),
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: isDark ? 0.12 : 0.16),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.24),
            width: 1,
          ),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.search_rounded,
              size: 20,
              color: Color(0xFF93C5FD),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                "Search fresh crops, seeds, organic grains, fertilizers...",
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.88),
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            if (MediaQuery.of(context).size.width >= 950)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Text(
                  "Ctrl + K",
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _UserSignIn extends StatelessWidget {
  const _UserSignIn();

  @override
  Widget build(BuildContext context) {
    final double screenWidth = MediaQuery.of(context).size.width;
    final bool isCompact = screenWidth < 1050;

    if (isCompact) {
      return IconButton(
        icon: const Icon(Icons.login_rounded, size: 22),
        tooltip: 'Sign In',
        color: Colors.white,
        onPressed: () async {
          final String currentRoute = GoRouterState.of(context).uri.toString();
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString('auth_redirect_path', currentRoute);
          if (context.mounted) {
            context.go('/login', extra: currentRoute);
          }
        },
      );
    }

    return ElevatedButton.icon(
      onPressed: () async {
        final String currentRoute = GoRouterState.of(context).uri.toString();
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('auth_redirect_path', currentRoute);

        if (context.mounted) {
          context.go('/login', extra: currentRoute);
        }
      },
      style: ElevatedButton.styleFrom(
        backgroundColor: Colors.white,
        foregroundColor: AppColors.primaryDark,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        elevation: 0,
      ),
      icon: const Icon(Icons.person_outline_rounded, size: 18),
      label: const Text(
        'Sign In',
        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
      ),
    );
  }
}

class _UserProfileDropdown extends StatelessWidget {
  final User? user;
  final Map<String, dynamic>? apiUser;
  final User? firebaseUser;

  const _UserProfileDropdown({
    this.user,
    this.apiUser,
    this.firebaseUser,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bool isWide = MediaQuery.of(context).size.width >= 900;
    final roleCtrl = Get.find<UserRoleController>();

    final effectiveFirebaseUser = firebaseUser ?? user;
    final String displayName = apiUser?['full_name']?.toString() ??
        apiUser?['fullName']?.toString() ??
        apiUser?['name']?.toString() ??
        apiUser?['email']?.toString() ??
        effectiveFirebaseUser?.displayName ??
        "Farmer";

    final String? photoUrl = apiUser?['avatar_url']?.toString() ??
        apiUser?['profile_pic']?.toString() ??
        effectiveFirebaseUser?.photoURL;

    return Obx(() {
      final bool isSeller = roleCtrl.isSeller.value;
      final bool isPartner = roleCtrl.isDeliveryPartner.value;
      final bool isAdmin = roleCtrl.isAdmin.value;

      return PopupMenuButton<String>(
        offset: const Offset(0, 48),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: theme.dividerColor.withValues(alpha: 0.6)),
        ),
        elevation: 6,
        onSelected: (value) async {
          if (value == 'profile') {
            context.go('/profile');
          } else if (value == 'logout') {
            await AuthApiService().logout();
            await AuthService().signOut();
            await roleCtrl.refreshRoles();
          }
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircleAvatar(
                radius: 15,
                backgroundColor: AppColors.primaryBright.withValues(alpha: 0.28),
                backgroundImage: photoUrl != null ? NetworkImage(photoUrl) : null,
                child: photoUrl == null
                    ? Text(
                        displayName.isNotEmpty ? displayName[0].toUpperCase() : 'U',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      )
                    : null,
              ),
              if (isWide) ...[
                const SizedBox(width: 8),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 110),
                  child: Text(
                    displayName,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 18,
                  color: Colors.white70,
                ),
              ],
            ],
          ),
        ),
        itemBuilder: (context) => [
          // Header inside dropdown
          PopupMenuItem<String>(
            enabled: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  displayName,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: theme.textTheme.bodyLarge?.color,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: theme.brightness == Brightness.dark
                            ? AppColors.primary.withValues(alpha: 0.22)
                            : AppColors.primaryLight,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        roleCtrl.displayRoleLabel,
                        style: TextStyle(
                          color: theme.brightness == Brightness.dark
                              ? AppColors.primaryBright
                              : AppColors.primaryDark,
                          fontSize: 10.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                const Divider(),
              ],
            ),
          ),
          PopupMenuItem<String>(
            value: 'buyerDashboard',
            onTap: () {
              roleCtrl.setActiveRole('buyer');
              context.go('/buyerDashboard');
            },
            child: Row(
              children: [
                const Icon(Icons.dashboard_rounded, size: 19, color: AppColors.primary),
                const SizedBox(width: 12),
                Text("Buyer Dashboard", style: theme.textTheme.bodyMedium),
              ],
            ),
          ),
          PopupMenuItem<String>(
            value: 'profile',
            child: Row(
              children: [
                const Icon(Icons.person_outline_rounded, size: 19),
                const SizedBox(width: 12),
                Text("My Profile", style: theme.textTheme.bodyMedium),
              ],
            ),
          ),
          if (!isSeller)
            PopupMenuItem<String>(
              value: 'becomeSeller',
              onTap: () => context.go('/becomeSeller'),
              child: Row(
                children: [
                  Icon(
                    roleCtrl.hasAppliedToBeSeller.value
                        ? Icons.hourglass_empty_rounded
                        : Icons.storefront_outlined,
                    size: 19,
                    color: roleCtrl.hasAppliedToBeSeller.value ? Colors.orange : AppColors.primary,
                  ),
                  const SizedBox(width: 12),
                  Text(
                    roleCtrl.hasAppliedToBeSeller.value ? "Application Status" : "Become Seller",
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: roleCtrl.hasAppliedToBeSeller.value ? Colors.orange : null,
                      fontWeight: roleCtrl.hasAppliedToBeSeller.value ? FontWeight.bold : null,
                    ),
                  ),
                ],
              ),
            ),
          if (isSeller) ...[
            PopupMenuItem<String>(
              value: 'sellerDashboard',
              onTap: () {
                roleCtrl.setActiveRole('seller');
                context.go('/sellerDashboard');
              },
              child: Row(
                children: [
                  const Icon(Icons.storefront_rounded, size: 19, color: AppColors.success),
                  const SizedBox(width: 12),
                  Text("Seller Dashboard", style: theme.textTheme.bodyMedium),
                ],
              ),
            ),
            PopupMenuItem<String>(
              value: 'addProduct',
              onTap: () => context.push('/addProduct'),
              child: Row(
                children: [
                  const Icon(Icons.add_business_rounded, size: 19, color: AppColors.primary),
                  const SizedBox(width: 12),
                  Text("Add Product", style: theme.textTheme.bodyMedium),
                ],
              ),
            ),
            PopupMenuItem<String>(
              value: 'sellerProducts',
              onTap: () => context.push('/sellerProducts'),
              child: Row(
                children: [
                  const Icon(Icons.inventory_2_outlined, size: 19),
                  const SizedBox(width: 12),
                  Text("My Products", style: theme.textTheme.bodyMedium),
                ],
              ),
            ),
          ],
          if (!isPartner && roleCtrl.hasAppliedToBeDeliveryPartner.value)
            PopupMenuItem<String>(
              value: 'deliveryStatus',
              onTap: () => context.go('/becomeDeliveryPartner'),
              child: Row(
                children: [
                  const Icon(Icons.hourglass_empty_rounded, size: 19, color: Colors.orange),
                  const SizedBox(width: 12),
                  Text(
                    "Delivery App Status",
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: Colors.orange,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          if (isPartner)
            PopupMenuItem<String>(
              value: 'deliveryDashboard',
              onTap: () {
                roleCtrl.setActiveRole('delivery_partner');
                context.go('/deliveryDashboard');
              },
              child: Row(
                children: [
                  const Icon(Icons.dashboard_customize_outlined, size: 19, color: Colors.orange),
                  const SizedBox(width: 12),
                  Text("Delivery Dashboard", style: theme.textTheme.bodyMedium),
                ],
              ),
            ),
          PopupMenuItem<String>(
            value: 'myOrders',
            onTap: () => context.go('/myOrder'),
            child: Row(
              children: [
                const Icon(Icons.shopping_bag_outlined, size: 19),
                const SizedBox(width: 12),
                Text("My Orders", style: theme.textTheme.bodyMedium),
              ],
            ),
          ),
          PopupMenuItem<String>(
            value: 'settings',
            onTap: () => context.go('/settings'),
            child: Row(
              children: [
                const Icon(Icons.settings_outlined, size: 19),
                const SizedBox(width: 12),
                Text("Settings", style: theme.textTheme.bodyMedium),
              ],
            ),
          ),
          if (isAdmin)
            PopupMenuItem<String>(
              value: 'adminDashboard',
              onTap: () {
                roleCtrl.setActiveRole('admin');
                context.go('/admin');
              },
              child: Row(
                children: [
                  const Icon(Icons.admin_panel_settings_outlined, size: 19, color: Colors.blueAccent),
                  const SizedBox(width: 12),
                  Text("Admin Panel", style: theme.textTheme.bodyMedium),
                ],
              ),
            ),
          const PopupMenuDivider(),
          PopupMenuItem<String>(
            value: 'logout',
            child: Row(
              children: [
                const Icon(Icons.logout_rounded, size: 19, color: Colors.redAccent),
                const SizedBox(width: 12),
                const Text(
                  "Logout",
                  style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
        ],
      );
    });
  }
}

/// Bike icon + badge shown only to delivery partners.
class _DeliveryNotificationIcon extends StatelessWidget {
  const _DeliveryNotificationIcon();

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<UserRoleController>();
    return Obx(() {
      if (!ctrl.isDeliveryPartner.value) return const SizedBox.shrink();
      final count = ctrl.pendingOrderCount.value;
      return Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          IconButton(
            icon: const Icon(Icons.two_wheeler_rounded, color: Colors.orange, size: 24),
            onPressed: () => context.go('/deliveryFeed'),
            tooltip: 'Delivery Feed',
          ),
          if (count > 0)
            Positioned(
              right: 6,
              top: 6,
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: const BoxDecoration(color: Colors.red, shape: BoxShape.circle),
                child: Text(
                  '$count',
                  style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold),
                ),
              ),
            ),
        ],
      );
    });
  }
}

/// Sound toggle shown only to delivery partners.
class _SoundToggleIcon extends StatelessWidget {
  const _SoundToggleIcon();

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<UserRoleController>();
    return Obx(() {
      if (!ctrl.isDeliveryPartner.value) return const SizedBox.shrink();
      return ValueListenableBuilder<bool>(
        valueListenable: AppNotificationService().isMuted,
        builder: (context, isMuted, child) {
          return Tooltip(
            message: isMuted ? 'Enable Order Alerts' : 'Alerts Enabled',
            child: IconButton(
              icon: Icon(
                isMuted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
                color: isMuted ? Colors.white60 : AppColors.primaryBright,
                size: 20,
              ),
              onPressed: () {
                if (isMuted) {
                  AppNotificationService().enableAudio();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('🔊 Audio alerts enabled! You will hear a bell for new orders.'),
                      duration: Duration(seconds: 3),
                    ),
                  );
                } else {
                  AppNotificationService().isMuted.value = true;
                }
              },
            ),
          );
        },
      );
    });
  }
}
