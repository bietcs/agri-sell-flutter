import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';

class ProductSkeleton extends StatelessWidget {
  final bool isHorizontal;
  const ProductSkeleton({super.key, this.isHorizontal = false});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final baseColor = isDark ? const Color(0xFF152038) : const Color(0xFFE2E8F2);
    final highlightColor = isDark ? const Color(0xFF223254) : const Color(0xFFF4F7FC);
    final blockColor = isDark ? const Color(0xFF1B2947) : Colors.white;

    return Shimmer.fromColors(
      baseColor: baseColor,
      highlightColor: highlightColor,
      child: Container(
        decoration: BoxDecoration(
          color: blockColor,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Image Section Skeleton
            Expanded(
              flex: 5,
              child: Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: blockColor,
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(16),
                    topRight: Radius.circular(16),
                  ),
                ),
              ),
            ),
            // Details Section Skeleton
            Padding(
              padding: const EdgeInsets.all(14.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(width: 16, height: 16, color: blockColor),
                      const SizedBox(width: 4),
                      Container(width: 48, height: 12, color: blockColor),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Container(width: double.infinity, height: 16, color: blockColor),
                  const SizedBox(height: 4),
                  Container(width: 100, height: 12, color: blockColor),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(width: 60, height: 16, color: blockColor),
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: blockColor,
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static Widget gridSkeleton({int count = 6, required double screenWidth}) {
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      sliver: SliverGrid(
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: screenWidth >= 1350
              ? 4
              : (screenWidth >= 950 ? 3 : (screenWidth >= 600 ? 2 : (screenWidth >= 380 ? 2 : 1))),
          childAspectRatio: 0.70,
          crossAxisSpacing: 16,
          mainAxisSpacing: 16,
        ),
        delegate: SliverChildBuilderDelegate(
          (context, index) => const ProductSkeleton(),
          childCount: count,
        ),
      ),
    );
  }

  static Widget horizontalSkeleton({int count = 5, required double cardWidth}) {
    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      scrollDirection: Axis.horizontal,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: count,
      itemBuilder: (context, index) => Container(
        width: cardWidth,
        margin: const EdgeInsets.only(right: 16),
        child: const ProductSkeleton(),
      ),
    );
  }
}
