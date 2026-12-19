import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:agri_sell/core/constants/api_constants.dart';
import 'package:agri_sell/views/widgets/app_network_image.dart';
import '../../../../services/api/order_api_service.dart';

class ShipmentDetailsView extends StatefulWidget {
  final Map<String, dynamic> orderData;

  const ShipmentDetailsView({super.key, required this.orderData});

  @override
  State<ShipmentDetailsView> createState() => _ShipmentDetailsViewState();
}

class _ShipmentDetailsViewState extends State<ShipmentDetailsView> {
  late Map<String, dynamic> _order;
  final OrderApiService _orderService = OrderApiService();
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _order = Map<String, dynamic>.from(widget.orderData);
    _refreshDetails();
  }

  Future<void> _refreshDetails() async {
    final orderId = _order['id']?.toString() ?? _order['orderId']?.toString();
    if (orderId == null || orderId.isEmpty) return;

    setState(() => _isLoading = true);
    final fresh = await _orderService.getOrderById(orderId);
    if (mounted) {
      setState(() {
        _isLoading = false;
        if (fresh != null) {
          _order = fresh;
        }
      });
    }
  }

  DateTime? _parseOrderDate(dynamic raw) {
    if (raw == null) return null;
    if (raw is DateTime) return raw.toLocal();
    if (raw is String && raw.trim().isNotEmpty) {
      return DateTime.tryParse(raw.trim())?.toLocal();
    }
    return null;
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
        map['pinCode'] ?? map['pin_code'],
      ].where((s) => s != null && s.toString().trim().isNotEmpty).toList();
      return list.join("\n");
    }
    return "Invalid Address";
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final orderId = _order['id']?.toString() ?? _order['orderId']?.toString() ?? 'UNKNOWN';
    final status = (_order['status']?.toString() ?? 'Pending').toLowerCase();

    // Parse order date safely
    final placedAt = _parseOrderDate(_order['created_at'] ?? _order['createdAt']);
    final formattedDate = DateFormat('dd MMM yyyy, hh:mm a').format(placedAt ?? DateTime.now());
    final items = _order['items'] is List ? (_order['items'] as List) : [];
    final addressString = _formatAddress(_order['shipping_address'] ?? _order['shippingAddress']);
    final paymentMethod = _order['payment_method']?.toString() ?? _order['paymentMethod']?.toString() ?? 'Unknown';
    final totalAmount = _order['total_amount']?.toString() ?? _order['totalAmount']?.toString() ?? '0';
    final deliveryOtp = _order['delivery_otp'] ?? _order['deliveryOTP'];

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text("Shipment Details", style: TextStyle(fontWeight: FontWeight.w700)),
        centerTitle: true,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.pop(),
        ),
        actions: [
          IconButton(
            icon: _isLoading
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.green),
                  )
                : const Icon(Icons.refresh),
            onPressed: _refreshDetails,
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refreshDetails,
        color: Colors.green,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Order Summary Card
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: theme.cardColor,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.04),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      )
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        orderId.length > 8 ? "Order #${orderId.substring(0, 8).toUpperCase()}" : "Order #$orderId",
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
                      ),
                      const SizedBox(height: 6),
                      Text("Placed on $formattedDate", style: TextStyle(color: theme.textTheme.bodySmall?.color, fontSize: 13)),
                      const SizedBox(height: 16),
                      Divider(color: theme.dividerColor.withOpacity(0.5)),
                      if (deliveryOtp != null && deliveryOtp.toString().isNotEmpty) ...[
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text("Delivery PIN", style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.green.withValues(alpha: isDark ? 0.22 : 0.12),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: Colors.green.withValues(alpha: isDark ? 0.5 : 0.3)),
                              ),
                              child: Text(
                                deliveryOtp.toString(),
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w900,
                                  color: isDark ? const Color(0xFF4ADE80) : Colors.green.shade800,
                                  letterSpacing: 2,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                      ],
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text("Total Amount", style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                          Text(
                            "₹$totalAmount",
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: theme.colorScheme.primary,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 24),
                const Text("Tracking Status", style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                const SizedBox(height: 16),

                // Status Timeline
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: theme.cardColor,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.04),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      )
                    ],
                  ),
                  child: Column(
                    children: () {
                      final s = status.toLowerCase();
                      final isCancelled = s.contains('cancel');
                      final isDelivered = !isCancelled && s.contains('delivered');
                      final isOutForDelivery = !isCancelled && (s.contains('out for delivery') || s.contains('shipped') || isDelivered);
                      final isReady = !isCancelled && (s.contains('packed') || s.contains('ready') || isOutForDelivery);
                      final isPrep = !isCancelled && (s.contains('accept') || s.contains('assigned') || isReady);
                      const isPlaced = true;

                      final isPlacedActive = !isCancelled && (s.contains('pending') || s.contains('placed'));
                      final isPrepActive = (s.contains('accept') || s.contains('assigned')) && !isReady;
                      final isReadyActive = (s.contains('packed') || s.contains('ready')) && !isOutForDelivery;
                      final isOutActive = (s.contains('out') || s.contains('shipped')) && !isDelivered;

                      final updatedAt = _parseOrderDate(_order['updated_at'] ?? _order['updatedAt']);
                      final partnerAssignedAt = _parseOrderDate(_order['partner_assigned_at'] ?? _order['partnerAssignedAt']);
                      final packedAt = _parseOrderDate(_order['packed_at'] ?? _order['packedAt']);
                      final outAt = _parseOrderDate(_order['out_for_delivery_at'] ?? _order['outForDeliveryAt']);
                      final deliveredAt = _parseOrderDate(_order['delivered_at'] ?? _order['deliveredAt']);

                      final prepTime = partnerAssignedAt ?? (isPrepActive ? updatedAt : null);
                      final readyTime = packedAt ?? (isReadyActive ? updatedAt : null);
                      final outTime = outAt ?? (isOutActive ? updatedAt : null);
                      final deliveredTime = deliveredAt ?? (isDelivered ? updatedAt : null);

                      if (isCancelled) {
                        return [
                          _buildTimelineStep(
                            title: "Order Placed",
                            subtitle: "We have received your order",
                            icon: Icons.receipt_long_rounded,
                            isCompleted: isPlaced,
                            isLast: false,
                            isActive: false,
                            timestamp: placedAt,
                          ),
                          _buildTimelineStep(
                            title: "Cancelled",
                            subtitle: "This order has been cancelled",
                            icon: Icons.cancel_outlined,
                            isCompleted: true,
                            isLast: true,
                            isActive: true,
                            timestamp: updatedAt,
                            isError: true,
                          ),
                        ];
                      }

                      return [
                        _buildTimelineStep(
                          title: "Order Placed",
                          subtitle: "We have received your order",
                          icon: Icons.receipt_long_rounded,
                          isCompleted: isPlaced,
                          isLast: false,
                          isActive: isPlacedActive,
                          timestamp: placedAt,
                        ),
                        _buildTimelineStep(
                          title: "Order Preparation and Packaging",
                          subtitle: "Delivery partner assigned. Seller is packaging the order",
                          icon: Icons.inventory_2_outlined,
                          isCompleted: isPrep,
                          isLast: false,
                          isActive: isPrepActive,
                          timestamp: isPrep ? prepTime : null,
                        ),
                        _buildTimelineStep(
                          title: "Order is Ready",
                          subtitle: "Seller packed order, ready for delivery partner pickup",
                          icon: Icons.check_box_outlined,
                          isCompleted: isReady,
                          isLast: false,
                          isActive: isReadyActive,
                          timestamp: isReady ? readyTime : null,
                        ),
                        _buildTimelineStep(
                          title: "Out for Delivery",
                          subtitle: "Handed over to delivery partner, en route to your address",
                          icon: Icons.local_shipping_outlined,
                          isCompleted: isOutForDelivery,
                          isLast: false,
                          isActive: isOutActive,
                          timestamp: isOutForDelivery ? outTime : null,
                        ),
                        _buildTimelineStep(
                          title: "Delivered",
                          subtitle: "Verified and handed over to you with OTP",
                          icon: Icons.check_circle_outline_rounded,
                          isCompleted: isDelivered,
                          isLast: true,
                          isActive: isDelivered,
                          timestamp: isDelivered ? deliveredTime : null,
                        ),
                      ];
                    }(),
                  ),
                ),

                const SizedBox(height: 24),
                const Text("Shipping & Payment", style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                const SizedBox(height: 16),

                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: theme.cardColor,
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.04),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            )
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(Icons.location_on, size: 18, color: theme.colorScheme.primary),
                                const SizedBox(width: 8),
                                const Text("Delivery Address",
                                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Text(addressString,
                                style: TextStyle(color: theme.textTheme.bodySmall?.color, fontSize: 13, height: 1.5)),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: theme.cardColor,
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.04),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            )
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(Icons.payment, size: 18, color: theme.colorScheme.primary),
                                const SizedBox(width: 8),
                                const Text("Payment Method",
                                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Text(paymentMethod,
                                style: TextStyle(
                                    color: theme.textTheme.bodySmall?.color, fontSize: 14, fontWeight: FontWeight.w600)),
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.green.withValues(alpha: isDark ? 0.22 : 0.12),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                paymentMethod == 'COD' ? 'Pending' : 'Paid',
                                style: TextStyle(
                                    color: isDark ? const Color(0xFF4ADE80) : Colors.green.shade700,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700),
                              ),
                            )
                          ],
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 24),
                const Text("Items inside", style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                const SizedBox(height: 16),

                Container(
                  decoration: BoxDecoration(
                    color: theme.cardColor,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.04),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      )
                    ],
                  ),
                  child: ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: items.length,
                    separatorBuilder: (_, __) =>
                        Divider(height: 1, color: theme.dividerColor.withOpacity(0.5)),
                    itemBuilder: (context, index) {
                      final itemData = items[index] is Map ? Map<String, dynamic>.from(items[index]) : {};
                      final images = itemData['images'] as List?;
                      final rawImageUrl = images != null && images.isNotEmpty
                          ? images.first.toString()
                          : (itemData['image_url'] ?? itemData['imageUrl'])?.toString() ?? '';
                      final imageUrl = ApiConstants.resolveMediaUrl(rawImageUrl);

                      return Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: Container(
                                width: 60,
                                height: 60,
                                color: isDark ? const Color(0xFF1E3026) : const Color(0xFFEAF7EE),
                                child: imageUrl.isNotEmpty
                                    ? AppNetworkImage(
                                        imageUrl: imageUrl,
                                        width: 60,
                                        height: 60,
                                        fit: BoxFit.cover,
                                        errorWidget: const Icon(Icons.broken_image),
                                      )
                                    : const Icon(Icons.image_not_supported, color: Colors.grey),
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    itemData['name']?.toString() ?? 'Item',
                                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    "Quantity: ${itemData['quantity'] ?? 1} ${itemData['unit'] ?? ''}",
                                    style: TextStyle(color: theme.textTheme.bodySmall?.color, fontSize: 13),
                                  ),
                                ],
                              ),
                            ),
                            Text("₹${itemData['price'] ?? 0}",
                                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                          ],
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 40),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTimelineStep({
    required String title,
    required String subtitle,
    required IconData icon,
    required bool isCompleted,
    required bool isLast,
    required bool isActive,
    DateTime? timestamp,
    bool isError = false,
  }) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final activeColor = isError
        ? Colors.red.shade600
        : (isDark ? const Color(0xFF4ADE80) : Colors.green.shade700);
    final inactiveColor = isDark ? const Color(0xFF334D3E) : Colors.grey.shade300;
    final color = isCompleted ? activeColor : (isDark ? const Color(0xFF7B9887) : Colors.grey.shade500);
    final formattedTime = timestamp != null
        ? DateFormat('dd MMM yyyy, hh:mm a').format(timestamp)
        : null;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Column(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: isCompleted
                      ? (isError ? Colors.red : Colors.green).withValues(alpha: isDark ? 0.22 : 0.12)
                      : (isDark ? const Color(0xFF1E3026) : Colors.grey.shade100),
                  shape: BoxShape.circle,
                  border: Border.all(color: isCompleted ? activeColor : inactiveColor, width: isActive ? 2 : 1),
                ),
                child: Icon(icon, size: 18, color: color),
              ),
              if (!isLast)
                Expanded(
                  child: Container(
                    width: 2,
                    constraints: const BoxConstraints(minHeight: 32),
                    color: isCompleted ? activeColor : inactiveColor,
                  ),
                ),
            ],
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(top: 6, bottom: isLast ? 0 : 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontWeight: isActive ? FontWeight.w800 : FontWeight.w600,
                      fontSize: 15,
                      color: (isCompleted || isActive)
                          ? theme.textTheme.titleMedium?.color
                          : theme.textTheme.bodySmall?.color,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: TextStyle(color: theme.textTheme.bodySmall?.color, fontSize: 13),
                  ),
                  if (formattedTime != null) ...[
                    const SizedBox(height: 6),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.schedule_rounded, size: 13, color: activeColor),
                        const SizedBox(width: 5),
                        Text(
                          formattedTime,
                          style: TextStyle(
                            color: activeColor,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
