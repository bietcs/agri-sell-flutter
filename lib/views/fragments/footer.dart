import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:get/get.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:agri_sell/controllers/user_role_controller.dart';
import 'package:agri_sell/theme/app_theme.dart';

class FooterFragment extends StatelessWidget {
  const FooterFragment({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final double screenWidth = MediaQuery.of(context).size.width;
    final bool isMobile = screenWidth < 768;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: AppColors.headerGradient,
        border: Border(
          top: BorderSide(
            color: Colors.white.withValues(alpha: 0.14),
            width: 1,
          ),
        ),
      ),
      child: Column(
        children: [
          // ─── TRUST BADGES ROW ─────────────────────────────────────────────
          Container(
            padding: EdgeInsets.symmetric(
              vertical: 24,
              horizontal: isMobile ? 16 : 36,
            ),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkSurface : Colors.white,
              border: Border(
                bottom: BorderSide(
                  color: theme.dividerColor.withValues(alpha: 0.5),
                  width: 1,
                ),
              ),
            ),
            child: Wrap(
              spacing: 32,
              runSpacing: 16,
              alignment: WrapAlignment.spaceAround,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _buildTrustItem(
                  icon: Icons.eco_rounded,
                  title: "100% Farm Direct",
                  subtitle: "Direct from verified producers",
                ),
                _buildTrustItem(
                  icon: Icons.verified_user_rounded,
                  title: "Freshness Guaranteed",
                  subtitle: "Quality inspected harvest",
                ),
                _buildTrustItem(
                  icon: Icons.local_shipping_rounded,
                  title: "Fast Local Transit",
                  subtitle: "Next-day delivery available",
                ),
                _buildTrustItem(
                  icon: Icons.security_rounded,
                  title: "Secure Transactions",
                  subtitle: "Safe digital & COD options",
                ),
              ],
            ),
          ),

          // ─── MAIN FOOTER CONTENT ──────────────────────────────────────────
          Padding(
            padding: EdgeInsets.symmetric(
              vertical: 40,
              horizontal: isMobile ? 20 : 48,
            ),
            child: Wrap(
              spacing: 48,
              runSpacing: 32,
              alignment: WrapAlignment.spaceBetween,
              children: [
                // BRAND & MISSION
                SizedBox(
                  width: isMobile ? double.infinity : 320,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              gradient: AppColors.primaryGradient,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(Icons.eco_rounded, color: Colors.white, size: 20),
                          ),
                          const SizedBox(width: 10),
                          const Text(
                            "AgriSell",
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                              letterSpacing: -0.5,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Text(
                        "Connecting passionate farmers directly to buyers, households, and businesses. Fair prices for producers, unmatched freshness for consumers.",
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.6,
                          color: Colors.white.withValues(alpha: 0.8),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Wrap(
                        spacing: 10,
                        children: [
                          _buildSocialChip(Icons.share_rounded),
                          _buildSocialChip(Icons.public_rounded),
                          _buildSocialChip(Icons.email_outlined),
                        ],
                      ),
                    ],
                  ),
                ),

                // POPULAR CATEGORIES
                _buildFooterColumn(
                  context,
                  title: "Produce Categories",
                  links: [
                    {"label": "Fresh Vegetables", "path": "/Shopping"},
                    {"label": "Organic Fruits", "path": "/Shopping"},
                    {"label": "Grains & Pulses", "path": "/Shopping"},
                    {"label": "Seeds & Fertilizers", "path": "/Shopping"},
                  ],
                ),

                // PARTNER HUBS (Protected links hidden when not signed in)
                _buildAuthFooterColumn(
                  context,
                  title: "Partner With Us",
                  buildLinks: (isLoggedIn) => [
                    if (isLoggedIn) ...[
                      {"label": "Become a Seller", "path": "/becomeSeller"},
                      {"label": "Join Delivery Fleet", "path": "/becomeDeliveryPartner"},
                    ],
                    {"label": "Farmer Resources", "path": "/contact"},
                    {"label": "Wholesale Direct", "path": "/Shopping"},
                  ],
                ),

                // HELP & SUPPORT (Protected My Orders link hidden when not signed in)
                _buildAuthFooterColumn(
                  context,
                  title: "Customer Support",
                  buildLinks: (isLoggedIn) => [
                    if (isLoggedIn) {"label": "Track My Orders", "path": "/myOrder"},
                    {"label": "Saved Wishlist", "path": "/wishlist"},
                    {"label": "Contact Us", "path": "/contact"},
                    {"label": "Quality Standards", "path": "/"},
                  ],
                ),
              ],
            ),
          ),

          // ─── COPYRIGHT & LEGAL BAR ────────────────────────────────────────
          Container(
            padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 32),
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(
                  color: theme.dividerColor.withValues(alpha: 0.5),
                  width: 1,
                ),
              ),
            ),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 24,
              runSpacing: 12,
              children: [
                Text(
                  "© 2026 AgriSell Inc. All rights reserved.",
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.white.withValues(alpha: 0.75),
                  ),
                ),
                Wrap(
                  spacing: 24,
                  runSpacing: 8,
                  children: [
                    _buildFooterLink(context, "Privacy Policy", "/contact"),
                    _buildFooterLink(context, "Terms of Service", "/contact"),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTrustItem({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: AppColors.primary, size: 22),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13.5,
                ),
              ),
              Text(
                subtitle,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildAuthFooterColumn(
    BuildContext context, {
    required String title,
    required List<Map<String, String>> Function(bool isLoggedIn) buildLinks,
  }) {
    bool isSignedIn(UserRoleController? roleCtrl) {
      final hasUser = roleCtrl?.currentUser.value != null;
      final hasFirebaseUser = Firebase.apps.isNotEmpty && FirebaseAuth.instance.currentUser != null;
      return hasUser || hasFirebaseUser;
    }

    if (!Get.isRegistered<UserRoleController>()) {
      return _buildFooterColumn(
        context,
        title: title,
        links: buildLinks(isSignedIn(null)),
      );
    }

    return Obx(() {
      return _buildFooterColumn(
        context,
        title: title,
        links: buildLinks(isSignedIn(UserRoleController.to)),
      );
    });
  }

  Widget _buildFooterColumn(
    BuildContext context, {
    required String title,
    required List<Map<String, String>> links,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w800,
            color: Colors.white,
            letterSpacing: -0.2,
          ),
        ),
        const SizedBox(height: 14),
        ...links.map((item) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: InkWell(
                onTap: () => context.go(item["path"]!),
                borderRadius: BorderRadius.circular(4),
                child: Text(
                  item["label"]!,
                  style: TextStyle(
                    fontSize: 13,
                    color: Colors.white.withValues(alpha: 0.82),
                  ),
                ),
              ),
            )),
      ],
    );
  }

  Widget _buildSocialChip(IconData icon) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        shape: BoxShape.circle,
      ),
      child: Icon(icon, size: 16, color: AppColors.primaryBright),
    );
  }

  Widget _buildFooterLink(BuildContext context, String label, String path) {
    return InkWell(
      onTap: () => context.go(path),
      child: Text(
        label,
        style: TextStyle(
          color: Colors.white.withValues(alpha: 0.85),
          fontSize: 12,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}
