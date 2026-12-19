import 'dart:async';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:agri_sell/controllers/category_controller.dart';
import 'package:agri_sell/controllers/product_controller.dart';
import 'package:agri_sell/models/category_model.dart';
import 'package:agri_sell/theme/app_theme.dart';
import 'package:agri_sell/views/widgets/product_card.dart';
import 'package:agri_sell/views/widgets/product_skeleton.dart';
import 'package:agri_sell/views/fragments/footer.dart';

class MainHomeScreen extends StatefulWidget {
  const MainHomeScreen({super.key});

  @override
  State<MainHomeScreen> createState() => _MainHomeScreenState();
}

class _MainHomeScreenState extends State<MainHomeScreen> {
  final ScrollController _mainScrollController = ScrollController();
  final ScrollController _freshArrivalsController = ScrollController();
  final ScrollController _categoryScrollController = ScrollController();
  final PageController _bannerController = PageController();

  final TextEditingController _searchController = TextEditingController();
  final RxString _searchQuery = ''.obs;
  final RxString _sortBy = 'default'.obs; // 'default', 'price_asc', 'price_desc', 'rating'

  int _currentBannerIndex = 0;
  Timer? _bannerTimer;
  Timer? _searchDebounce;

  ProductController get _pc => ProductController.to;

  final List<Map<String, dynamic>> _banners = [
    {
      'title': 'Farm Fresh Harvest',
      'subtitle': 'Harvested today, delivered tomorrow directly to your doorstep.',
      'badge': '100% ORGANIC DIRECT',
      'code': 'CODE: FRESH20',
      'action': 'Explore Fresh',
      'colors': [const Color(0xFF0F172A), const Color(0xFF1E3A8A), const Color(0xFF0284C7)],
      'icon': Icons.eco_rounded,
    },
    {
      'title': 'Bulk Agricultural Wholesale',
      'subtitle': 'Volume pricing on premium wheat, rice, pulses, and organic fertilizers.',
      'badge': 'DIRECT FARM SAVINGS',
      'code': 'UP TO 30% OFF',
      'action': 'View Grains',
      'colors': [const Color(0xFF1E1B4B), const Color(0xFF312E81), const Color(0xFF4338CA)],
      'icon': Icons.inventory_2_rounded,
    },
    {
      'title': 'Quality Verified Farmers',
      'subtitle': 'Inspected for pesticide-free cultivation, ripeness, and soil purity.',
      'badge': 'GOVERNMENT CERTIFIED',
      'code': 'TRUSTED HARVEST',
      'action': 'Shop Verified',
      'colors': [const Color(0xFF0C4A6E), const Color(0xFF0369A1), const Color(0xFF0EA5E9)],
      'icon': Icons.verified_user_rounded,
    },
  ];

  @override
  void initState() {
    super.initState();

    // Auto-advance promo banners
    _bannerTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (_bannerController.hasClients) {
        final nextIndex = (_currentBannerIndex + 1) % _banners.length;
        _bannerController.animateToPage(
          nextIndex,
          duration: const Duration(milliseconds: 600),
          curve: Curves.easeInOutCubic,
        );
      }
    });

    // Pagination listeners
    _mainScrollController.addListener(() {
      if (_mainScrollController.position.pixels >=
          _mainScrollController.position.maxScrollExtent - 250) {
        _pc.fetchBatch(isFresh: false, isMore: true);
      }
    });

    _freshArrivalsController.addListener(() {
      if (_freshArrivalsController.position.pixels >=
          _freshArrivalsController.position.maxScrollExtent - 200) {
        _pc.fetchBatch(isFresh: true, isMore: true);
      }
    });

    // Ensure initial catalog & category data is loaded without duplicating onInit work
    _pc.ensureInitialLoaded();
    CategoryController.to.fetchCategories();
  }

  @override
  void dispose() {
    _bannerTimer?.cancel();
    _searchDebounce?.cancel();
    _bannerController.dispose();
    _searchController.dispose();
    _mainScrollController.dispose();
    _freshArrivalsController.dispose();
    _categoryScrollController.dispose();
    super.dispose();
  }

  void _onCategorySelected(String? category) {
    _pc.updateCategory(category);
  }

  void _scrollFreshArrivals(bool forward) {
    if (!_freshArrivalsController.hasClients) return;
    const double step = 320.0;
    final double target = forward
        ? (_freshArrivalsController.offset + step).clamp(0.0, _freshArrivalsController.position.maxScrollExtent)
        : (_freshArrivalsController.offset - step).clamp(0.0, _freshArrivalsController.position.maxScrollExtent);

    _freshArrivalsController.animateTo(
      target,
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOutCubic,
    );
  }

  List<ProductDoc> _filterAndSort(List<ProductDoc> items) {
    final query = _searchQuery.value.trim().toLowerCase();
    List<ProductDoc> result = items;

    if (query.isNotEmpty) {
      result = result.where((item) => item.searchText.contains(query)).toList();
    }

    // Apply sorting
    final sorted = List<ProductDoc>.from(result);
    switch (_sortBy.value) {
      case 'price_asc':
        sorted.sort((a, b) => ((a.data()['price'] as num?) ?? 0).compareTo((b.data()['price'] as num?) ?? 0));
        break;
      case 'price_desc':
        sorted.sort((a, b) => ((b.data()['price'] as num?) ?? 0).compareTo((a.data()['price'] as num?) ?? 0));
        break;
      case 'rating':
        sorted.sort((a, b) => ((b.data()['rating'] as num?) ?? 0).compareTo((a.data()['rating'] as num?) ?? 0));
        break;
      default:
        break;
    }
    return sorted;
  }

  @override
  Widget build(BuildContext context) {
    final double screenWidth = MediaQuery.of(context).size.width;
    final bool isDesktop = screenWidth >= 900;
    final bool isTablet = screenWidth >= 600 && screenWidth < 900;
    final theme = Theme.of(context);

    final double cardWidth = isDesktop ? 260 : (isTablet ? 230 : 205);
    const double horizontalListHeight = 360;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: RefreshIndicator(
        color: AppColors.primary,
        onRefresh: () async {
          await Future.wait([
            _pc.fetchBatch(isFresh: true, forceRefresh: true),
            _pc.fetchBatch(isFresh: false, forceRefresh: true),
            CategoryController.to.fetchCategories(forceRefresh: true),
          ]);
        },
        child: CustomScrollView(
          controller: _mainScrollController,
          physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
          slivers: [
            // ─── 1. HERO PROMO CAROUSEL ─────────────────────────────────────
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: isDesktop ? 28.0 : 16.0,
                  vertical: 16.0,
                ),
                child: _buildHeroCarousel(isDesktop),
              ),
            ),

            // ─── 2. VALUE PROPS (TRUST BADGES) ──────────────────────────────
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: isDesktop ? 28.0 : 16.0),
                child: _buildTrustBadges(theme),
              ),
            ),

            // ─── 3. SEARCH & SORT CONTROLS ──────────────────────────────────
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  isDesktop ? 28.0 : 16.0,
                  20.0,
                  isDesktop ? 28.0 : 16.0,
                  8.0,
                ),
                child: _buildSearchBarAndFilters(theme, isDesktop),
              ),
            ),

            // ─── 4. TOP CATEGORIES SECTION (ONLY NON-EMPTY CATEGORIES) ──────
            SliverToBoxAdapter(
              child: Obx(() {
                final catCtrl = CategoryController.to;
                final categories = catCtrl.nonEmptyCategories;

                if (categories.isEmpty) {
                  return const SizedBox.shrink();
                }

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: EdgeInsets.only(
                        left: isDesktop ? 28.0 : 16.0,
                        top: 20.0,
                        bottom: 10.0,
                        right: isDesktop ? 28.0 : 16.0,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(7),
                                  decoration: BoxDecoration(
                                    color: AppColors.primary.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: const Icon(Icons.category_rounded, size: 20, color: AppColors.primary),
                                ),
                                const SizedBox(width: 10),
                                const Expanded(
                                  child: Text(
                                    "Explore Categories",
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 19,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -0.4,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Obx(() {
                            final hasFilter = _pc.selectedCategory.isNotEmpty;
                            return TextButton.icon(
                              style: TextButton.styleFrom(
                                foregroundColor: hasFilter ? Colors.redAccent : AppColors.primary,
                              ),
                              onPressed: () => _onCategorySelected(null),
                              icon: Icon(hasFilter ? Icons.close : Icons.arrow_forward_rounded, size: 16),
                              label: Text(
                                hasFilter ? "Clear Filter" : "See All",
                                style: const TextStyle(fontWeight: FontWeight.w700),
                              ),
                            );
                          }),
                        ],
                      ),
                    ),
                    SizedBox(
                      height: 110,
                      child: ListView.builder(
                        controller: _categoryScrollController,
                        primary: false,
                        padding: EdgeInsets.symmetric(horizontal: isDesktop ? 28 : 16),
                        scrollDirection: Axis.horizontal,
                        physics: const BouncingScrollPhysics(),
                        itemCount: categories.length + 1,
                        itemBuilder: (context, index) => _buildCategoryCard(
                          index: index,
                          categories: categories,
                          theme: theme,
                        ),
                      ),
                    ),
                  ],
                );
              }),
            ),

            // ─── 5. FRESH ARRIVALS (HORIZONTAL SHOWCASE) ────────────────────
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.only(
                  left: isDesktop ? 28.0 : 16.0,
                  top: 32.0,
                  bottom: 14.0,
                  right: isDesktop ? 28.0 : 16.0,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  gradient: AppColors.buttonGradient,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: const Text(
                                  "FRESH",
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              const Expanded(
                                child: Text(
                                  "Fresh Arrivals",
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 19,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.4,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            "Direct from farmers • Harvested within 48 hours",
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: theme.textTheme.bodySmall?.color,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (isDesktop)
                      Row(
                        children: [
                          IconButton(
                            icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 16),
                            onPressed: () => _scrollFreshArrivals(false),
                            tooltip: "Scroll Left",
                            style: IconButton.styleFrom(
                              backgroundColor: theme.cardColor,
                              shape: const CircleBorder(),
                              elevation: 1,
                            ),
                          ),
                          const SizedBox(width: 8),
                          IconButton(
                            icon: const Icon(Icons.arrow_forward_ios_rounded, size: 16),
                            onPressed: () => _scrollFreshArrivals(true),
                            tooltip: "Scroll Right",
                            style: IconButton.styleFrom(
                              backgroundColor: theme.cardColor,
                              shape: const CircleBorder(),
                              elevation: 1,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),

            SliverToBoxAdapter(
              child: Obx(() {
                if (_pc.isLoadingFresh.value) {
                  return SizedBox(
                    height: horizontalListHeight,
                    child: ProductSkeleton.horizontalSkeleton(count: 4, cardWidth: cardWidth),
                  );
                }

                final within48h = _pc.freshProducts
                    .where((doc) => ProductController.isAddedWithin48Hours(doc.data()))
                    .toList();
                final displayed = _filterAndSort(within48h);

                if (displayed.isEmpty) {
                  return Padding(
                    padding: EdgeInsets.symmetric(horizontal: isDesktop ? 28 : 16, vertical: 8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 20),
                      decoration: BoxDecoration(
                        color: theme.cardColor,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: theme.dividerColor.withValues(alpha: 0.5)),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.schedule_rounded, size: 28, color: AppColors.primary.withValues(alpha: 0.7)),
                          const SizedBox(width: 12),
                          Flexible(
                            child: Text(
                              "No fresh arrivals added within the last 48 hours",
                              style: TextStyle(
                                color: theme.textTheme.bodySmall?.color,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                return SizedBox(
                  height: horizontalListHeight,
                  child: ListView.builder(
                    controller: _freshArrivalsController,
                    padding: EdgeInsets.symmetric(horizontal: isDesktop ? 28 : 16, vertical: 8),
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    itemCount: displayed.length + (_pc.isFetchingMoreFresh.value ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (index == displayed.length) {
                        return Container(
                          width: cardWidth,
                          margin: const EdgeInsets.only(right: 16),
                          child: ProductSkeleton(isHorizontal: true),
                        );
                      }
                      final doc = displayed[index];
                      return RepaintBoundary(
                        child: Container(
                          width: cardWidth,
                          margin: const EdgeInsets.only(right: 16),
                          child: ProductCard(product: doc.data()),
                        ),
                      );
                    },
                  ),
                );
              }),
            ),

            // ─── 6. ALL PRODUCTS / MARKETPLACE GRID ─────────────────────────
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.only(
                  left: isDesktop ? 28.0 : 16.0,
                  top: 36.0,
                  bottom: 14.0,
                  right: isDesktop ? 28.0 : 16.0,
                ),
                child: Obx(() {
                  final activeCategory = _pc.selectedCategory.value;
                  return Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    activeCategory.isEmpty ? "All Harvest Products" : activeCategory,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 19,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -0.4,
                                    ),
                                  ),
                                ),
                                if (activeCategory.isNotEmpty) ...[
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: AppColors.primary.withValues(alpha: 0.15),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Text(
                                      "Filtered",
                                      style: TextStyle(
                                        color: theme.brightness == Brightness.dark
                                            ? AppColors.primaryBright
                                            : AppColors.primaryDark,
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(
                              "Transparent pricing directly from verified growers",
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12.5,
                                color: theme.textTheme.bodySmall?.color,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  );
                }),
              ),
            ),

            Obx(() {
              if (_pc.isLoadingLatest.value) {
                return ProductSkeleton.gridSkeleton(count: 6, screenWidth: screenWidth);
              }

              final displayed = _filterAndSort(_pc.latestProducts);

              if (displayed.isEmpty) {
                return SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 48),
                    child: Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(22),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withValues(alpha: 0.1),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.search_off_rounded, size: 52, color: AppColors.primary),
                          ),
                          const SizedBox(height: 16),
                          const Text(
                            "No products found",
                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            _searchQuery.isNotEmpty
                                ? "No matching crops or supplies found for \"${_searchQuery.value}\"."
                                : "No products available under the selected filters.",
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: theme.textTheme.bodySmall?.color?.withValues(alpha: 0.7),
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 20),
                          ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                            onPressed: () {
                              _searchController.clear();
                              _searchQuery.value = '';
                              _onCategorySelected(null);
                            },
                            icon: const Icon(Icons.restart_alt_rounded, size: 18),
                            label: const Text("Reset All Filters"),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }

              final int crossAxisCount = screenWidth >= 1350
                  ? 4
                  : (screenWidth >= 950 ? 3 : (screenWidth >= 600 ? 2 : (screenWidth >= 380 ? 2 : 1)));

              final double childAspectRatio = screenWidth >= 1350
                  ? 0.72
                  : (screenWidth >= 950 ? 0.70 : (screenWidth >= 600 ? 0.68 : 0.65));

              return SliverPadding(
                padding: EdgeInsets.symmetric(
                  horizontal: isDesktop ? 28.0 : 16.0,
                  vertical: 8.0,
                ),
                sliver: SliverGrid(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: crossAxisCount,
                    childAspectRatio: childAspectRatio,
                    crossAxisSpacing: 16,
                    mainAxisSpacing: 16,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final doc = displayed[index];
                      return RepaintBoundary(
                        child: ProductCard(product: doc.data()),
                      );
                    },
                    childCount: displayed.length,
                  ),
                ),
              );
            }),

            // Pagination loading indicator
            Obx(() => _pc.isFetchingMoreLatest.value
                ? const SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.symmetric(vertical: 24),
                      child: Center(
                        child: CircularProgressIndicator(color: AppColors.primary, strokeWidth: 2.5),
                      ),
                    ),
                  )
                : const SliverPadding(padding: EdgeInsets.zero)),

            const SliverToBoxAdapter(child: SizedBox(height: 40)),

            // ─── 7. MODERN FOOTER ───────────────────────────────────────────
            const SliverToBoxAdapter(
              child: FooterFragment(),
            ),
          ],
        ),
      ),
    );
  }

  // ─── HERO CAROUSEL ──────────────────────────────────────────────────────────
  Widget _buildHeroCarousel(bool isDesktop) {
    return Column(
      children: [
        SizedBox(
          height: isDesktop ? 210 : 170,
          child: PageView.builder(
            controller: _bannerController,
            onPageChanged: (idx) => setState(() => _currentBannerIndex = idx),
            itemCount: _banners.length,
            itemBuilder: (context, index) {
              final b = _banners[index];
              return Container(
                margin: const EdgeInsets.symmetric(horizontal: 4),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: b['colors'] as List<Color>,
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(22),
                  boxShadow: [
                    BoxShadow(
                      color: (b['colors'][0] as Color).withValues(alpha: 0.35),
                      blurRadius: 18,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Stack(
                  children: [
                    Positioned(
                      right: -20,
                      bottom: -20,
                      child: Icon(
                        b['icon'] as IconData,
                        size: isDesktop ? 190 : 140,
                        color: Colors.white.withValues(alpha: 0.12),
                      ),
                    ),
                    Padding(
                      padding: EdgeInsets.all(isDesktop ? 28.0 : 18.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.22),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  b['badge'],
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 0.8,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFBBF24),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  b['code'],
                                  style: const TextStyle(
                                    color: Color(0xFF78350F),
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text(
                            b['title'],
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: isDesktop ? 26 : 20,
                              fontWeight: FontWeight.w900,
                              letterSpacing: -0.5,
                            ),
                          ),
                          const SizedBox(height: 5),
                          ConstrainedBox(
                            constraints: BoxConstraints(maxWidth: isDesktop ? 520 : 290),
                            child: Text(
                              b['subtitle'],
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.92),
                                fontSize: isDesktop ? 13.5 : 11.5,
                                height: 1.35,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(_banners.length, (idx) {
            final isActive = idx == _currentBannerIndex;
            return AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              margin: const EdgeInsets.symmetric(horizontal: 3),
              height: 4,
              width: isActive ? 24 : 7,
              decoration: BoxDecoration(
                color: isActive ? AppColors.primary : Theme.of(context).dividerColor,
                borderRadius: BorderRadius.circular(2),
              ),
            );
          }),
        ),
      ],
    );
  }

  // ─── TRUST BADGES BAR ───────────────────────────────────────────────────────
  Widget _buildTrustBadges(ThemeData theme) {
    final items = [
      {'icon': Icons.eco_rounded, 'title': '100% Farm Sourced', 'color': AppColors.primary},
      {'icon': Icons.bolt_rounded, 'title': 'Express Dispatch', 'color': const Color(0xFFF59E0B)},
      {'icon': Icons.verified_rounded, 'title': 'Verified Growers', 'color': const Color(0xFF3B82F6)},
      {'icon': Icons.shield_rounded, 'title': 'Buyer Protection', 'color': const Color(0xFF8B5CF6)},
    ];

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 20),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.dividerColor.withValues(alpha: 0.6)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isNarrow = constraints.maxWidth < 620;
          if (isNarrow) {
            return Wrap(
              spacing: 20,
              runSpacing: 10,
              alignment: WrapAlignment.spaceAround,
              children: items.map((it) {
                return Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(it['icon'] as IconData, size: 17, color: it['color'] as Color),
                    const SizedBox(width: 8),
                    Text(
                      it['title'] as String,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: theme.textTheme.bodyMedium?.color?.withValues(alpha: 0.85),
                      ),
                    ),
                  ],
                );
              }).toList(),
            );
          }
          return Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: items.map((it) {
              return Row(
                children: [
                  Icon(it['icon'] as IconData, size: 19, color: it['color'] as Color),
                  const SizedBox(width: 8),
                  Text(
                    it['title'] as String,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: theme.textTheme.bodyMedium?.color?.withValues(alpha: 0.85),
                    ),
                  ),
                ],
              );
            }).toList(),
          );
        },
      ),
    );
  }

  // ─── SEARCH & FILTERS BAR ───────────────────────────────────────────────────
  Widget _buildSearchBarAndFilters(ThemeData theme, bool isDesktop) {
    return Row(
      children: [
        // Search Input
        Expanded(
          child: Container(
            height: 48,
            decoration: BoxDecoration(
              color: theme.cardColor,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: theme.dividerColor.withValues(alpha: 0.6)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.02),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: TextField(
              controller: _searchController,
              onChanged: (val) {
                _searchDebounce?.cancel();
                if (val.isEmpty) {
                  _searchQuery.value = '';
                } else {
                  _searchDebounce = Timer(const Duration(milliseconds: 120), () {
                    if (mounted) _searchQuery.value = val;
                  });
                }
              },
              decoration: InputDecoration(
                hintText: "Search seeds, grains, fruits, vegetables, spices...",
                hintStyle: TextStyle(
                  fontSize: 13.5,
                  color: theme.textTheme.bodySmall?.color,
                ),
                prefixIcon: const Icon(Icons.search_rounded, color: AppColors.primary, size: 20),
                suffixIcon: Obx(() => _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.close_rounded, size: 18),
                        onPressed: () {
                          _searchController.clear();
                          _searchQuery.value = '';
                        },
                      )
                    : const SizedBox.shrink()),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),

        // Sort Menu Button
        Obx(() {
          final currentSort = _sortBy.value;
          final bool isSorted = currentSort != 'default';
          return PopupMenuButton<String>(
            tooltip: "Sort items",
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: theme.dividerColor.withValues(alpha: 0.6)),
            ),
            offset: const Offset(0, 52),
            onSelected: (val) => _sortBy.value = val,
            child: Container(
              height: 48,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: theme.cardColor,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isSorted ? AppColors.primary : theme.dividerColor.withValues(alpha: 0.6),
                  width: isSorted ? 1.5 : 1,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.sort_rounded,
                    size: 19,
                    color: isSorted ? AppColors.primary : theme.textTheme.bodyMedium?.color?.withValues(alpha: 0.7),
                  ),
                  if (isDesktop) ...[
                    const SizedBox(width: 8),
                    Text(
                      _sortLabel(currentSort),
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: isSorted ? AppColors.primary : null,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            itemBuilder: (context) => [
              _buildSortItem('default', 'Default Order', currentSort),
              _buildSortItem('price_asc', 'Price: Low to High', currentSort),
              _buildSortItem('price_desc', 'Price: High to Low', currentSort),
              _buildSortItem('rating', 'Highest Rated', currentSort),
            ],
          );
        }),
      ],
    );
  }

  String _sortLabel(String sort) {
    switch (sort) {
      case 'price_asc':
        return 'Price: Low';
      case 'price_desc':
        return 'Price: High';
      case 'rating':
        return 'Top Rated';
      default:
        return 'Sort by';
    }
  }

  PopupMenuItem<String> _buildSortItem(String value, String label, String current) {
    final isSelected = value == current;
    return PopupMenuItem<String>(
      value: value,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
              color: isSelected ? AppColors.primary : null,
            ),
          ),
          if (isSelected) const Icon(Icons.check, size: 16, color: AppColors.primary),
        ],
      ),
    );
  }

  // ─── CATEGORY CARD ──────────────────────────────────────────────────────────
  Widget _buildCategoryCard({
    required int index,
    required List<CategoryModel> categories,
    required ThemeData theme,
  }) {
    String name;
    IconData icon;
    Color color;

    if (index == 0) {
      name = 'All';
      icon = Icons.grid_view_rounded;
      color = AppColors.primary;
    } else {
      final cat = categories[index - 1];
      name = cat.name;
      icon = cat.categoryIcon;
      color = cat.categoryColor;
    }

    final isSelected = (index == 0 && _pc.selectedCategory.isEmpty) ||
        (_pc.selectedCategory.value.toLowerCase() == name.toLowerCase());

    return GestureDetector(
      onTap: () => _onCategorySelected(index == 0 ? null : name),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        width: 88,
        margin: const EdgeInsets.only(right: 12, top: 4, bottom: 6),
        decoration: BoxDecoration(
          color: isSelected ? color.withValues(alpha: 0.12) : theme.cardColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? color : theme.dividerColor.withValues(alpha: 0.6),
            width: isSelected ? 2 : 1,
          ),
          boxShadow: isSelected
              ? [BoxShadow(color: color.withValues(alpha: 0.25), blurRadius: 10, offset: const Offset(0, 4))]
              : [BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 6, offset: const Offset(0, 2))],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              height: 44,
              width: 44,
              decoration: BoxDecoration(
                color: isSelected ? color : color.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                color: isSelected ? Colors.white : color,
                size: 22,
              ),
            ),
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4.0),
              child: Text(
                name,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                  color: isSelected
                    ? (theme.brightness == Brightness.dark
                        ? Colors.white
                        : Color.lerp(color, Colors.black, 0.35))
                    : theme.textTheme.bodyMedium?.color,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
