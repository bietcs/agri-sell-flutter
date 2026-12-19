import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:agri_sell/controllers/cart/cart_controller.dart';
import 'package:agri_sell/core/constants/api_constants.dart';
import 'package:agri_sell/controllers/user_role_controller.dart';
import 'package:agri_sell/views/widgets/app_network_image.dart';
import '../../../../services/api/order_api_service.dart';
import '../../../../services/api/token_storage.dart';

class MyOrdersScreen extends StatefulWidget {
  const MyOrdersScreen({super.key});

  @override
  State<MyOrdersScreen> createState() => _MyOrdersScreenState();
}

class _MyOrdersScreenState extends State<MyOrdersScreen> {
  final OrderApiService _orderService = OrderApiService();
  Future<List<Map<String, dynamic>>>? _ordersFuture;
  bool _isCheckingAuth = true;
  bool _isLoggedIn = false;
  Worker? _userWorker;

  @override
  void initState() {
    super.initState();
    _checkAuthAndLoad();
    if (Get.isRegistered<UserRoleController>()) {
      _userWorker = ever(UserRoleController.to.currentUser, (_) {
        if (mounted) _checkAuthAndLoad();
      });
    }
  }

  @override
  void dispose() {
    _userWorker?.dispose();
    super.dispose();
  }

  Future<void> _checkAuthAndLoad() async {
    final token = await TokenStorage.getAccessToken();
    final hasUser = Get.isRegistered<UserRoleController>() &&
        UserRoleController.to.currentUser.value != null;
    final loggedIn = (token != null && token.isNotEmpty) || hasUser;

    if (mounted) {
      setState(() {
        _isLoggedIn = loggedIn;
        _isCheckingAuth = false;
        if (loggedIn) {
          _ordersFuture = _orderService.getBuyerOrders();
        } else {
          _ordersFuture = null;
        }
      });
    }
  }

  void _loadOrders() {
    if (_isLoggedIn) {
      setState(() {
        _ordersFuture = _orderService.getBuyerOrders();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text("My Orders", style: TextStyle(fontWeight: FontWeight.w700)),
        centerTitle: true,
        elevation: 0,
      ),
      body: _isCheckingAuth
          ? const Center(child: CircularProgressIndicator(color: Colors.green))
          : !_isLoggedIn
              ? _buildUnauthenticatedState(context)
              : RefreshIndicator(
                  onRefresh: () async => _loadOrders(),
                  color: Colors.green,
                  child: FutureBuilder<List<Map<String, dynamic>>>(
                    future: _ordersFuture,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Center(child: CircularProgressIndicator(color: Colors.green));
                      }
                      if (snapshot.hasError) {
                        return Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24.0),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                SelectableText(
                                  "Error loading orders:\n\n${snapshot.error}",
                                  style: TextStyle(color: Colors.red.shade700),
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: 16),
                                ElevatedButton.icon(
                                  onPressed: _loadOrders,
                                  icon: const Icon(Icons.refresh),
                                  label: const Text("Retry"),
                                ),
                              ],
                            ),
                          ),
                        );
                      }

                      final orders = snapshot.data ?? [];

                      if (orders.isEmpty) {
                        return _buildEmptyState(context);
                      }

                      return ListView.separated(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
                        itemCount: orders.length,
                        separatorBuilder: (context, index) => const SizedBox(height: 16),
                        itemBuilder: (context, index) {
                          final orderData = orders[index];
                          final orderId = orderData['id']?.toString() ?? orderData['orderId']?.toString() ?? 'ID-$index';
                          return _OrderCard(orderId: orderId, orderData: orderData);
                        },
                      );
                    },
                  ),
                ),
    );
  }

  Widget _buildUnauthenticatedState(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 36),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.green.shade50,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.green.shade100, width: 2),
              ),
              child: Icon(Icons.lock_person_outlined, size: 64, color: Colors.green.shade700),
            ),
            const SizedBox(height: 24),
            Text(
              "Sign In to View Orders",
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
                color: theme.textTheme.titleLarge?.color,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Text(
                "You are currently not signed in. Please log in to view your placed orders, track live package deliveries, and reorder fresh items.",
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: theme.textTheme.bodySmall?.color,
                  fontSize: 14.5,
                  height: 1.5,
                ),
              ),
            ),
            const SizedBox(height: 32),
            ElevatedButton.icon(
              onPressed: () {
                context.go('/login', extra: '/myOrder');
              },
              icon: const Icon(Icons.login_rounded),
              label: const Text(
                "Sign In Now",
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green.shade700,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 16),
                elevation: 2,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const SizedBox(height: 14),
            TextButton(
              onPressed: () => context.go('/Shopping'),
              child: Text(
                "Continue Shopping",
                style: TextStyle(
                  color: theme.brightness == Brightness.dark ? Colors.green.shade300 : Colors.green.shade800,
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.green.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.receipt_long_outlined, size: 60, color: Colors.green),
            ),
            const SizedBox(height: 16),
            Text(
              "No orders yet",
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: theme.textTheme.titleLarge?.color),
            ),
            const SizedBox(height: 8),
            Text(
              "Looks like you haven't placed any orders yet.",
              style: TextStyle(color: theme.textTheme.bodySmall?.color),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: () => context.go('/home'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: const Text("Start Shopping"),
            ),
          ],
        ),
      ),
    );
  }
}

class _OrderCard extends StatelessWidget {
  final String orderId;
  final Map<String, dynamic> orderData;

  const _OrderCard({required this.orderId, required this.orderData});

  void _reorder(BuildContext context, Map<String, dynamic> orderData) async {
    try {
      final cartCtrl = Get.find<CartController>();
      final items = orderData['items'] is List ? (orderData['items'] as List) : [];

      for (var it in items) {
        if (it is Map) {
          final pid = (it['product_id'] ?? it['productId'] ?? it['id'] ?? it['name'])?.toString();
          if (pid != null && pid.isNotEmpty) {
            await cartCtrl.addToCart(pid, Map<String, dynamic>.from(it));
          }
        }
      }

      // Save shipping address for prefill
      final addr = orderData['addressMap'] ?? orderData['shippingAddress'] ?? orderData['shipping_address'];
      if (addr is Map) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('savedAddress', jsonEncode(addr));
      }

      if (context.mounted) {
        context.go('/checkout');
      }
    } catch (e) {
      debugPrint("Error during reorder: $e");
    }
  }

  String _formatAddress(dynamic addressVal) {
    if (addressVal == null) return "Address not provided";
    if (addressVal is String) return addressVal;
    if (addressVal is Map) {
      final map = Map<String, dynamic>.from(addressVal);
      final list = [
        map['fullName'] ?? map['full_name'],
        map['phone'] ?? map['phone_number'],
        map['street'],
        map['city'],
        map['state'],
        map['pinCode'] ?? map['pin_code']
      ].where((s) => s != null && s.toString().trim().isNotEmpty).toList();
      return list.join(", ");
    }
    return "Invalid Address";
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    // Safety check for creation date
    final date = _parseOrderDate(orderData['created_at'] ?? orderData['createdAt']) ?? DateTime.now();
    final formattedDate = DateFormat('dd MMM yyyy, hh:mm a').format(date);

    final status = orderData['status']?.toString() ?? 'Pending';
    final statusTime = _getStatusTimestamp(orderData, status);
    final items = orderData['items'] is List ? (orderData['items'] as List) : [];
    final addressString = _formatAddress(orderData['shipping_address'] ?? orderData['shippingAddress']);
    final total = orderData['total_amount'] ?? orderData['totalAmount'] ?? '0';

    return InkWell(
      onTap: () {
        context.push('/shipmentDetails', extra: {
          'orderId': orderId,
          ...orderData,
        });
      },
      borderRadius: BorderRadius.circular(20),
      child: Container(
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: theme.dividerColor.withValues(alpha: 0.5)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          orderId.length > 8 ? "Order #${orderId.substring(0, 8).toUpperCase()}" : "Order #$orderId",
                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Text(formattedDate, style: TextStyle(color: theme.textTheme.bodySmall?.color, fontSize: 13)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        _buildStatusBadge(context, status),
                        if (statusTime != null && getDisplayTrackingStatus(status) != 'Order Placed') ...[
                          const SizedBox(height: 4),
                          Text(
                            DateFormat('dd MMM yyyy, hh:mm a').format(statusTime),
                            style: TextStyle(
                              color: theme.textTheme.bodySmall?.color,
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                            ),
                            textAlign: TextAlign.right,
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),

            Divider(height: 1, color: theme.dividerColor.withValues(alpha: 0.5)),

            // Items Preview
            if (items.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Column(
                  children: items.take(3).map((item) {
                    final itemData = item is Map ? Map<String, dynamic>.from(item) : {};
                    final images = itemData['images'] as List?;
                    final rawImageUrl = images != null && images.isNotEmpty
                        ? images.first.toString()
                        : (itemData['image_url'] ?? itemData['imageUrl'])?.toString() ?? '';
                    final imageUrl = ApiConstants.resolveMediaUrl(rawImageUrl);
                    final qty = itemData['quantity'] ?? 1;
                    final price = itemData['price']?.toString() ?? '0';

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              width: 50,
                              height: 50,
                              color: theme.brightness == Brightness.dark
                                  ? const Color(0xFF1E3026)
                                  : const Color(0xFFEAF7EE),
                              child: imageUrl.isNotEmpty
                                  ? AppNetworkImage(
                                      imageUrl: imageUrl,
                                      width: 50,
                                      height: 50,
                                      fit: BoxFit.cover,
                                      errorWidget: const Icon(Icons.broken_image, size: 20),
                                    )
                                  : Icon(Icons.image_not_supported, size: 20, color: theme.textTheme.bodySmall?.color),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  itemData['name']?.toString() ?? 'Unknown Item',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  "Qty: $qty ${itemData['unit'] ?? 'unit'}",
                                  style: TextStyle(color: theme.textTheme.bodySmall?.color, fontSize: 13),
                                ),
                              ],
                            ),
                          ),
                          Text("₹$price / ${itemData['unit'] ?? 'unit'}",
                              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ),

            if (items.length > 3)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Center(
                  child: Text(
                    "+ ${items.length - 3} more items",
                    style: TextStyle(
                      color: theme.brightness == Brightness.dark
                          ? const Color(0xFF4ADE80)
                          : Colors.green.shade700,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                ),
              ),

            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: theme.colorScheme.primary.withValues(alpha: 0.05),
                borderRadius: const BorderRadius.vertical(bottom: Radius.circular(20)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text("Deliver to:", style: TextStyle(fontSize: 12, color: theme.textTheme.bodySmall?.color)),
                        const SizedBox(height: 2),
                        Text(
                          addressString,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text("Total", style: TextStyle(fontSize: 12, color: theme.textTheme.bodySmall?.color)),
                      const SizedBox(height: 2),
                      Text(
                        "₹$total",
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: theme.brightness == Brightness.dark
                              ? const Color(0xFF4ADE80)
                              : theme.colorScheme.primary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 12),
                  OutlinedButton.icon(
                    onPressed: () => _reorder(context, orderData),
                    icon: const Icon(Icons.replay_rounded, size: 16),
                    label: const Text("Reorder", style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: theme.brightness == Brightness.dark
                          ? const Color(0xFF4ADE80)
                          : theme.colorScheme.primary,
                      side: BorderSide(
                        color: theme.brightness == Brightness.dark
                            ? const Color(0xFF4ADE80)
                            : theme.colorScheme.primary,
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static DateTime? _parseOrderDate(dynamic raw) {
    if (raw == null) return null;
    if (raw is DateTime) return raw.toLocal();
    if (raw is String && raw.trim().isNotEmpty) {
      return DateTime.tryParse(raw.trim())?.toLocal();
    }
    return null;
  }

  static DateTime? _getStatusTimestamp(Map<String, dynamic> orderData, String rawStatus) {
    final s = rawStatus.toLowerCase();
    final updatedAt = _parseOrderDate(orderData['updated_at'] ?? orderData['updatedAt']);
    if (s.contains('delivered')) {
      return _parseOrderDate(orderData['delivered_at'] ?? orderData['deliveredAt']) ?? updatedAt;
    }
    if (s.contains('out for delivery') || s.contains('shipped')) {
      return _parseOrderDate(orderData['out_for_delivery_at'] ?? orderData['outForDeliveryAt']) ?? updatedAt;
    }
    if (s.contains('packed') || s.contains('ready')) {
      return _parseOrderDate(orderData['packed_at'] ?? orderData['packedAt']) ?? updatedAt;
    }
    if (s.contains('accept') || s.contains('assigned')) {
      return _parseOrderDate(orderData['partner_assigned_at'] ?? orderData['partnerAssignedAt']) ?? updatedAt;
    }
    if (s.contains('cancel')) {
      return updatedAt;
    }
    return _parseOrderDate(orderData['created_at'] ?? orderData['createdAt']);
  }

  static String getDisplayTrackingStatus(String rawStatus) {
    final s = rawStatus.toLowerCase();
    if (s.contains('delivered')) {
      return 'Delivered';
    }
    if (s.contains('out for delivery') || s.contains('shipped')) {
      return 'Out for Delivery';
    }
    if (s.contains('packed') || s.contains('ready')) {
      return 'Order is Ready';
    }
    if (s.contains('accept') || s.contains('assigned')) {
      return 'Order Preparation and Packaging';
    }
    if (s.contains('cancel')) {
      return 'Cancelled';
    }
    return 'Order Placed';
  }

  Widget _buildStatusBadge(BuildContext context, String status) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final display = getDisplayTrackingStatus(status);
    late MaterialColor baseColor;
    late Color lightTextColor;
    late Color darkTextColor;

    switch (display) {
      case 'Delivered':
        baseColor = Colors.green;
        lightTextColor = Colors.green.shade800;
        darkTextColor = Colors.green.shade200;
        break;
      case 'Out for Delivery':
        baseColor = Colors.deepPurple;
        lightTextColor = Colors.deepPurple.shade700;
        darkTextColor = Colors.deepPurple.shade200;
        break;
      case 'Order is Ready':
        baseColor = Colors.teal;
        lightTextColor = Colors.teal.shade800;
        darkTextColor = Colors.teal.shade200;
        break;
      case 'Order Preparation and Packaging':
        baseColor = Colors.blue;
        lightTextColor = Colors.blue.shade800;
        darkTextColor = Colors.blue.shade200;
        break;
      case 'Cancelled':
        baseColor = Colors.red;
        lightTextColor = Colors.red.shade700;
        darkTextColor = Colors.red.shade200;
        break;
      default:
        baseColor = Colors.orange;
        lightTextColor = Colors.orange.shade800;
        darkTextColor = Colors.orange.shade200;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: baseColor.withValues(alpha: isDark ? 0.24 : 0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: baseColor.withValues(alpha: isDark ? 0.55 : 0.35),
          width: 1,
        ),
      ),
      child: Text(
        display.toUpperCase(),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: isDark ? darkTextColor : lightTextColor,
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.3,
        ),
      ),
    );
  }
}
