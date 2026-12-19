
import 'package:agri_sell/controllers/cart/cart_controller.dart';
import 'package:agri_sell/core/constants/api_constants.dart';
import 'package:agri_sell/controllers/user_role_controller.dart';
import 'package:agri_sell/services/api/auth_api_service.dart';
import 'package:agri_sell/views/widgets/app_network_image.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';


class CartScreen extends StatelessWidget {
  const CartScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final CartController cartCtrl = Get.put(CartController());
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text("My Shopping Cart"),
        centerTitle: false,
      ),
      body: Obx(() {
        if (cartCtrl.cartItems.isEmpty) {
          return _buildEmptyState(context);
        }

        return LayoutBuilder(
          builder: (context, constraints) {
            bool isDesktop = constraints.maxWidth > 800;

            if (isDesktop) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Left side: Scrollable List of Items
                  Expanded(flex: 2, child: _buildCartList(cartCtrl)),
                  // Right side: Fixed Summary Card
                  Expanded(flex: 1, child: _buildOrderSummary(context, cartCtrl, theme)),
                ],
              );
            } else {
              // Mobile: Vertical Stack
              return Column(
                children: [
                  Expanded(child: _buildCartList(cartCtrl)),
                  _buildOrderSummary(context, cartCtrl, theme),
                ],
              );
            }
          },
        );
      }),
    );
  }

  // --- CART ITEM LIST ---
  Widget _buildCartList(CartController cartCtrl) {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: cartCtrl.cartItems.length,
      itemBuilder: (context, index) {
        String productId = cartCtrl.cartItems.keys.elementAt(index);
        var item = cartCtrl.cartItems[productId];

        final resolvedImg = ApiConstants.resolveMediaUrl(
          (item['imageUrl'] ?? item['image_url'] ?? '').toString(),
        );

        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: ListTile(
            leading: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: resolvedImg.isNotEmpty
                  ? AppNetworkImage(
                      imageUrl: resolvedImg,
                      width: 50,
                      height: 50,
                      fit: BoxFit.cover,
                      errorWidget: Container(
                        width: 50,
                        height: 50,
                        color: Colors.grey.shade200,
                        child: const Icon(Icons.eco_rounded, color: Colors.green),
                      ),
                    )
                  : Container(
                      width: 50,
                      height: 50,
                      color: Colors.grey.shade200,
                      child: const Icon(Icons.eco_rounded, color: Colors.green),
                    ),
            ),
            title: Text(item['name'] ?? "Product Name", style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text("₹${item['price']} / ${item['unit'] ?? 'unit'} x ${item['quantity'] ?? 1}"),
            trailing: IconButton(
              icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
              onPressed: () => cartCtrl.removeFromCart(productId),
            ),
          ),
        );
      },
    );
  }

  // --- ORDER SUMMARY CARD ---
  Widget _buildOrderSummary(BuildContext context, CartController cartCtrl, ThemeData theme) {
    return Obx(() {
      double subtotal = cartCtrl.subtotalAmount;
      double delivery = cartCtrl.deliveryCharge.value;
      double total = cartCtrl.totalAmount;
      bool isCalc = cartCtrl.isCalculatingShipping.value;

      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 20,
              offset: const Offset(0, -10),
            )
          ],
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    "Order Summary",
                    style: GoogleFonts.outfit(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.5,
                    ),
                  ),
                  if (isCalc)
                    const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.green),
                    ),
                ],
              ),
              const SizedBox(height: 24),
              _summaryRow("Subtotal", "₹${subtotal.toStringAsFixed(2)}"),
              _summaryRow("Delivery Charge", "₹${delivery.toStringAsFixed(2)}", isPromo: delivery == 0),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Divider(height: 1),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    "Total Amount",
                    style: GoogleFonts.outfit(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    "₹${total.toStringAsFixed(2)}",
                    style: GoogleFonts.outfit(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: Colors.green[800],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 32),
              ElevatedButton(
                onPressed: () async {
                  final hasGoUser = Get.isRegistered<UserRoleController>() &&
                      UserRoleController.to.currentUser.value != null;
                  final isLoggedIn = hasGoUser ||
                      await AuthApiService().isLoggedIn() ||
                      FirebaseAuth.instance.currentUser != null;

                  if (!isLoggedIn) {
                    if (context.mounted) {
                      context.push('/login', extra: '/cart');
                    }
                  } else {
                    if (context.mounted) {
                      context.go('/checkout');
                    }
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green[800],
                  foregroundColor: Colors.white,
                  minimumSize: const Size(double.infinity, 60),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  elevation: 0,
                ),
                child: Text(
                  "Proceed to Checkout",
                  style: GoogleFonts.outfit(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    });
  }

  Widget _summaryRow(String label, String value, {bool isPromo = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: GoogleFonts.outfit(
              color: Colors.grey[600],
              fontSize: 15,
            ),
          ),
          Text(
            value,
            style: GoogleFonts.outfit(
              fontWeight: FontWeight.w600,
              fontSize: 15,
              color: isPromo ? Colors.green[700] : null,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.shopping_basket_outlined, size: 80, color: Colors.grey),
          const SizedBox(height: 16),
          const Text("Your cart is empty!", style: TextStyle(fontSize: 18, color: Colors.grey)),
          TextButton(onPressed: () => context.go('/Shopping'), child: const Text("Go Shopping")),
          
          //Navigator.pop(context), child: const Text("Go Shopping")),
        ],
      ),
    );
  }
}