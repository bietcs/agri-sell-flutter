import 'package:flutter/material.dart';
import 'package:get/get.dart';

class WishlistController extends GetxController {
  // Store wishlist product IDs
  var wishlistItems = <String, Map<String, dynamic>>{}.obs;

  void toggleWishlist(Map<String, dynamic> product) {
    String id = product['id'];
    if (wishlistItems.containsKey(id)) {
      wishlistItems.remove(id);
    } else {
      wishlistItems[id] = product;
    }
  }

  bool isFavorite(String id) => wishlistItems.containsKey(id);

  void clearWishlist() {
    wishlistItems.clear();
    Get.snackbar(
        "Wishlist Cleared",
        "All items have been removed.",
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.black87,
        colorText: Colors.white
    );
  }
}