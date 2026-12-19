import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:get/get.dart';
import 'package:agri_sell/controllers/cart/cart_controller.dart';
import 'package:agri_sell/controllers/wishlist/wishlist_controller.dart';
import 'package:agri_sell/theme/app_theme.dart';

class BottomNavFragment extends StatelessWidget {
  const BottomNavFragment({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final String location = GoRouterState.of(context).uri.toString();

    // Map current route to an active index
    int activeIndex = 0;
    if (location == '/' || location.startsWith('/Shopping')) {
      activeIndex = 0;
    } else if (location.startsWith('/search')) {
      activeIndex = 1;
    } else if (location.startsWith('/wishlist')) {
      activeIndex = 2;
    } else if (location.startsWith('/cart')) {
      activeIndex = 3;
    } else if (location.startsWith('/profile') || location.startsWith('/settings')) {
      activeIndex = 4;
    }

    // Try finding controllers for badge counters safely
    CartController? cartCtrl;
    WishlistController? wishlistCtrl;
    try {
      cartCtrl = Get.find<CartController>();
    } catch (_) {}
    try {
      wishlistCtrl = Get.find<WishlistController>();
    } catch (_) {}

    return Container(
      decoration: BoxDecoration(
        color: theme.cardColor,
        border: Border(
          top: BorderSide(
            color: theme.dividerColor.withValues(alpha: 0.6),
            width: 1,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.06),
            blurRadius: 16,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Container(
          height: 64,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildNavItem(
                context: context,
                index: 0,
                activeIndex: activeIndex,
                icon: Icons.storefront_outlined,
                activeIcon: Icons.storefront_rounded,
                label: "Shop",
                onTap: () => context.go('/'),
              ),
              _buildNavItem(
                context: context,
                index: 1,
                activeIndex: activeIndex,
                icon: Icons.search_rounded,
                activeIcon: Icons.search_rounded,
                label: "Explore",
                onTap: () => context.go('/search'),
              ),
              _buildNavItem(
                context: context,
                index: 2,
                activeIndex: activeIndex,
                icon: Icons.favorite_border_rounded,
                activeIcon: Icons.favorite_rounded,
                label: "Saved",
                badgeCount: wishlistCtrl != null
                    ? Obx(() => _buildBadge(wishlistCtrl!.wishlistItems.length, Colors.redAccent))
                    : null,
                onTap: () => context.go('/wishlist'),
              ),
              _buildNavItem(
                context: context,
                index: 3,
                activeIndex: activeIndex,
                icon: Icons.shopping_bag_outlined,
                activeIcon: Icons.shopping_bag_rounded,
                label: "Cart",
                badgeCount: cartCtrl != null
                    ? Obx(() => _buildBadge(cartCtrl!.cartItems.length, AppColors.primary))
                    : null,
                onTap: () => context.go('/cart'),
              ),
              _buildNavItem(
                context: context,
                index: 4,
                activeIndex: activeIndex,
                icon: Icons.person_outline_rounded,
                activeIcon: Icons.person_rounded,
                label: "Profile",
                onTap: () => context.go('/profile'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem({
    required BuildContext context,
    required int index,
    required int activeIndex,
    required IconData icon,
    required IconData activeIcon,
    required String label,
    required VoidCallback onTap,
    Widget? badgeCount,
  }) {
    final bool isActive = index == activeIndex;
    final theme = Theme.of(context);

    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          decoration: BoxDecoration(
            color: isActive ? AppColors.primary.withValues(alpha: 0.12) : Colors.transparent,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Icon(
                    isActive ? activeIcon : icon,
                    size: 22,
                    color: isActive ? AppColors.primary : theme.textTheme.bodyMedium?.color?.withValues(alpha: 0.6),
                  ),
                  if (badgeCount != null)
                    Positioned(
                      right: -8,
                      top: -5,
                      child: badgeCount,
                    ),
                ],
              ),
              const SizedBox(height: 3),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                  color: isActive ? AppColors.primary : theme.textTheme.bodyMedium?.color?.withValues(alpha: 0.6),
                  letterSpacing: -0.2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBadge(int count, Color color) {
    if (count <= 0) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.white, width: 1.2),
      ),
      constraints: const BoxConstraints(minWidth: 15, minHeight: 15),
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
    );
  }
}
