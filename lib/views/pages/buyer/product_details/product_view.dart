import 'package:agri_sell/controllers/cart/cart_controller.dart';
import 'package:agri_sell/controllers/user_role_controller.dart';
import 'package:agri_sell/controllers/wishlist/wishlist_controller.dart';
import 'package:agri_sell/core/constants/api_constants.dart';
import 'package:agri_sell/services/rating/rating_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_rating_bar/flutter_rating_bar.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:agri_sell/theme/app_theme.dart';
import 'package:agri_sell/views/widgets/app_network_image.dart';

class ProductDetailScreen extends StatefulWidget {
  final Map<String, dynamic> product;

  const ProductDetailScreen({super.key, required this.product});

  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  int _quantity = 1;
  bool _is100gMode = false;
  bool _fillMode = false; // default to false (BoxFit.contain) so 100% of the uploaded photo is visible!
  final TextEditingController _qtyController = TextEditingController(text: "1");
  int _currentPage = 0;
  final PageController _pageController = PageController();
  late List<String> _images;
  bool _canRate = false;
  final _commentController = TextEditingController();
  double _userRating = 5.0;
  bool _isSubmitting = false;

  // Normalized product getters
  String get _id => (widget.product['id'] ?? widget.product['_id'] ?? '').toString();
  String get _name => (widget.product['name'] ?? 'Agricultural Produce').toString();
  String get _category => (widget.product['category'] ?? 'General Produce').toString();
  String get _description => (widget.product['description'] ??
      'Fresh, authentic agricultural produce sourced directly from trusted local farmers and verified producers. Guaranteed quality, freshness, and traceability.')
      .toString();
  String get _unit => (widget.product['unit'] ?? 'piece').toString();
  int get _stock => (widget.product['stock'] as num?)?.toInt() ?? 100;
  int get _minOrder => (widget.product['minOrder'] ?? widget.product['min_order'] as num?)?.toInt() ?? 1;
  String get _supplierName => (widget.product['farmerName'] ??
      widget.product['supplierName'] ??
      widget.product['supplier_name'] ??
      'Verified Farmer')
      .toString();
  String get _origin => (widget.product['supplierCountry'] ??
      widget.product['supplier_country'] ??
      widget.product['location'] ??
      'India')
      .toString();
  bool get _isVerified => widget.product['isVerified'] == true || widget.product['is_verified'] == true;
  bool get _hasTradeAssurance => widget.product['hasTradeAssurance'] == true || widget.product['has_trade_assurance'] != false;
  double get _rating => ((widget.product['rating'] ?? 4.8) as num).toDouble();
  int get _reviewCount => ((widget.product['reviewCount'] ?? widget.product['review_count'] ?? widget.product['reviews'] ?? 12) as num).toInt();

  @override
  void initState() {
    super.initState();
    _initImages();
    _quantity = _minOrder > 1 ? _minOrder : 1;
    _qtyController.text = _quantity.toString();
    _checkEligibility();
  }

  void _initImages() {
    final List<String> list = [];
    final rawImages = widget.product['images'];
    if (rawImages is List) {
      for (var item in rawImages) {
        if (item != null && item.toString().trim().isNotEmpty) {
          final s = ApiConstants.resolveMediaUrl(item.toString());
          if (s.isNotEmpty && !list.contains(s)) list.add(s);
        }
      }
    }
    final singleImg = widget.product['imageUrl'] ?? widget.product['image_url'];
    if (singleImg != null && singleImg.toString().trim().isNotEmpty) {
      final s = ApiConstants.resolveMediaUrl(singleImg.toString());
      if (s.isNotEmpty && !list.contains(s)) {
        list.insert(0, s);
      }
    }
    _images = list;
  }

  Future<void> _checkEligibility() async {
    if (!_isUserLoggedIn()) return;
    final eligible = await RatingService().canUserRate(_id);
    if (mounted) setState(() => _canRate = eligible);
  }

  String get _currentUnitString {
    return _is100gMode ? "100g" : _unit;
  }

  double get _currentBasePrice {
    double base = ((widget.product['price'] ?? 0.0) as num).toDouble();
    return _is100gMode ? (base / 10) : base;
  }

  List<Map<String, dynamic>> get _bulkTiers {
    final raw = widget.product['bulkPrices'] ?? widget.product['bulk_prices'];
    if (raw is List) {
      return raw.map((e) {
        if (e is Map) {
          return {
            'minQty': (e['minQty'] ?? e['min_qty'] ?? 0) as int,
            'price': ((e['price'] ?? 0.0) as num).toDouble(),
          };
        }
        return <String, dynamic>{};
      }).where((m) => m.isNotEmpty).toList();
    }
    return [];
  }

  double get _currentUnitPrice {
    double basePrice = _currentBasePrice;
    final tiers = _bulkTiers;
    if (tiers.isNotEmpty) {
      double appliedPrice = basePrice;
      int maxQualifyingQty = 0;

      for (var tier in tiers) {
        int minQty = (tier['minQty'] ?? 0) as int;
        double price = (tier['price'] ?? basePrice) as double;

        if (_is100gMode) {
          minQty = minQty * 10;
          price = price / 10;
        }

        if (_quantity >= minQty && minQty > maxQualifyingQty) {
          maxQualifyingQty = minQty;
          appliedPrice = price;
        }
      }
      return appliedPrice;
    }
    return basePrice;
  }

  void _updateQuantity(int newQty) {
    int minAllowed = _minOrder > 1 ? _minOrder : 1;
    int safeQty = newQty >= minAllowed ? newQty : minAllowed;
    if (newQty < minAllowed && _minOrder > 1) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Minimum order quantity is $_minOrder $_currentUnitString"),
          duration: const Duration(seconds: 1),
        ),
      );
    }
    if (_stock > 0 && safeQty > _stock) {
      safeQty = _stock;
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Maximum stock available is $_stock $_currentUnitString"),
          duration: const Duration(seconds: 1),
        ),
      );
    }
    setState(() {
      _quantity = safeQty;
      if (_qtyController.text != safeQty.toString()) {
        _qtyController.text = safeQty.toString();
        _qtyController.selection = TextSelection.fromPosition(
          TextPosition(offset: _qtyController.text.length),
        );
      }
    });
  }

  @override
  void dispose() {
    _pageController.dispose();
    _commentController.dispose();
    _qtyController.dispose();
    super.dispose();
  }

  bool _isUserLoggedIn() {
    final hasGoUser = Get.isRegistered<UserRoleController>() && UserRoleController.to.currentUser.value != null;
    final hasFirebaseUser = FirebaseAuth.instance.currentUser != null;
    return hasGoUser || hasFirebaseUser;
  }

  void _onAddToCart(CartController cartCtrl) {
    cartCtrl.addToCart(_id, {
      ...widget.product,
      'id': _id,
      'name': _name,
      'price': _currentUnitPrice,
      'unit': _currentUnitString,
      'quantity': _quantity,
      'imageUrl': _images.isNotEmpty ? _images[0] : (widget.product['imageUrl'] ?? widget.product['image_url']),
    });

    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.check_circle_rounded, color: Colors.white, size: 20),
            const SizedBox(width: 10),
            Expanded(child: Text("Added $_quantity $_currentUnitString of '$_name' to cart")),
          ],
        ),
        backgroundColor: const Color(0xFF15803D),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        action: SnackBarAction(
          label: 'View Cart',
          textColor: Colors.amberAccent,
          onPressed: () => context.push('/cart'),
        ),
      ),
    );
  }

  Future<void> _onBuyNow(CartController cartCtrl) async {
    if (!_isUserLoggedIn()) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Please sign in to proceed with checkout"),
          backgroundColor: Colors.orange,
        ),
      );
      context.push('/login');
      return;
    }

    await cartCtrl.addToCart(_id, {
      ...widget.product,
      'id': _id,
      'name': _name,
      'price': _currentUnitPrice,
      'unit': _currentUnitString,
      'quantity': _quantity,
      'imageUrl': _images.isNotEmpty ? _images[0] : (widget.product['imageUrl'] ?? widget.product['image_url']),
    });

    if (mounted) {
      context.go('/checkout');
    }
  }

  @override
  Widget build(BuildContext context) {
    final CartController cartCtrl = Get.isRegistered<CartController>()
        ? Get.find<CartController>()
        : Get.put(CartController());
    final WishlistController wishlistCtrl = Get.isRegistered<WishlistController>()
        ? Get.find<WishlistController>()
        : Get.put(WishlistController());
    final theme = Theme.of(context);

    // Responsive measure using LayoutBuilder on the actual available body width
    return LayoutBuilder(
      builder: (context, constraints) {
        final bool isDesktop = constraints.maxWidth >= 720;

        return Container(
          color: theme.scaffoldBackgroundColor,
          child: SingleChildScrollView(
            padding: EdgeInsets.symmetric(
              horizontal: isDesktop ? 28.0 : 16.0,
              vertical: 20.0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. Top In-Page Breadcrumb Navigation Bar (Clean & Professional)
                _buildTopNavigation(wishlistCtrl),
                const SizedBox(height: 16),

                // 2. Responsive Content: 2 Columns on Desktop (>=720px), Stacked on Mobile
                if (isDesktop)
                  _buildDesktopTwoColumn(cartCtrl, theme)
                else
                  _buildMobileContent(cartCtrl, theme),

                const SizedBox(height: 48),
                Divider(color: theme.dividerColor),
                const SizedBox(height: 28),

                // 3. Customer Reviews Section across full width
                _buildReviewsSection(theme),
                const SizedBox(height: 48),
              ],
            ),
          ),
        );
      },
    );
  }

  // -------------------------------------------------------------
  // TOP BREADCRUMB & BACK NAVIGATION (No duplicate AppBar)
  // -------------------------------------------------------------
  Widget _buildTopNavigation(WishlistController wishlistCtrl) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final linkColor = isDark ? AppColors.primaryBright : AppColors.primary;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Row(
        children: [
          InkWell(
            onTap: () => context.go("/Shopping"),
            borderRadius: BorderRadius.circular(8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.arrow_back_rounded, size: 18, color: linkColor),
                const SizedBox(width: 6),
                Text(
                  "Back to Shopping",
                  style: TextStyle(
                    color: linkColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text("•", style: TextStyle(color: theme.textTheme.bodySmall?.color)),
          const SizedBox(width: 12),
          InkWell(
            onTap: () => context.go("/Shopping"),
            child: Text("Shopping", style: TextStyle(color: theme.textTheme.bodySmall?.color, fontSize: 13, fontWeight: FontWeight.w500)),
          ),
          const SizedBox(width: 6),
          Icon(Icons.chevron_right_rounded, size: 16, color: theme.textTheme.bodySmall?.color),
          const SizedBox(width: 6),
          Text(_category, style: TextStyle(color: theme.textTheme.bodySmall?.color, fontSize: 13, fontWeight: FontWeight.w500)),
          const SizedBox(width: 6),
          Icon(Icons.chevron_right_rounded, size: 16, color: theme.textTheme.bodySmall?.color),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              _name,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: theme.textTheme.titleMedium?.color, fontSize: 13, fontWeight: FontWeight.w700),
            ),
          ),
          const Spacer(),
          Obx(() {
            final isFav = wishlistCtrl.isFavorite(_id);
            return IconButton(
              icon: Icon(
                isFav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                color: isFav ? const Color(0xFFEF4444) : theme.textTheme.bodySmall?.color,
                size: 20,
              ),
              tooltip: isFav ? "In Wishlist" : "Save to Wishlist",
              onPressed: () => wishlistCtrl.toggleWishlist(widget.product),
            );
          }),
        ],
      ),
    );
  }

  // -------------------------------------------------------------
  // DESKTOP TWO-COLUMN LAYOUT (>= 720px width)
  // -------------------------------------------------------------
  Widget _buildDesktopTwoColumn(CartController cartCtrl, ThemeData theme) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Left Column: Uncropped Image Showcase + Thumbnails + Trust Bar
        Expanded(
          flex: 5,
          child: Column(
            children: [
              _buildProductPhotoViewer(isDesktop: true),
              const SizedBox(height: 16),
              _buildThumbnailBar(),
              const SizedBox(height: 24),
              _buildTrustGuaranteesCard(),
            ],
          ),
        ),
        const SizedBox(width: 36),

        // Right Column: Product Info, Pricing, Bulk Tiers, Actions, Specs
        Expanded(
          flex: 6,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildCategoryAndOriginBadges(),
              const SizedBox(height: 12),
              Text(
                _name,
                style: TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                  color: theme.textTheme.displaySmall?.color,
                  height: 1.2,
                ),
              ),
              const SizedBox(height: 12),
              _buildRatingAndStockRow(),
              const SizedBox(height: 20),
              _buildPriceCard(),
              const SizedBox(height: 20),
              _buildBulkPricingSection(),
              const SizedBox(height: 24),
              _buildPurchaseActionCard(cartCtrl),
              const SizedBox(height: 24),
              _buildSellerInfoCard(),
              const SizedBox(height: 20),
              _buildProductSpecsCard(),
              const SizedBox(height: 20),
              _buildDescriptionCard(),
            ],
          ),
        ),
      ],
    );
  }

  // -------------------------------------------------------------
  // MOBILE SINGLE-COLUMN CONTENT (< 720px width)
  // -------------------------------------------------------------
  Widget _buildMobileContent(CartController cartCtrl, ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Product Photo Viewer (Uncropped, Full Image)
        _buildProductPhotoViewer(isDesktop: false),
        const SizedBox(height: 12),
        _buildThumbnailBar(),
        const SizedBox(height: 20),

        _buildCategoryAndOriginBadges(),
        const SizedBox(height: 10),
        Text(
          _name,
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.5,
            color: theme.textTheme.displaySmall?.color,
            height: 1.2,
          ),
        ),
        const SizedBox(height: 8),
        _buildRatingAndStockRow(),
        const SizedBox(height: 16),
        _buildPriceCard(),
        const SizedBox(height: 16),
        _buildBulkPricingSection(),
        const SizedBox(height: 20),

        // Purchase actions directly inline (no ugly sticky bar covering details!)
        _buildPurchaseActionCard(cartCtrl),
        const SizedBox(height: 20),

        _buildTrustGuaranteesCard(),
        const SizedBox(height: 18),
        _buildSellerInfoCard(),
        const SizedBox(height: 16),
        _buildProductSpecsCard(),
        const SizedBox(height: 16),
        _buildDescriptionCard(),
      ],
    );
  }

  // -------------------------------------------------------------
  // HERO PRODUCT PHOTO VIEWER (100% UN-CROPPED, FULL IMAGE)
  // -------------------------------------------------------------
  Widget _buildProductPhotoViewer({required bool isDesktop}) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final hasImages = _images.isNotEmpty;
    final activeUrl = hasImages ? _images[_currentPage.clamp(0, _images.length - 1)] : '';

    return Container(
      height: isDesktop ? 480 : 360,
      width: double.infinity,
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: theme.dividerColor, width: 1.5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.24 : 0.04),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (activeUrl.isNotEmpty)
            GestureDetector(
              onTap: () => _showZoomDialog(context, _currentPage),
              child: AppNetworkImage(
                imageUrl: activeUrl,
                // BoxFit.contain ensures 100% of the photo is displayed completely uncropped!
                // If the user toggles _fillMode, it switches to BoxFit.cover
                fit: _fillMode ? BoxFit.cover : BoxFit.contain,
                alignment: Alignment.center,
                memCacheWidth: 1000,
                errorWidget: _buildFallbackImage(),
              ),
            )
          else
            _buildFallbackImage(),

          // Top Left: Eco-Badge
          Positioned(
            top: 14,
            left: 14,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: const Color(0xFF15803D),
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(color: Colors.black.withValues(alpha: 0.12), blurRadius: 4),
                ],
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.eco_rounded, color: Colors.white, size: 13),
                  SizedBox(width: 4),
                  Text("Farm Direct", style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
                ],
              ),
            ),
          ),

          // Top Right: Fit / Fill Toggle and Zoom Fullscreen Lightbox
          Positioned(
            top: 14,
            right: 14,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                InkWell(
                  onTap: () => setState(() => _fillMode = !_fillMode),
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                    decoration: BoxDecoration(
                      color: theme.cardColor.withValues(alpha: 0.92),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: theme.dividerColor),
                      boxShadow: const [BoxShadow(color: Color(0x0A000000), blurRadius: 4)],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(_fillMode ? Icons.fit_screen_rounded : Icons.crop_free_rounded, size: 14, color: theme.textTheme.bodyMedium?.color),
                        const SizedBox(width: 4),
                        Text(_fillMode ? "Fit Photo" : "Fill Card", style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: theme.textTheme.bodyMedium?.color)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                InkWell(
                  onTap: () => _showZoomDialog(context, _currentPage),
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                    decoration: BoxDecoration(
                      color: theme.cardColor.withValues(alpha: 0.92),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: theme.dividerColor),
                      boxShadow: const [BoxShadow(color: Color(0x0A000000), blurRadius: 4)],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.zoom_in_rounded, size: 15, color: theme.textTheme.bodyMedium?.color),
                        const SizedBox(width: 4),
                        Text("Zoom", style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: theme.textTheme.bodyMedium?.color)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Bottom Right: Image counter (e.g. 1 / 2)
          if (_images.length > 1)
            Positioned(
              bottom: 14,
              right: 14,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.65),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  "${_currentPage + 1} of ${_images.length}",
                  style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                ),
              ),
            ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------
  // THUMBNAIL GALLERY BAR
  // -------------------------------------------------------------
  Widget _buildThumbnailBar() {
    if (_images.length <= 1) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final activeBorderColor = isDark ? AppColors.primaryBright : AppColors.primary;

    return SizedBox(
      height: 76,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: _images.length,
        itemBuilder: (context, index) {
          final isSelected = _currentPage == index;
          return GestureDetector(
            onTap: () => setState(() => _currentPage = index),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              margin: const EdgeInsets.only(right: 12),
              width: 76,
              height: 76,
              decoration: BoxDecoration(
                color: theme.cardColor,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isSelected ? activeBorderColor : theme.dividerColor,
                  width: isSelected ? 2.5 : 1.2,
                ),
                boxShadow: isSelected
                    ? [BoxShadow(color: activeBorderColor.withValues(alpha: 0.22), blurRadius: 8, offset: const Offset(0, 2))]
                    : null,
              ),
              clipBehavior: Clip.antiAlias,
              child: AppNetworkImage(
                imageUrl: _images[index],
                width: 76,
                height: 76,
                fit: BoxFit.contain,
                errorWidget: _buildFallbackImage(size: 20),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildFallbackImage({double size = 48}) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkBackground : AppColors.primarySoft,
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.eco_rounded, color: isDark ? AppColors.primaryBright : AppColors.primary, size: size),
            const SizedBox(height: 8),
            Text("Agricultural Produce", style: TextStyle(color: theme.textTheme.bodySmall?.color, fontSize: 12, fontWeight: FontWeight.w500)),
          ],
        ),
      ),
    );
  }

  Widget _buildTrustGuaranteesCard() {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.dividerColor),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.03), blurRadius: 8, offset: const Offset(0, 3)),
        ],
      ),
      child: Column(
        children: [
          _buildTrustItem(Icons.verified_rounded, isDark ? AppColors.primaryBright : AppColors.primary, "Verified Producer Produce", "100% direct sourcing from vetted agricultural farms."),
          Divider(height: 20, color: theme.dividerColor.withValues(alpha: 0.6)),
          _buildTrustItem(Icons.local_shipping_rounded, const Color(0xFF0EA5E9), "Direct Express Dispatch", "Carefully graded & packed with climate-safe transit."),
          Divider(height: 20, color: theme.dividerColor.withValues(alpha: 0.6)),
          _buildTrustItem(Icons.security_rounded, const Color(0xFFF59E0B), "Escrow Trade Assurance", "Payment held securely until verified inspection upon delivery."),
        ],
      ),
    );
  }

  Widget _buildTrustItem(IconData icon, Color color, String title, String subtitle) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(7),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: color, size: 18),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: theme.textTheme.titleMedium?.color)),
              const SizedBox(height: 2),
              Text(subtitle, style: TextStyle(color: theme.textTheme.bodySmall?.color, fontSize: 12, height: 1.3)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCategoryAndOriginBadges() {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: isDark ? AppColors.accent.withValues(alpha: 0.22) : AppColors.primaryLight,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: isDark ? AppColors.primaryBright.withValues(alpha: 0.4) : const Color(0xFFBFDBFE)),
          ),
          child: Text(
            _category.toUpperCase(),
            style: TextStyle(
              color: isDark ? AppColors.primaryBright : AppColors.primary,
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.5,
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkCard : AppColors.primarySoft,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: theme.dividerColor),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.location_on_rounded, size: 14, color: theme.textTheme.bodySmall?.color),
              const SizedBox(width: 4),
              Text(_origin, style: TextStyle(color: theme.textTheme.bodyMedium?.color, fontSize: 12, fontWeight: FontWeight.w600)),
            ],
          ),
        ),
        if (_hasTradeAssurance)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.amber.withValues(alpha: isDark ? 0.18 : 0.16),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.amber.withValues(alpha: isDark ? 0.45 : 0.4)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.shield_rounded, size: 14, color: isDark ? Colors.amber.shade300 : const Color(0xFFD97706)),
                const SizedBox(width: 4),
                Text("Trade Assurance", style: TextStyle(color: isDark ? Colors.amber.shade200 : const Color(0xFF92400E), fontSize: 11, fontWeight: FontWeight.bold)),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildRatingAndStockRow() {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      runSpacing: 8,
      children: [
        RatingBarIndicator(
          rating: _rating,
          itemBuilder: (context, _) => const Icon(Icons.star_rounded, color: Color(0xFFF59E0B)),
          itemCount: 5,
          itemSize: 18.0,
          direction: Axis.horizontal,
        ),
        Text(
          "$_rating",
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: theme.textTheme.titleMedium?.color),
        ),
        Text(
          "($_reviewCount reviews)",
          style: TextStyle(color: theme.textTheme.bodySmall?.color, fontSize: 13, fontWeight: FontWeight.w500),
        ),
        Container(width: 4, height: 4, decoration: BoxDecoration(color: theme.dividerColor, shape: BoxShape.circle)),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: (_stock > 0 ? Colors.green : Colors.red).withValues(alpha: isDark ? 0.22 : 0.12),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                _stock > 0 ? Icons.check_circle_rounded : Icons.cancel_rounded,
                size: 14,
                color: _stock > 0
                    ? (isDark ? Colors.green.shade300 : const Color(0xFF15803D))
                    : (isDark ? Colors.red.shade300 : const Color(0xFFB91C1C)),
              ),
              const SizedBox(width: 4),
              Text(
                _stock > 0 ? "In Stock: $_stock $_unit" : "Out of Stock",
                style: TextStyle(
                  color: _stock > 0
                      ? (isDark ? Colors.green.shade300 : const Color(0xFF15803D))
                      : (isDark ? Colors.red.shade300 : const Color(0xFFB91C1C)),
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPriceCard() {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final isDiscounted = _currentUnitPrice < _currentBasePrice;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : AppColors.primarySoft,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? AppColors.darkCardBorder : const Color(0xFFBFDBFE),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (isDiscounted) ...[
                Row(
                  children: [
                    Text(
                      "₹${_currentBasePrice.toStringAsFixed(2)}",
                      style: TextStyle(
                        fontSize: 16,
                        color: theme.textTheme.bodySmall?.color,
                        decoration: TextDecoration.lineThrough,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        gradient: AppColors.buttonGradient,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Text("Bulk Savings Active", style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold)),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
              ],
              RichText(
                text: TextSpan(
                  children: [
                    TextSpan(
                      text: "₹${_currentUnitPrice.toStringAsFixed(2)}",
                      style: TextStyle(
                        fontSize: 34,
                        fontWeight: FontWeight.w900,
                        color: isDark ? AppColors.primaryBright : AppColors.primary,
                        letterSpacing: -0.5,
                      ),
                    ),
                    TextSpan(
                      text: " / $_currentUnitString",
                      style: TextStyle(
                        fontSize: 16,
                        color: theme.textTheme.bodySmall?.color,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              Text(
                "Minimum Order: $_minOrder $_unit",
                style: TextStyle(color: theme.textTheme.bodySmall?.color, fontSize: 12, fontWeight: FontWeight.w500),
              ),
            ],
          ),

          // Unit Switcher (if kg)
          if (_unit.toLowerCase() == 'kg')
            Container(
              decoration: BoxDecoration(
                color: theme.cardColor,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: theme.dividerColor),
              ),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: () {
                      if (_is100gMode) {
                        setState(() => _is100gMode = false);
                        _updateQuantity(_minOrder);
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                        gradient: !_is100gMode ? AppColors.buttonGradient : null,
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Text(
                        "Per Kg",
                        style: TextStyle(
                          color: !_is100gMode ? Colors.white : theme.textTheme.bodySmall?.color,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: () {
                      if (!_is100gMode) {
                        setState(() => _is100gMode = true);
                        _updateQuantity(1);
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                        gradient: _is100gMode ? AppColors.buttonGradient : null,
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Text(
                        "100g",
                        style: TextStyle(
                          color: _is100gMode ? Colors.white : theme.textTheme.bodySmall?.color,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildBulkPricingSection() {
    final tiers = _bulkTiers;
    if (tiers.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final activeHighlight = isDark ? AppColors.primaryBright : AppColors.accent;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              "Volume Discount Pricing (Wholesale)",
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: theme.textTheme.titleMedium?.color),
            ),
            Text(
              "Click tier to apply qty",
              style: TextStyle(fontSize: 12, color: activeHighlight, fontWeight: FontWeight.w600),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: tiers.map((tier) {
            final minQty = (tier['minQty'] ?? 0) as int;
            final price = ((tier['price'] ?? 0.0) as num).toDouble();
            final isActive = _quantity >= minQty;

            return InkWell(
              onTap: () => _updateQuantity(minQty),
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color: isActive
                      ? (isDark ? AppColors.accent.withValues(alpha: 0.22) : AppColors.primaryLight)
                      : theme.cardColor,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isActive ? activeHighlight : theme.dividerColor,
                    width: isActive ? 2 : 1.2,
                  ),
                  boxShadow: isActive
                      ? [BoxShadow(color: activeHighlight.withValues(alpha: 0.16), blurRadius: 6)]
                      : null,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (isActive) ...[
                          Icon(Icons.check_circle_rounded, color: activeHighlight, size: 14),
                          const SizedBox(width: 4),
                        ],
                        Text(
                          "$minQty+ $_unit",
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: isActive
                                ? (isDark ? Colors.white : AppColors.primaryDark)
                                : theme.textTheme.titleMedium?.color,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      "₹$price/$_unit",
                      style: TextStyle(
                        color: activeHighlight,
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildPurchaseActionCard(CartController cartCtrl) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final total = _currentUnitPrice * _quantity;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.dividerColor.withValues(alpha: isDark ? 0.3 : 0.6)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final isNarrow = constraints.maxWidth < 460;
              if (isNarrow) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          "Quantity:",
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                            color: theme.textTheme.bodyLarge?.color,
                          ),
                        ),
                        const SizedBox(width: 12),
                        _buildQuantityStepper(theme, isDark),
                        const SizedBox(width: 8),
                        Text(
                          "($_currentUnitString)",
                          style: TextStyle(
                            color: theme.textTheme.bodySmall?.color?.withValues(alpha: 0.7),
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          "Estimated Total",
                          style: TextStyle(
                            fontSize: 12,
                            color: theme.textTheme.bodySmall?.color?.withValues(alpha: 0.7),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        Text(
                          "₹${total.toStringAsFixed(2)}",
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                            color: theme.textTheme.bodyLarge?.color,
                          ),
                        ),
                      ],
                    ),
                  ],
                );
              }

              return Row(
                children: [
                  Text(
                    "Quantity:",
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                      color: theme.textTheme.bodyLarge?.color,
                    ),
                  ),
                  const SizedBox(width: 12),
                  _buildQuantityStepper(theme, isDark),
                  const SizedBox(width: 10),
                  Text(
                    "($_currentUnitString)",
                    style: TextStyle(
                      color: theme.textTheme.bodySmall?.color?.withValues(alpha: 0.7),
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const Spacer(),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        "Estimated Total",
                        style: TextStyle(
                          fontSize: 11,
                          color: theme.textTheme.bodySmall?.color?.withValues(alpha: 0.7),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      Text(
                        "₹${total.toStringAsFixed(2)}",
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                          color: theme.textTheme.bodyLarge?.color,
                        ),
                      ),
                    ],
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 52,
                  child: OutlinedButton.icon(
                    onPressed: () => _onAddToCart(cartCtrl),
                    icon: const Icon(Icons.shopping_cart_outlined, size: 18),
                    label: const Text("Add to Cart", style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: isDark ? AppColors.primaryBright : AppColors.primary,
                      side: BorderSide(color: isDark ? AppColors.primaryBright : AppColors.primary, width: 1.8),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Container(
                  height: 52,
                  decoration: BoxDecoration(
                    gradient: AppColors.buttonGradient,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.primary.withValues(alpha: 0.3),
                        blurRadius: 8,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: ElevatedButton.icon(
                    onPressed: () => _onBuyNow(cartCtrl),
                    icon: const Icon(Icons.bolt_rounded, size: 20, color: Colors.white),
                    label: const Text("Buy Now", style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Colors.white)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.transparent,
                      shadowColor: Colors.transparent,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      elevation: 0,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildQuantityStepper(ThemeData theme, bool isDark) {
    final int minAllowed = _minOrder > 1 ? _minOrder : 1;

    return Container(
      height: 42,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1),
          width: 1.2,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () => _updateQuantity(_quantity - 1),
              borderRadius: const BorderRadius.horizontal(left: Radius.circular(9)),
              child: Container(
                width: 36,
                height: 42,
                alignment: Alignment.center,
                child: Icon(
                  Icons.remove_rounded,
                  size: 18,
                  color: _quantity > minAllowed
                      ? (theme.textTheme.bodyLarge?.color ?? const Color(0xFF0F172A))
                      : Colors.grey.shade400,
                ),
              ),
            ),
          ),
          Container(
            width: 52,
            height: 42,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              border: Border.symmetric(
                vertical: BorderSide(
                  color: isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1),
                  width: 1,
                ),
              ),
            ),
            child: TextField(
              controller: _qtyController,
              textAlign: TextAlign.center,
              textAlignVertical: TextAlignVertical.center,
              keyboardType: TextInputType.number,
              cursorColor: AppColors.primary,
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 15,
                color: theme.textTheme.bodyLarge?.color ?? const Color(0xFF0F172A),
              ),
              decoration: const InputDecoration(
                isDense: true,
                isCollapsed: true,
                filled: false,
                fillColor: Colors.transparent,
                contentPadding: EdgeInsets.zero,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
              ),
              onChanged: (val) {
                final parsed = int.tryParse(val);
                if (parsed != null && parsed > 0) {
                  _updateQuantity(parsed);
                }
              },
            ),
          ),
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () => _updateQuantity(_quantity + 1),
              borderRadius: const BorderRadius.horizontal(right: Radius.circular(9)),
              child: Container(
                width: 36,
                height: 42,
                alignment: Alignment.center,
                child: Icon(
                  Icons.add_rounded,
                  size: 18,
                  color: isDark ? AppColors.primaryBright : AppColors.primary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSellerInfoCard() {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final accentColor = isDark ? AppColors.primaryBright : AppColors.primary;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.dividerColor),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.03), blurRadius: 8, offset: const Offset(0, 3)),
        ],
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 24,
            backgroundColor: isDark ? AppColors.accent.withValues(alpha: 0.22) : AppColors.primaryLight,
            child: Text(
              _supplierName.isNotEmpty ? _supplierName[0].toUpperCase() : 'F',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: accentColor),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(_supplierName, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: theme.textTheme.titleMedium?.color)),
                    const SizedBox(width: 6),
                    if (_isVerified)
                      Icon(Icons.verified, color: accentColor, size: 16),
                  ],
                ),
                const SizedBox(height: 2),
                Text("Vetted Producer • $_origin", style: TextStyle(color: theme.textTheme.bodySmall?.color, fontSize: 12)),
              ],
            ),
          ),
          OutlinedButton(
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text("Messaging $_supplierName...")),
              );
            },
            style: OutlinedButton.styleFrom(
              foregroundColor: accentColor,
              side: BorderSide(color: accentColor.withValues(alpha: 0.6)),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: const Text("Message Seller", style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  Widget _buildProductSpecsCard() {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.dividerColor),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.03), blurRadius: 8, offset: const Offset(0, 3)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text("Technical Specifications", style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: theme.textTheme.titleMedium?.color)),
          const SizedBox(height: 12),
          _buildSpecRow("Category", _category),
          Divider(height: 18, color: theme.dividerColor.withValues(alpha: 0.6)),
          _buildSpecRow("Standard Unit", _unit),
          Divider(height: 18, color: theme.dividerColor.withValues(alpha: 0.6)),
          _buildSpecRow("Minimum Order Quantity", "$_minOrder $_unit"),
          Divider(height: 18, color: theme.dividerColor.withValues(alpha: 0.6)),
          _buildSpecRow("Total Available Stock", "$_stock $_unit"),
          Divider(height: 18, color: theme.dividerColor.withValues(alpha: 0.6)),
          _buildSpecRow("Farm Origin", _origin),
          Divider(height: 18, color: theme.dividerColor.withValues(alpha: 0.6)),
          _buildSpecRow("Buyer Escrow Protection", _hasTradeAssurance ? "Active (Trade Assurance)" : "Standard"),
        ],
      ),
    );
  }

  Widget _buildDescriptionCard() {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.dividerColor),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.03), blurRadius: 8, offset: const Offset(0, 3)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text("Product Description & Harvest Details", style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: theme.textTheme.titleMedium?.color)),
          const SizedBox(height: 10),
          Text(
            _description,
            style: TextStyle(color: theme.textTheme.bodyMedium?.color, fontSize: 14, height: 1.6),
          ),
        ],
      ),
    );
  }

  Widget _buildSpecRow(String label, String value) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(color: theme.textTheme.bodySmall?.color, fontSize: 14)),
          Text(value, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: theme.textTheme.titleMedium?.color)),
        ],
      ),
    );
  }

  // -------------------------------------------------------------
  // REVIEWS & MODALS
  // -------------------------------------------------------------
  Widget _buildReviewsSection(ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "Customer Reviews & Ratings",
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, letterSpacing: -0.5, color: theme.textTheme.headlineMedium?.color),
                ),
                const SizedBox(height: 4),
                Text(
                  "Verified buyer experiences with this farmer",
                  style: TextStyle(fontSize: 13, color: theme.textTheme.bodySmall?.color),
                ),
              ],
            ),
            if (_canRate)
              ElevatedButton.icon(
                onPressed: () => _showReviewBottomSheet(theme),
                icon: const Icon(Icons.rate_review_outlined, size: 16, color: Colors.white),
                label: const Text("Write Review", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
          ],
        ),
        const SizedBox(height: 20),

        StreamBuilder<List<Map<String, dynamic>>>(
          stream: RatingService().fetchReviews(_id),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: Padding(
                padding: EdgeInsets.all(24.0),
                child: CircularProgressIndicator(),
              ));
            }
            if (!snapshot.hasData || snapshot.data!.isEmpty) {
              return Container(
                width: double.infinity,
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: theme.cardColor,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: theme.dividerColor),
                ),
                child: Column(
                  children: [
                    Icon(Icons.star_outline_rounded, size: 48, color: theme.textTheme.bodySmall?.color?.withValues(alpha: 0.5)),
                    const SizedBox(height: 12),
                    Text("No reviews yet for this product", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: theme.textTheme.titleMedium?.color)),
                    const SizedBox(height: 6),
                    Text(
                      _canRate
                          ? "You bought this item! Share your feedback with other buyers."
                          : "Reviews from verified buyers will appear here once orders are delivered.",
                      textAlign: TextAlign.center,
                      style: TextStyle(color: theme.textTheme.bodySmall?.color, fontSize: 13),
                    ),
                  ],
                ),
              );
            }

            final reviews = snapshot.data!;
            return ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: reviews.length,
              separatorBuilder: (_, __) => const SizedBox(height: 16),
              itemBuilder: (context, index) {
                return _ReviewCard(review: reviews[index]);
              },
            );
          },
        ),
      ],
    );
  }

  void _showReviewBottomSheet(ThemeData theme) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          return Container(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(ctx).viewInsets.bottom,
              top: 24,
              left: 24,
              right: 24,
            ),
            decoration: BoxDecoration(
              color: theme.cardColor,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(color: theme.dividerColor, borderRadius: BorderRadius.circular(2)),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text("Rate this produce", style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: theme.textTheme.headlineMedium?.color)),
                  const SizedBox(height: 6),
                  Text("Share your feedback about '$_name'", style: TextStyle(color: theme.textTheme.bodySmall?.color, fontSize: 14)),
                  const SizedBox(height: 20),
                  Center(
                    child: RatingBar.builder(
                      initialRating: _userRating,
                      minRating: 1,
                      direction: Axis.horizontal,
                      allowHalfRating: true,
                      itemCount: 5,
                      itemPadding: const EdgeInsets.symmetric(horizontal: 4.0),
                      itemBuilder: (context, _) => const Icon(Icons.star_rounded, color: Color(0xFFF59E0B)),
                      onRatingUpdate: (rating) => setModalState(() => _userRating = rating),
                    ),
                  ),
                  const SizedBox(height: 20),
                  TextField(
                    controller: _commentController,
                    maxLines: 4,
                    decoration: InputDecoration(
                      hintText: "How was the crop quality, packaging, and freshness?",
                      filled: true,
                      fillColor: theme.brightness == Brightness.dark ? AppColors.darkBackground : AppColors.primarySoft,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: theme.dividerColor)),
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: theme.dividerColor)),
                      contentPadding: const EdgeInsets.all(16),
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton(
                      onPressed: _isSubmitting
                          ? null
                          : () async {
                              if (_commentController.text.trim().isEmpty) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text("Please enter a review comment")),
                                );
                                return;
                              }

                              setModalState(() => _isSubmitting = true);
                              try {
                                await RatingService().submitRating(
                                  productId: _id,
                                  rating: _userRating,
                                  review: _commentController.text.trim(),
                                );
                                if (mounted) {
                                  Navigator.pop(ctx);
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(content: Text("Review submitted! Thank you."), backgroundColor: AppColors.primary),
                                  );
                                  _commentController.clear();
                                }
                              } catch (e) {
                                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $e")));
                              } finally {
                                setModalState(() => _isSubmitting = false);
                              }
                            },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                      child: _isSubmitting
                          ? const CircularProgressIndicator(color: Colors.white)
                          : const Text("Submit Review", style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
                    ),
                  ),
                  const SizedBox(height: 32),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _showZoomDialog(BuildContext context, int startIndex) {
    if (_images.isEmpty) return;
    int dialogPage = startIndex.clamp(0, _images.length - 1);
    final pageCtrl = PageController(initialPage: dialogPage);

    showDialog(
      context: context,
      barrierColor: Colors.black87,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return Scaffold(
              backgroundColor: Colors.black,
              appBar: AppBar(
                backgroundColor: Colors.black,
                iconTheme: const IconThemeData(color: Colors.white),
                title: Text(_name, style: const TextStyle(color: Colors.white, fontSize: 16)),
                actions: [
                  Padding(
                    padding: const EdgeInsets.only(right: 16),
                    child: Center(
                      child: Text(
                        "${dialogPage + 1} / ${_images.length}",
                        style: const TextStyle(color: Colors.white, fontSize: 15),
                      ),
                    ),
                  ),
                ],
              ),
              body: PageView.builder(
                controller: pageCtrl,
                onPageChanged: (i) => setDialogState(() => dialogPage = i),
                itemCount: _images.length,
                itemBuilder: (context, index) {
                  return InteractiveViewer(
                    panEnabled: true,
                    scaleEnabled: true,
                    minScale: 0.8,
                    maxScale: 5.0,
                    child: Center(
                      child: Image.network(
                        _images[index],
                        fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) => const Icon(Icons.image_not_supported_outlined, color: Colors.grey, size: 80),
                      ),
                    ),
                  );
                },
              ),
            );
          },
        );
      },
    ).then((_) => pageCtrl.dispose());
  }
}

class _ReviewCard extends StatelessWidget {
  final Map<String, dynamic> review;
  const _ReviewCard({required this.review});

  @override
  Widget build(BuildContext context) {
    DateTime date = DateTime.now();
    if (review['createdAt'] is Timestamp) {
      date = (review['createdAt'] as Timestamp).toDate();
    } else if (review['createdAt'] is String) {
      date = DateTime.tryParse(review['createdAt']) ?? DateTime.now();
    } else if (review['created_at'] is String) {
      date = DateTime.tryParse(review['created_at']) ?? DateTime.now();
    }
    final formattedDate = DateFormat('dd MMM yyyy').format(date);

    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 20,
            backgroundColor: isDark ? AppColors.accent.withValues(alpha: 0.22) : AppColors.primaryLight,
            backgroundImage: review['userPhoto'] != null ? NetworkImage(review['userPhoto']) : null,
            child: review['userPhoto'] == null
                ? Icon(Icons.person, color: isDark ? AppColors.primaryBright : AppColors.primary, size: 20)
                : null,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(review['userName'] ?? "Verified Buyer", style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: theme.textTheme.titleMedium?.color)),
                    Text(formattedDate, style: TextStyle(color: theme.textTheme.bodySmall?.color, fontSize: 12)),
                  ],
                ),
                const SizedBox(height: 4),
                RatingBarIndicator(
                  rating: ((review['rating'] ?? 5.0) as num).toDouble(),
                  itemBuilder: (context, _) => const Icon(Icons.star_rounded, color: Color(0xFFF59E0B)),
                  itemCount: 5,
                  itemSize: 15.0,
                  direction: Axis.horizontal,
                ),
                const SizedBox(height: 8),
                Text(
                  review['review'] ?? "",
                  style: TextStyle(color: theme.textTheme.bodyMedium?.color, fontSize: 14, height: 1.4),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
