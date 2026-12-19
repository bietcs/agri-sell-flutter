import 'package:agri_sell/controllers/search/search_controller.dart';
import 'package:agri_sell/views/widgets/product_card.dart';
import '../../services/api/catalog_api_service.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:shimmer/shimmer.dart';

class SearchPage extends StatelessWidget {
  const SearchPage({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final controller = Get.put(SearchPageController());

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: Column(
        children: [
          // CUSTOM APP BAR
          Container(
            width: double.infinity,
            height: 70 + MediaQuery.of(context).padding.top,
            padding: EdgeInsets.only(top: MediaQuery.of(context).padding.top),
            decoration: BoxDecoration(
              color: theme.cardColor,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.03),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Center(
              child: Container(
                width: double.infinity,
                constraints: const BoxConstraints(maxWidth: 800),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    IconButton(
                      icon: Icon(Icons.arrow_back_ios_new_rounded, size: 20, color: theme.textTheme.bodyLarge?.color),
                      onPressed: () => context.pop(),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: TextField(
                        controller: controller.searchTextController,
                        autofocus: true,
                        style: TextStyle(color: theme.textTheme.bodyLarge?.color, fontWeight: FontWeight.w500),
                        onChanged: (val) => controller.performSearch(val),
                        onSubmitted: (val) => controller.performSearch(val),
                        decoration: InputDecoration(
                          hintText: "Search seeds, crops, fertilizers...",
                          hintStyle: TextStyle(color: theme.textTheme.bodySmall?.color?.withOpacity(0.5)),
                          border: InputBorder.none,
                          suffixIcon: SizedBox(
                            width: 100,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Obx(() => controller.searchText.value.isNotEmpty
                                    ? IconButton(
                                        icon: const Icon(Icons.cancel_rounded, size: 20, color: Colors.grey),
                                        onPressed: () => controller.clearSearch(),
                                      )
                                    : const SizedBox.shrink()),
                                Obx(() => IconButton(
                                      icon: Icon(
                                        controller.isListening.value ? Icons.mic_rounded : Icons.mic_none_rounded,
                                        color: controller.isListening.value ? Colors.redAccent : theme.primaryColor,
                                      ),
                                      onPressed: () => controller.toggleListening(),
                                    )),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // RESULTS AREA
          Expanded(
            child: Stack(
              children: [
                Column(
                  children: [
                    // Dynamic Header (Result Count)
                    Obx(() {
                      if (controller.searchText.value.isEmpty || controller.isLoading.value) {
                        return const SizedBox.shrink();
                      }
                      return _buildResultHeader(theme, controller);
                    }),
                    
                    Expanded(
                      child: Obx(() {
                        if (controller.isLoading.value) {
                          return _buildSkeletonGrid(context);
                        }

                        if (controller.searchText.value.isEmpty) {
                          return _buildPlaceholder(theme, controller);
                        }

                        if (controller.searchResults.isEmpty) {
                          return _buildNoResults(theme);
                        }

                        return _buildResultsGrid(controller);
                      }),
                    ),
                  ],
                ),
                
                // Voice Listening Overlay (Enhanced)
                Obx(() => controller.isListening.value
                    ? _buildVoiceOverlay(context, controller)
                    : const SizedBox.shrink()),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildResultHeader(ThemeData theme, SearchPageController controller) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
      child: Row(
        children: [
          Text(
            "Search results for ",
            style: TextStyle(color: theme.textTheme.bodySmall?.color, fontSize: 13),
          ),
          Text(
            "'${controller.searchText.value}'",
            style: TextStyle(color: theme.primaryColor, fontWeight: FontWeight.bold, fontSize: 13),
          ),
        ],
      ),
    );
  }

  Widget _buildVoiceOverlay(BuildContext context, SearchPageController controller) {
    return Container(
      color: Colors.black.withOpacity(0.85),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            TweenAnimationBuilder<double>(
              duration: const Duration(milliseconds: 600),
              tween: Tween(begin: 1.0, end: 1.3),
              curve: Curves.easeInOut,
              builder: (context, scale, child) {
                return Transform.scale(
                  scale: scale,
                  child: Container(
                    padding: const EdgeInsets.all(40),
                    decoration: BoxDecoration(
                      color: Colors.redAccent.withOpacity(0.15),
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.redAccent.withOpacity(0.5), width: 3),
                    ),
                    child: const Icon(Icons.mic_rounded, color: Colors.white, size: 60),
                  ),
                );
              },
            ),
            const SizedBox(height: 40),
            const Text(
              "Listening to you...",
              style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900, letterSpacing: -0.5),
            ),
            const SizedBox(height: 12),
            Text(
              "Try saying 'Fresh Tomato' or 'Wheat Seeds'",
              style: TextStyle(color: Colors.white.withOpacity(0.6), fontSize: 14),
            ),
            const SizedBox(height: 60),
            ElevatedButton(
              onPressed: () => controller.toggleListening(),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white10,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
              ),
              child: const Text("Stop Listening"),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSkeletonGrid(BuildContext context) {
    return GridView.builder(
      padding: const EdgeInsets.all(16),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        childAspectRatio: 0.68,
        crossAxisSpacing: 16,
        mainAxisSpacing: 16,
      ),
      itemCount: 6,
      itemBuilder: (context, index) {
        return Shimmer.fromColors(
          baseColor: Colors.grey[200]!,
          highlightColor: Colors.grey[100]!,
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
            ),
          ),
        );
      },
    );
  }

  Widget _buildPlaceholder(ThemeData theme, SearchPageController controller) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // SUGGESTED PRODUCTS (LIVE Verification)
          _buildSuggestedProducts(theme, controller),
          const SizedBox(height: 40),
          
          // RECENT SEARCHES
          Obx(() => controller.recentSearches.isNotEmpty
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text("Recent Searches",
                            style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: theme.textTheme.bodyLarge?.color,
                                letterSpacing: -0.5)),
                        TextButton(
                          onPressed: () => controller.clearHistory(),
                          child: const Text("Clear All", style: TextStyle(color: Colors.redAccent, fontSize: 12, fontWeight: FontWeight.bold)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: controller.recentSearches.map((term) {
                        return Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          decoration: BoxDecoration(
                            color: theme.cardColor,
                            borderRadius: BorderRadius.circular(30),
                            border: Border.all(color: theme.dividerColor.withOpacity(0.05)),
                          ),
                          child: InkWell(
                            onTap: () {
                              controller.searchTextController.text = term;
                              controller.performSearch(term);
                            },
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.history_rounded, size: 14, color: theme.primaryColor),
                                const SizedBox(width: 8),
                                Text(term, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
                                const SizedBox(width: 8),
                                GestureDetector(
                                  onTap: () => controller.removeFromHistory(term),
                                  child: const Icon(Icons.close_rounded, size: 14, color: Colors.grey),
                                ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 40),
                  ],
                )
              : const SizedBox.shrink()),

          Text("Trending Categories",
              style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: theme.textTheme.bodyLarge?.color,
                  letterSpacing: -0.5)),
          const SizedBox(height: 16),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: controller.trendingCategories.map((cat) {
              return ActionChip(
                backgroundColor: theme.cardColor,
                avatar: Icon(_getIcon(cat['icon']), size: 18, color: theme.primaryColor),
                label: Text(cat['name'], style: TextStyle(color: theme.textTheme.bodyLarge?.color)),
                onPressed: () {
                  controller.searchTextController.text = cat['name'];
                  controller.performSearch(cat['name']);
                },
              );
            }).toList(),
          ),
          const SizedBox(height: 40),
          Center(
            child: Column(
              children: [
                Icon(Icons.search_rounded, size: 64, color: theme.disabledColor.withOpacity(0.2)),
                const SizedBox(height: 16),
                Text("Search for anything related to agriculture",
                    textAlign: TextAlign.center,
                    style: TextStyle(color: theme.disabledColor)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNoResults(ThemeData theme) {
    return SingleChildScrollView(
      child: Column(
        children: [
          const SizedBox(height: 60),
          Icon(Icons.search_off_rounded, size: 80, color: theme.disabledColor.withOpacity(0.2)),
          const SizedBox(height: 24),
          const Text("No products found",
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Text("Try different keywords or check your spelling",
              style: TextStyle(color: theme.disabledColor)),
          const SizedBox(height: 48),
          
          // Fallback / Discovery Section
          _buildDiscoverSection(theme),
        ],
      ),
    );
  }

  Widget _buildDiscoverSection(ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            children: [
              Icon(Icons.explore_outlined, size: 20, color: theme.primaryColor),
              const SizedBox(width: 10),
              const Text("Discover Products",
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, letterSpacing: -0.5)),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 310,
          child: FutureBuilder<List<Map<String, dynamic>>>(
            future: CatalogApiService().getProductList(limit: 10),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator(color: Colors.green));
              }
              final docs = snapshot.data ?? [];
              if (docs.isEmpty) {
                return Center(
                  child: Text("No products available in the store yet.",
                      style: TextStyle(color: theme.disabledColor, fontSize: 13)),
                );
              }
              return ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                scrollDirection: Axis.horizontal,
                itemCount: docs.length,
                itemBuilder: (context, index) {
                  final data = docs[index];
                  return Container(
                    width: 160,
                    margin: const EdgeInsets.only(right: 16),
                    child: ProductCard(product: data),
                  );
                },
              );
            },
          ),
        ),
        const SizedBox(height: 40),
      ],
    );
  }

  Widget _buildResultsGrid(SearchPageController controller) {
    return GridView.builder(
      padding: const EdgeInsets.all(16),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        childAspectRatio: 0.75,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
      ),
      itemCount: controller.searchResults.length,
      itemBuilder: (context, index) {
        return ProductCard(product: controller.searchResults[index]);
      },
    );
  }

  IconData _getIcon(String iconName) {
    switch (iconName) {
      case 'eco': return Icons.eco_rounded;
      case 'apple': return Icons.apple_rounded;
      case 'grass': return Icons.grass_rounded;
      case 'water_drop': return Icons.water_drop_rounded;
      default: return Icons.category_rounded;
    }
  }

  Widget _buildSuggestedProducts(ThemeData theme, SearchPageController controller) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.auto_awesome_rounded, size: 20, color: theme.primaryColor),
            const SizedBox(width: 10),
            const Text("Suggested for You",
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, letterSpacing: -0.5)),
          ],
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 310,
          child: FutureBuilder<List<Map<String, dynamic>>>(
            future: CatalogApiService().getProductList(limit: 10),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator(color: Colors.green));
              }
              if (snapshot.hasError) return const Center(child: Text("Error loading suggestions"));
              final docs = snapshot.data ?? [];
              if (docs.isEmpty) {
                return Center(
                  child: Text("No products available yet. Add some to see results!",
                      textAlign: TextAlign.center,
                      style: TextStyle(color: theme.disabledColor, fontSize: 13)),
                );
              }
              return ListView.builder(
                padding: EdgeInsets.zero,
                scrollDirection: Axis.horizontal,
                itemCount: docs.length,
                itemBuilder: (context, index) {
                  final data = docs[index];
                  return Container(
                    width: 200,
                    margin: const EdgeInsets.only(right: 16),
                    child: ProductCard(product: data),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}

