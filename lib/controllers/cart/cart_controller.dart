import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import '../../services/api/cart_api_service.dart';
import '../../services/api/order_api_service.dart';
import '../../services/api/auth_api_service.dart';

class CartController extends GetxController {
  final CartApiService _cartApi = CartApiService();
  final OrderApiService _orderApi = OrderApiService();
  final AuthApiService _authApi = AuthApiService();

  var cartItems = <String, dynamic>{}.obs;
  var deliveryCharge = 0.0.obs;
  var isCalculatingShipping = false.obs;
  String? lastOrderError;

  @override
  void onInit() {
    super.onInit();
    loadCart();
  }

  Future<void> loadCart() async {
    final isLoggedIn = await _authApi.isLoggedIn();
    if (!isLoggedIn) {
      cartItems.clear();
      deliveryCharge.value = 0.0;
      return;
    }

    try {
      final res = await _cartApi.getCart();
      final items = res['items'] as List?;
      if (items != null) {
        Map<String, dynamic> tempMap = {};
        for (var item in items) {
          final m = Map<String, dynamic>.from(item as Map);
          final pId = m['productId']?.toString() ?? m['id']?.toString() ?? '';
          if (pId.isNotEmpty) {
            tempMap[pId] = m;
          }
        }
        cartItems.value = tempMap;
      }
      _loadInitialShipping();
    } catch (e) {
      debugPrint("Error loading cart: $e");
    }
  }

  Future<void> addToCart(String productId, Map<String, dynamic> productData) async {
    int addedQty = (productData['quantity'] as num?)?.toInt() ?? 1;

    if (cartItems.containsKey(productId)) {
      var existingData = Map<String, dynamic>.from(cartItems[productId]);
      int currentQty = (existingData['quantity'] as num?)?.toInt() ?? 1;
      existingData['quantity'] = currentQty + addedQty;
      cartItems[productId] = existingData;
    } else {
      cartItems[productId] = Map<String, dynamic>.from(productData);
    }
    cartItems.refresh();

    final isLoggedIn = await _authApi.isLoggedIn();
    if (isLoggedIn) {
      final totalQty = (cartItems[productId]['quantity'] as num?)?.toInt() ?? 1;
      await _cartApi.addToCart(productId, totalQty);
    }
  }

  int get totalQuantity {
    int count = 0;
    cartItems.forEach((key, value) {
      count += (value['quantity'] as int? ?? 1);
    });
    return count;
  }

  Future<void> removeFromCart(String productId) async {
    cartItems.remove(productId);
    final isLoggedIn = await _authApi.isLoggedIn();
    if (isLoggedIn) {
      await _cartApi.removeCartItem(productId);
    }
  }

  Future<void> _loadInitialShipping() async {
    final user = await _authApi.getCurrentUser();
    final savedAddress = user?['savedAddress'] as Map<String, dynamic>?;
    if (savedAddress != null && savedAddress['state'] != null) {
      updateShippingCharge(savedAddress['state'].toString());
    }
  }

  Future<void> updateShippingCharge(String buyerState) async {
    if (cartItems.isEmpty) {
      deliveryCharge.value = 0.0;
      return;
    }

    isCalculatingShipping.value = true;
    try {
      final res = await _cartApi.calculateShipping(buyerState);
      deliveryCharge.value = (res['deliveryCharge'] as num?)?.toDouble() ?? 50.0;
    } catch (e) {
      debugPrint("Error calculating shipping: $e");
      deliveryCharge.value = 50.0;
    } finally {
      isCalculatingShipping.value = false;
    }
  }

  int get itemCount => cartItems.length;

  double get subtotalAmount {
    double total = 0.0;
    cartItems.forEach((key, value) {
      final price = (value['price'] as num?)?.toDouble() ?? 0.0;
      final qty = (value['quantity'] as num?)?.toInt() ?? 1;
      total += price * qty;
    });
    return total;
  }

  double get totalAmount => subtotalAmount + deliveryCharge.value;

  Future<bool> placeOrder({
    required Map<String, dynamic> addressMap,
    required String paymentMethod,
    required double totalAmount,
    double? customDistance,
    double? customPlatformCharge,
  }) async {
    lastOrderError = null;
    final isLoggedIn = await _authApi.isLoggedIn();
    if (!isLoggedIn) {
      lastOrderError = "Please sign in to place your order.";
      return false;
    }
    if (cartItems.isEmpty) {
      lastOrderError = "Your cart is empty.";
      return false;
    }

    try {
      final itemsPayload = cartItems.entries.map((entry) {
        final data = entry.value is Map ? Map<String, dynamic>.from(entry.value as Map) : <String, dynamic>{};
        final pId = (data['productId'] ?? data['product_id'] ?? data['id'] ?? entry.key).toString();
        final qty = (data['quantity'] as num?)?.toInt() ?? 1;
        return {
          'productId': pId,
          'quantity': qty > 0 ? qty : 1,
        };
      }).toList();

      final result = await _orderApi.placeOrder(
        addressMap: addressMap,
        paymentMethod: paymentMethod,
        totalAmount: totalAmount,
        customDistance: customDistance ?? (Random().nextDouble() * 9 + 3).toDouble(),
        customPlatformCharge: customPlatformCharge ?? 10.0,
        items: itemsPayload,
      );

      if (result != null) {
        cartItems.clear();
        await _cartApi.clearCart();
        return true;
      }
      lastOrderError = _orderApi.lastError;
      return false;
    } catch (e) {
      lastOrderError = e.toString();
      debugPrint("Error placing order: $e");
      return false;
    }
  }
}