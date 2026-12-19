

import 'package:agri_sell/controllers/cart_controller.dart';
import 'package:agri_sell/views/widgets/empty_state.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:agri_sell/theme/app_theme.dart';
import 'package:go_router/go_router.dart';
import 'package:agri_sell/views/widgets/app_network_image.dart';

class CartView extends StatelessWidget {
  const CartView({super.key});

  @override
  Widget build(BuildContext context) {
    final CartController2 ctrl = Get.find();

    return Scaffold(
      appBar: AppBar(
        title: Obx(() => Text('Cart (${ctrl.itemCount})')),
        actions: [
          TextButton(
            onPressed: ctrl.clearCart,
            child: const Text('Clear All', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
      body: Obx(() {
        if (ctrl.items.isEmpty) {
          return EmptyState(
            title: 'Your cart is empty',
            subtitle: 'Add products to get started',
            icon: Icons.shopping_cart_outlined,
            action: ElevatedButton(
              onPressed: () => context.push('/'),
              //onPressed: () => Get.find<NavigationController>().changePage(0),
              child: const Text('Continue Shopping'),
            ),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: ctrl.items.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, i) {
            final item = ctrl.items[i];
            return Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Theme.of(context).cardTheme.color,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: AppNetworkImage(
                      imageUrl: item.product.imageUrl,
                      width: 80, height: 80,
                      fit: BoxFit.cover,
                      errorWidget: Container(
                        width: 80, height: 80, color: Colors.grey[200],
                        child: const Icon(Icons.image_not_supported_outlined, color: Colors.grey),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(item.product.name, maxLines: 2, overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleSmall),
                        const SizedBox(height: 4),
                        Text('\$${item.product.price.toStringAsFixed(2)} / ${item.product.unit}',
                            style: const TextStyle(color: AppColors.primaryOrange, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            _QtyBtn(icon: Icons.remove, onTap: () => ctrl.updateQuantity(item.product.id, item.quantity - 1)),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 12),
                              child: Text('${item.quantity}', style: Theme.of(context).textTheme.titleMedium),
                            ),
                            _QtyBtn(icon: Icons.add, onTap: () => ctrl.updateQuantity(item.product.id, item.quantity + 1), filled: true),
                            const Spacer(),
                            Text('\$${item.totalPrice.toStringAsFixed(2)}',
                                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                          ],
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => ctrl.removeFromCart(item.product.id),
                    icon: const Icon(Icons.delete_outline, color: AppColors.error, size: 20),
                  ),
                ],
              ),
            );
          },
        );
      }),
      bottomNavigationBar: Obx(() {
        if (ctrl.items.isEmpty) return const SizedBox.shrink();
        return Container(
          padding: EdgeInsets.fromLTRB(16, 12, 16, MediaQuery.of(context).padding.bottom + 12),
          decoration: BoxDecoration(
            color: Theme.of(context).cardTheme.color,
            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.08), blurRadius: 10)],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Total Amount', style: Theme.of(context).textTheme.titleMedium),
                  Text('\$${ctrl.totalAmount.toStringAsFixed(2)}',
                      style: const TextStyle(color: AppColors.primaryOrange, fontSize: 20, fontWeight: FontWeight.w800)),
                ],
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {},
                  child: const Text('Proceed to Checkout'),
                ),
              ),
            ],
          ),
        );
      }),
    );
  }
}

class _QtyBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final bool filled;
  const _QtyBtn({required this.icon, required this.onTap, this.filled = false});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 28, height: 28,
        decoration: BoxDecoration(
          color: filled ? AppColors.primaryOrange : Colors.transparent,
          border: Border.all(color: AppColors.primaryOrange),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Icon(icon, size: 16, color: filled ? Colors.white : AppColors.primaryOrange),
      ),
    );
  }
}
