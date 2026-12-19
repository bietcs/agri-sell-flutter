import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:agri_sell/core/constants/api_constants.dart';
import 'package:agri_sell/services/api/seller_api_service.dart';
import 'package:agri_sell/views/widgets/app_network_image.dart';

class SellerOrdersView extends StatefulWidget {
  const SellerOrdersView({super.key});

  @override
  State<SellerOrdersView> createState() => _SellerOrdersViewState();
}

class _SellerOrdersViewState extends State<SellerOrdersView> {
  final SellerApiService _sellerApi = SellerApiService();
  late Future<List<Map<String, dynamic>>> _ordersFuture;

  @override
  void initState() {
    super.initState();
    _loadOrders();
  }

  void _loadOrders() {
    _ordersFuture = _sellerApi.getSellerOrders();
  }

  Future<void> _refresh() async {
    setState(() {
      _loadOrders();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDesktop = MediaQuery.of(context).size.width >= 720;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text("Incoming Orders & Packaging", style: TextStyle(fontWeight: FontWeight.w700)),
        centerTitle: true,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/');
            }
          },
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: "Refresh Orders",
            onPressed: _refresh,
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: isDesktop ? 860 : double.infinity),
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
                        Icon(Icons.error_outline_rounded, size: 48, color: Colors.red.shade400),
                        const SizedBox(height: 16),
                        Text(
                          "Failed to load orders\n${snapshot.error}",
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.red.shade700),
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton.icon(
                          onPressed: _refresh,
                          icon: const Icon(Icons.refresh_rounded),
                          label: const Text("Try Again"),
                        ),
                      ],
                    ),
                  ),
                );
              }

              final orders = snapshot.data ?? [];

              if (orders.isEmpty) {
                return RefreshIndicator(
                  onRefresh: _refresh,
                  child: ListView(
                    children: [
                      SizedBox(height: MediaQuery.of(context).size.height * 0.25),
                      Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(20),
                              decoration: BoxDecoration(
                                color: Colors.green.withValues(alpha: 0.1),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.receipt_long_rounded, size: 56, color: Colors.green),
                            ),
                            const SizedBox(height: 20),
                            const Text(
                              "No Incoming Orders Yet",
                              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              "When customers order your agricultural produce,\ndetails will appear here with requested quantities.",
                              textAlign: TextAlign.center,
                              style: TextStyle(color: Colors.grey, height: 1.4),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              }

              return RefreshIndicator(
                onRefresh: _refresh,
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
                  itemCount: orders.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 16),
                  itemBuilder: (context, index) {
                    final order = orders[index];
                    return _SellerOrderCard(
                      key: ValueKey(order['id'] ?? index),
                      order: order,
                      onRefreshNeeded: _refresh,
                    );
                  },
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _SellerOrderCard extends StatefulWidget {
  final Map<String, dynamic> order;
  final VoidCallback onRefreshNeeded;

  const _SellerOrderCard({
    super.key,
    required this.order,
    required this.onRefreshNeeded,
  });

  @override
  State<_SellerOrderCard> createState() => _SellerOrderCardState();
}

class _SellerOrderCardState extends State<_SellerOrderCard> {
  final SellerApiService _sellerApi = SellerApiService();
  bool _isPacking = false;
  late String _currentStatus;

  @override
  void initState() {
    super.initState();
    _currentStatus = (widget.order['status'] ?? 'Pending').toString();
  }

  @override
  void didUpdateWidget(covariant _SellerOrderCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    final newStatus = (widget.order['status'] ?? 'Pending').toString();
    if (newStatus != _currentStatus) {
      _currentStatus = newStatus;
    }
  }

  Color _getStatusColor(String status) {
    final s = status.toLowerCase();
    if (s.contains('pending') || s.contains('placed')) return Colors.orange;
    if (s.contains('packed') || s.contains('ready')) return Colors.teal;
    if (s.contains('accept') || s.contains('assigned')) return Colors.blue;
    if (s.contains('out')) return Colors.deepPurple;
    if (s.contains('delivered')) return Colors.green;
    if (s.contains('cancel')) return Colors.red;
    return Colors.blueGrey;
  }

  IconData _getStatusIcon(String status) {
    final s = status.toLowerCase();
    if (s.contains('pending') || s.contains('placed')) return Icons.hourglass_top_rounded;
    if (s.contains('packed') || s.contains('ready')) return Icons.inventory_2_rounded;
    if (s.contains('accept') || s.contains('assigned')) return Icons.two_wheeler_rounded;
    if (s.contains('out')) return Icons.local_shipping_rounded;
    if (s.contains('delivered')) return Icons.check_circle_rounded;
    return Icons.info_outline_rounded;
  }

  Future<void> _handleMarkPacked(String orderId) async {
    setState(() => _isPacking = true);
    try {
      final success = await _sellerApi.markOrderPacked(orderId);
      if (mounted) {
        if (success) {
          setState(() {
            _currentStatus = 'Packed & Ready for Handover';
          });
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Row(
                children: [
                  Icon(Icons.check_circle_rounded, color: Colors.white),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text("Order marked as packed! Delivery partner will be notified."),
                  ),
                ],
              ),
              backgroundColor: Colors.teal.shade700,
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
          );
          widget.onRefreshNeeded();
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text("Failed to update packaging status. Please try again."),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Error: $e"),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isPacking = false);
      }
    }
  }

  void _showHandoverOtpDialog(
    String orderId,
    String partnerName,
    String partnerPhone,
  ) {
    final otpCtrl = TextEditingController();
    bool isVerifying = false;
    String? errorMessage;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (dialogBuilderCtx, setDialogState) {
          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.indigo.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.handshake_rounded, color: Colors.indigo, size: 24),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    "Hand Over Packaged Product",
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                  ),
                ),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "Before handing over the packaged product, enter the 6-digit OTP shown on ${partnerName.isNotEmpty ? partnerName : 'the delivery partner'}'s screen to verify their identity.",
                    style: const TextStyle(fontSize: 13, height: 1.3),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.blue.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.blue.withValues(alpha: 0.2)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.two_wheeler_rounded, color: Colors.blue, size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            "Partner: $partnerName${partnerPhone.isNotEmpty ? ' ($partnerPhone)' : ''}",
                            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    "Enter 6-Digit OTP given by Delivery Partner:",
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: otpCtrl,
                    keyboardType: TextInputType.number,
                    maxLength: 6,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 8,
                    ),
                    decoration: InputDecoration(
                      hintText: "••••••",
                      counterText: "",
                      hintStyle: TextStyle(letterSpacing: 6, color: Colors.grey.shade400),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      contentPadding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                  if (errorMessage != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      errorMessage!,
                      style: const TextStyle(color: Colors.red, fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: isVerifying ? null : () => Navigator.pop(dialogCtx),
                child: const Text("Cancel"),
              ),
              ElevatedButton(
                onPressed: isVerifying
                    ? null
                    : () async {
                        final otp = otpCtrl.text.trim();
                        if (otp.length != 6) {
                          setDialogState(() => errorMessage = "Please enter the complete 6-digit OTP");
                          return;
                        }
                        setDialogState(() {
                          isVerifying = true;
                          errorMessage = null;
                        });

                        final res = await _sellerApi.handoverOrder(orderId: orderId, otp: otp);
                        if (res['success'] == true) {
                          if (dialogCtx.mounted) Navigator.pop(dialogCtx);
                          if (mounted) {
                            setState(() {
                              _currentStatus = 'Out for delivery';
                            });
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Row(
                                  children: [
                                    const Icon(Icons.check_circle_rounded, color: Colors.white),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text("Package verified and handed over to $partnerName! Order is now Out for Delivery."),
                                    ),
                                  ],
                                ),
                                backgroundColor: Colors.deepPurple.shade700,
                                behavior: SnackBarBehavior.floating,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                            );
                            widget.onRefreshNeeded();
                          }
                        } else {
                          setDialogState(() {
                            isVerifying = false;
                            errorMessage = res['message'] ?? "Invalid OTP PIN";
                          });
                        }
                      },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.indigo.shade700,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                child: isVerifying
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Text("VERIFY OTP & HAND OVER", style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final orderId = widget.order['id']?.toString() ?? 'UNKNOWN';
    final shortId = orderId.length > 8 ? orderId.substring(0, 8) : orderId;
    final status = _currentStatus;
    final statusColor = _getStatusColor(status);

    DateTime orderDate = DateTime.now();
    final rawDate = widget.order['created_at'] ?? widget.order['createdAt'];
    if (rawDate != null) {
      if (rawDate is DateTime) {
        orderDate = rawDate;
      } else if (rawDate is String) {
        orderDate = DateTime.tryParse(rawDate) ?? DateTime.now();
      }
    }
    final formattedDate = DateFormat('dd MMM yyyy, hh:mm a').format(orderDate);

    final buyerName = (widget.order['buyer_name'] ?? widget.order['buyerName'] ?? 'Customer').toString();
    final buyerPhone = (widget.order['buyer_phone'] ?? widget.order['buyerPhone'] ?? '').toString();

    // Shipping Address
    final shipping = widget.order['shipping_address'] ?? widget.order['shippingAddress'];
    String addressText = "Delivery address not specified";
    if (shipping is Map) {
      final parts = [
        shipping['street'],
        shipping['city'],
        shipping['state'],
        shipping['pinCode'] ?? shipping['pincode'],
      ].where((s) => s != null && s.toString().trim().isNotEmpty).toList();
      if (parts.isNotEmpty) addressText = parts.join(', ');
    } else if (shipping is String && shipping.isNotEmpty) {
      addressText = shipping;
    }

    // Items belonging to this seller
    final rawItems = widget.order['items'] ?? widget.order['Items'];
    final List<Map<String, dynamic>> items = rawItems is List
        ? rawItems.map((e) => Map<String, dynamic>.from(e as Map)).toList()
        : [];

    // Delivery Partner Details
    final partnerId = widget.order['delivery_partner_id'] ?? widget.order['deliveryPartnerId'];
    final partnerName = (widget.order['delivery_partner_name'] ?? widget.order['deliveryPartnerName'] ?? '').toString();
    final partnerPhone = (widget.order['delivery_partner_phone'] ?? widget.order['deliveryPartnerPhone'] ?? '').toString();
    final partnerVehicle = (widget.order['delivery_partner_vehicle'] ?? widget.order['deliveryPartnerVehicle'] ?? '').toString();
    final partnerVehReg = (widget.order['delivery_partner_vehicle_number'] ?? widget.order['deliveryPartnerVehicleNumber'] ?? '').toString();
    final hasPartner = (partnerId != null && partnerId.toString().trim().isNotEmpty) ||
        partnerName.trim().isNotEmpty ||
        status.toLowerCase().contains('accept') ||
        status.toLowerCase().contains('assigned');

    final statusLower = status.toLowerCase();
    final isPacked = statusLower.contains('packed') || statusLower.contains('ready');
    final isOutForDelivery = statusLower.contains('out');
    final isDelivered = statusLower.contains('delivered');
    final isCancelled = statusLower.contains('cancel');
    final canPack = !isPacked && !isOutForDelivery && !isDelivered && !isCancelled;
    final canHandover = hasPartner && !isOutForDelivery && !isDelivered && !isCancelled;

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. Header: Order ID + Status
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Text(
                            "Order #",
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                          ),
                          Flexible(
                            child: Text(
                              shortId.toUpperCase(),
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                                color: Colors.green.shade700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        formattedDate,
                        style: TextStyle(color: theme.textTheme.bodySmall?.color, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: statusColor.withValues(alpha: 0.3)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(_getStatusIcon(status), size: 14, color: statusColor),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            status,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: statusColor,
                              fontWeight: FontWeight.bold,
                              fontSize: 11.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const Divider(height: 24),

            // 2. Customer Information & Delivery Destination
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.person_pin_circle_rounded, size: 20, color: Colors.blue.shade700),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "Customer: $buyerName",
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
                      ),
                      if (buyerPhone.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          "Phone: $buyerPhone",
                          style: TextStyle(color: theme.textTheme.bodySmall?.color, fontSize: 12),
                        ),
                      ],
                      const SizedBox(height: 2),
                      Text(
                        "Delivery: $addressText",
                        style: TextStyle(color: theme.textTheme.bodySmall?.color, fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // 3. Demanded Product Details and Quantities (Packaging Details)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: theme.dividerColor.withValues(alpha: 0.4)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.inventory_2_outlined, size: 16, color: Colors.green),
                      SizedBox(width: 6),
                      Text(
                        "Demanded Products & Quantities for Packaging",
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ...items.map((item) {
                    final name = (item['name'] ?? 'Product').toString();
                    final qty = (item['quantity'] as num?)?.toInt() ?? 1;
                    final unit = (item['unit'] ?? 'kg').toString();
                    final price = ((item['price'] ?? 0) as num).toDouble();
                    final imgUrl = ApiConstants.resolveMediaUrl(
                      (item['image_url'] ?? item['imageUrl'] ?? '').toString(),
                    );

                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: imgUrl.isNotEmpty
                                ? AppNetworkImage(
                                    imageUrl: imgUrl,
                                    width: 38,
                                    height: 38,
                                    fit: BoxFit.cover,
                                    errorWidget: _fallbackThumb(),
                                  )
                                : _fallbackThumb(),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  name,
                                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                Text(
                                  "₹${price.toStringAsFixed(2)} per $unit",
                                  style: TextStyle(color: theme.textTheme.bodySmall?.color, fontSize: 11),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.green.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              "Pack Qty: $qty $unit",
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: isDark ? const Color(0xFF4ADE80) : Colors.green.shade800,
                                fontSize: 12.5,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            "₹${(price * qty).toStringAsFixed(2)}",
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),

            // 4. Packaging Action / Status Workflow
            const SizedBox(height: 14),
            if (canPack)
              SizedBox(
                width: double.infinity,
                height: 44,
                child: ElevatedButton.icon(
                  onPressed: _isPacking ? null : () => _handleMarkPacked(orderId),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.teal.shade700,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    elevation: 0,
                  ),
                  icon: _isPacking
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Icon(Icons.inventory_2_rounded, size: 20),
                  label: Text(
                    _isPacking ? "Updating Status..." : "Mark as Packed & Ready for Handover",
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
                  ),
                ),
              )
            else if (isPacked)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: Colors.teal.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.teal.withValues(alpha: 0.3)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.check_circle_rounded, color: Colors.teal, size: 22),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            "Packaged & Ready for Handover",
                            style: TextStyle(fontWeight: FontWeight.bold, color: Colors.teal, fontSize: 13),
                          ),
                          Text(
                            hasPartner
                                ? "Hand over this package to delivery partner $partnerName upon arrival."
                                : "Awaiting delivery partner assignment for pickup.",
                            style: TextStyle(fontSize: 11.5, color: theme.textTheme.bodySmall?.color),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              )
            else if (isOutForDelivery)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: Colors.deepPurple.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.deepPurple.withValues(alpha: 0.3)),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.local_shipping_rounded, color: Colors.deepPurple, size: 22),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        "Package Handed Over — En route to customer with delivery partner.",
                        style: TextStyle(fontWeight: FontWeight.bold, color: Colors.deepPurple, fontSize: 12.5),
                      ),
                    ),
                  ],
                ),
              )
            else if (isDelivered)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: Colors.green.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.green.withValues(alpha: 0.3)),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.verified_rounded, color: Colors.green, size: 22),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        "Order Delivered — Verified via Customer OTP.",
                        style: TextStyle(fontWeight: FontWeight.bold, color: Colors.green, fontSize: 12.5),
                      ),
                    ),
                  ],
                ),
              ),

            // 5. Delivery Partner Assigned Details
            const SizedBox(height: 14),
            if (hasPartner)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.blue.withValues(alpha: isDark ? 0.15 : 0.06),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.blue.withValues(alpha: 0.25)),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.blue.withValues(alpha: 0.2),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.two_wheeler_rounded, color: Colors.blue, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Text(
                                "Delivery Partner: ",
                                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5),
                              ),
                              Flexible(
                                child: Text(
                                  partnerName.isNotEmpty ? partnerName : "Assigned",
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12.5,
                                    color: isDark ? Colors.blue.shade300 : Colors.blue.shade700,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          if (partnerVehicle.isNotEmpty || partnerVehReg.isNotEmpty)
                            Text(
                              "Vehicle: $partnerVehicle ${partnerVehReg.isNotEmpty ? '($partnerVehReg)' : ''}",
                              style: TextStyle(color: theme.textTheme.bodySmall?.color, fontSize: 11.5),
                            ),
                          if (partnerPhone.isNotEmpty)
                            InkWell(
                              onTap: () async {
                                final uri = Uri.parse('tel:$partnerPhone');
                                if (await canLaunchUrl(uri)) launchUrl(uri);
                              },
                              child: Text(
                                "Phone: $partnerPhone (Tap to call)",
                                style: const TextStyle(
                                  color: Colors.blue,
                                  fontSize: 11.5,
                                  decoration: TextDecoration.underline,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              )
            else
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.orange.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.orange.withValues(alpha: 0.2)),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.hourglass_empty_rounded, size: 16, color: Colors.orange),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        "Awaiting Delivery Partner assignment from nearby fleet.",
                        style: TextStyle(fontSize: 12, color: Colors.orange),
                      ),
                    ),
                  ],
                ),
              ),

            // Handover Action Button only when accepted by delivery partner
            if (canHandover) ...[
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 46,
                child: ElevatedButton.icon(
                  onPressed: () => _showHandoverOtpDialog(orderId, partnerName, partnerPhone),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.indigo.shade700,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    elevation: 1,
                  ),
                  icon: const Icon(Icons.handshake_rounded, size: 24),
                  label: const Text(
                    "HAND OVER PACKAGED PRODUCT (ENTER PARTNER OTP)",
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, letterSpacing: 0.5),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Icon(Icons.verified_user_outlined, size: 14, color: Colors.green.shade700),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      "Ask the delivery partner for their 6-digit OTP before releasing packaged goods to confirm identity.",
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                        color: isDark ? Colors.indigo.shade200 : Colors.indigo.shade700,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _fallbackThumb() {
    return Container(
      width: 38,
      height: 38,
      color: Colors.grey.withValues(alpha: 0.2),
      child: const Icon(Icons.image_outlined, size: 20, color: Colors.grey),
    );
  }
}

