import 'package:agri_sell/controllers/wishlist/wishlist_controller.dart';
import 'package:agri_sell/views/pages/buyer/shopping/main_home_screen.dart';
import 'package:agri_sell/views/widgets/product_card.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';


class WishlistScreen extends StatelessWidget {
  const WishlistScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final wishlistCtrl = Get.find<WishlistController>();

    return Scaffold(
      appBar: AppBar(
          title: const Text("My Wishlist"),
          actions: [
          Obx(() => wishlistCtrl.wishlistItems.isNotEmpty
    ? IconButton(
    icon: const Icon(Icons.delete_sweep),
    onPressed: () => wishlistCtrl.clearWishlist(),
    tooltip: "Clear All",
    )
        : const SizedBox.shrink()),
    ],
      ),
      body: Obx(() {
        if (wishlistCtrl.wishlistItems.isEmpty) {
          return _buildEmptyWishlist(context);
        }

        // Convert the Map values to a List for the GridView
        final favoriteProducts = wishlistCtrl.wishlistItems.values.toList();

        return GridView.builder(
          padding: const EdgeInsets.all(16),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            childAspectRatio: 0.72,
            crossAxisSpacing: 15,
            mainAxisSpacing: 15,
          ),
          itemCount: favoriteProducts.length,
          itemBuilder: (context, index) {
            // We reuse your existing _ProductCard widget!
            return ProductCard(product: favoriteProducts[index]);
          },
        );
      }),
    );
  }

  Widget _buildEmptyWishlist(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.favorite_border, size: 80, color: Colors.grey.shade300),
          const SizedBox(height: 16),
          const Text("Your wishlist is empty",
              style: TextStyle(color: Colors.grey, fontSize: 18)),
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed: () => context.go('/'),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.green[800]),
            child: const Text("Explore Products", style: TextStyle(color: Colors.white)),
          )
        ],
      ),
    );
  }
}