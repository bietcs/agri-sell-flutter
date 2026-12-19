import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:agri_sell/services/api/delivery_api_service.dart';
import 'package:agri_sell/services/notifications/notification_service.dart';
import 'package:agri_sell/views/widgets/app_network_image.dart';

class AcceptOrderDetailView extends StatefulWidget {
  final Map<String, dynamic> orderData;

  const AcceptOrderDetailView({super.key, required this.orderData});

  @override
  State<AcceptOrderDetailView> createState() => _AcceptOrderDetailViewState();
}

class _AcceptOrderDetailViewState extends State<AcceptOrderDetailView> {
  bool _isAccepting = false;
  Map<String, dynamic>? _fetchedOrderData;
  bool _isLoadingAuto = false;

  @override
  void initState() {
    super.initState();
    AppNotificationService().stopRinging();
    if (widget.orderData.isEmpty) {
      _loadLatestJob();
    }
  }

  Future<void> _loadLatestJob() async {
    setState(() => _isLoadingAuto = true);
    try {
      final active = await DeliveryApiService().getActiveDeliveries();
      if (active.isNotEmpty && mounted) {
        setState(() {
          _fetchedOrderData = active.first;
          _isLoadingAuto = false;
        });
        return;
      }
      final pending = await DeliveryApiService().getAvailableFeed();
      if (pending.isNotEmpty && mounted) {
        setState(() {
          _fetchedOrderData = pending.first;
          _isLoadingAuto = false;
        });
        return;
      }
    } catch (_) {}
    if (mounted) setState(() => _isLoadingAuto = false);
  }

  Map<String, dynamic> get _resolvedOrderData {
    final base = _fetchedOrderData ?? widget.orderData;
    if (base['orderData'] is Map) {
      final inner = Map<String, dynamic>.from(base['orderData'] as Map);
      inner['orderId'] ??= base['orderId'];
      inner['id'] ??= base['id'];
      return inner;
    }
    return base;
  }

  String _formatAddress(dynamic addressVal) {
    if (addressVal == null) return "Address not provided";
    if (addressVal is String) return addressVal;
    if (addressVal is Map) {
      final map = Map<String, dynamic>.from(addressVal);
      final list = [
        map['fullName'],
        map['phone'],
        map['street'],
        map['city'],
        map['state'],
        map['pinCode'],
      ].where((s) => s != null && s.toString().trim().isNotEmpty).toList();
      return list.join("\n");
    }
    return "Invalid Address";
  }

  Future<void> _acceptOrder() async {
    AppNotificationService().stopRinging();
    final data = _resolvedOrderData;
    final orderId = (data['orderId'] ?? data['id'] ?? widget.orderData['orderId'] ?? widget.orderData['id'])?.toString();
    if (orderId == null || orderId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Error: Order ID not found")),
      );
      return;
    }

    setState(() => _isAccepting = true);

    try {
      final res = await DeliveryApiService().acceptOrder(orderId);
      final bool success = res['success'] == true;
      final String msg = res['message'] ?? (success ? "Order Successfully Assigned to You!" : "Server rejected order acceptance");

      if (!success) {
        throw Exception(msg);
      }

      if (mounted) {
        final pickupOtp = res['pickup_otp']?.toString() ??
            data['pickup_otp']?.toString() ??
            data['pickupOtp']?.toString() ??
            '';

        if (pickupOtp.isNotEmpty) {
          await showDialog(
            context: context,
            barrierDismissible: false,
            builder: (dialogCtx) => AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              title: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.green.withValues(alpha: 0.15),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.check_circle_rounded, color: Colors.green, size: 28),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      "Delivery Job Accepted!",
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                    ),
                  ),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    "Your 6-Digit Pickup Verification OTP is:",
                    style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                    decoration: BoxDecoration(
                      color: Colors.amber.shade50,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.amber.shade700, width: 2),
                    ),
                    child: Text(
                      pickupOtp,
                      style: TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 8,
                        color: Colors.amber.shade900,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.blue.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.info_outline_rounded, color: Colors.blue, size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            "Provide this 6-digit OTP to the seller when picking up the package to verify handover.",
                            style: TextStyle(fontSize: 12, color: Colors.blue.shade900),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              actions: [
                SizedBox(
                  width: double.infinity,
                  height: 44,
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(dialogCtx),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green.shade700,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    child: const Text(
                      "VIEW ACTIVE DELIVERIES",
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ],
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Row(
                children: [
                  const Icon(Icons.check_circle_rounded, color: Colors.white),
                  const SizedBox(width: 8),
                  Expanded(child: Text(msg)),
                ],
              ),
              backgroundColor: Colors.green,
            ),
          );
        }

        if (mounted) {
          context.pushReplacement('/activeDeliveries');
        }
      }
    } catch (e) {
      if (mounted) {
        final errText = e.toString().replaceFirst("Exception: ", "");
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Failed to accept order: $errText"), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isAccepting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (_isLoadingAuto) {
      return Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        appBar: AppBar(
          title: const Text("Delivery Details", style: TextStyle(fontWeight: FontWeight.w700)),
          centerTitle: true,
          elevation: 0,
        ),
        body: const Center(child: CircularProgressIndicator(color: Colors.green)),
      );
    }

    final data = _resolvedOrderData;
    final orderId = (data['orderId'] ?? data['id'] ?? widget.orderData['orderId'] ?? widget.orderData['id'])?.toString() ?? 'UNKNOWN';

    if (data.isEmpty && (orderId == 'UNKNOWN' || orderId.isEmpty)) {
      return Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        appBar: AppBar(
          title: const Text("Delivery Details", style: TextStyle(fontWeight: FontWeight.w700)),
          centerTitle: true,
          elevation: 0,
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(color: Colors.orange.shade50, shape: BoxShape.circle),
                  child: Icon(Icons.assignment_outlined, size: 64, color: Colors.orange.shade700),
                ),
                const SizedBox(height: 24),
                const Text(
                  "No Delivery Selected",
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Text(
                  "Please select an order from the Delivery Feed or Active Deliveries to view detailed delivery routes and order breakdown.",
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey.shade600, fontSize: 14.5, height: 1.5),
                ),
                const SizedBox(height: 24),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  alignment: WrapAlignment.center,
                  children: [
                    ElevatedButton.icon(
                      onPressed: () => context.go('/deliveryFeed'),
                      icon: const Icon(Icons.two_wheeler_rounded),
                      label: const Text("Delivery Feed"),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green.shade700,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => context.go('/activeDeliveries'),
                      icon: const Icon(Icons.local_shipping_rounded),
                      label: const Text("Active Deliveries"),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    }
    
    // Parse order date safely
    DateTime date = DateTime.now();
    final rawDate = data['createdAt'] ?? data['created_at'];
    if (rawDate != null) {
      if (rawDate is DateTime) {
        date = rawDate;
      } else if (rawDate is String) {
        date = DateTime.tryParse(rawDate) ?? DateTime.now();
      }
    }
    final formattedDate = DateFormat('dd MMM yyyy, hh:mm a').format(date);
    
    final items = data['items'] is List ? (data['items'] as List) : [];
    final addressString = _formatAddress(data['shippingAddress'] ?? data['shipping_address']);
    final paymentMethod = data['paymentMethod']?.toString() ?? data['payment_method']?.toString() ?? 'Unknown';
    final orderStatus = (data['status'] ?? widget.orderData['status'] ?? '').toString();
    final isAlreadyAssigned = orderStatus.toLowerCase().contains('accepted') ||
        orderStatus.toLowerCase().contains('picked') ||
        data['delivery_partner_id'] != null;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(orderId != 'UNKNOWN' ? "Job #${orderId.length > 6 ? orderId.substring(0, 6).toUpperCase() : orderId}" : "Job Details", style: const TextStyle(fontWeight: FontWeight.w700)),
        centerTitle: true,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/deliveryFeed');
            }
          },
        ),
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: theme.scaffoldBackgroundColor,
          boxShadow: [
            BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, -4)),
          ],
        ),
        child: SizedBox(
          height: 60,
          child: isAlreadyAssigned
              ? ElevatedButton(
                  onPressed: () => context.pushReplacement('/activeDeliveries'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blue.shade700,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    elevation: 0,
                  ),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.directions_bike, size: 24),
                      SizedBox(width: 12),
                      Text("VIEW IN ACTIVE DELIVERIES", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, letterSpacing: 1.2)),
                    ],
                  ),
                )
              : ElevatedButton(
                  onPressed: _isAccepting ? null : _acceptOrder,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green.shade700,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    elevation: 0,
                  ),
                  child: _isAccepting
                      ? const CircularProgressIndicator(color: Colors.white)
                      : const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.two_wheeler, size: 24),
                            SizedBox(width: 12),
                            Text("ACCEPT DELIVERY JOB", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, letterSpacing: 1.2)),
                          ],
                        ),
                ),
        ),
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Income Banner
              Builder(
                builder: (context) {
                  final dist = (data['distanceKm'] ?? widget.orderData['distanceKm'] ?? 5.0) as num;
                  final platform = (data['platformCharge'] ?? widget.orderData['platformCharge'] ?? 10) as num;
                  final basePay = dist * 10.0; // 10 per KM

                  return Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(colors: [Colors.green.shade800, Colors.green.shade600]),
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [BoxShadow(color: Colors.green.withOpacity(0.3), blurRadius: 15, offset: const Offset(0, 5))],
                    ),
                    child: Column(
                      children: [
                        const Text("Net Earnings (Your Pay)", style: TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.w500)),
                        const SizedBox(height: 8),
                        Text("₹${basePay.toStringAsFixed(2)}", style: const TextStyle(color: Colors.white, fontSize: 36, fontWeight: FontWeight.w900, letterSpacing: 1)),
                        const SizedBox(height: 8),
                        Text(
                          "From ₹${(basePay + platform).toStringAsFixed(0)} Buyer Pay - ₹$platform Platform Fee", 
                          style: const TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w500)
                        ),
                      ],
                    ),
                  );
                }
              ),
              
              const SizedBox(height: 24),
              const Text("Route Overview", style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              const SizedBox(height: 16),
              
              // Map Timeline
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: theme.cardColor,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: theme.dividerColor.withValues(alpha: 0.5)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Column(
                      children: [
                        Container(
                          width: 32, height: 32,
                          decoration: BoxDecoration(color: theme.colorScheme.primary.withOpacity(0.1), shape: BoxShape.circle),
                          child: Icon(Icons.storefront, size: 16, color: theme.colorScheme.primary),
                        ),
                        Container(height: 50, width: 2, color: Colors.grey.shade300),
                        Container(
                          width: 32, height: 32,
                          decoration: BoxDecoration(color: Colors.orange.withOpacity(0.1), shape: BoxShape.circle),
                          child: const Icon(Icons.flag, size: 16, color: Colors.orange),
                        ),
                      ],
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                           const SizedBox(height: 5),
                           Text(items.map((i) => i is Map ? i['sellerId'] : null).toSet().length > 1 ? "Multiple Farm Pickups" : "Farm Pickup", style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                           const SizedBox(height: 8),
                           _buildSellersList(items),
                           const SizedBox(height: 30),
                           const Text("Customer Drop-off", style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                           const SizedBox(height: 4),
                           Text(addressString.replaceAll('\n', ', '), maxLines: 2, overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: Colors.grey.shade600, fontSize: 12, height: 1.4)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text("Items Summary", style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                  Text("Total: ${items.length} Packages", style: TextStyle(color: Colors.grey.shade600, fontWeight: FontWeight.w600)),
                ],
              ),
              const SizedBox(height: 16),

              Container(
                decoration: BoxDecoration(
                  color: theme.cardColor,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: theme.dividerColor.withValues(alpha: 0.5)),
                ),
                child: ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: items.length,
                  separatorBuilder: (_, __) => Divider(height: 1, color: theme.dividerColor.withOpacity(0.5)),
                  itemBuilder: (context, index) {
                    final itemData = items[index] is Map ? Map<String, dynamic>.from(items[index]) : {};
                    final images = itemData['images'] as List?;
                    final imageUrl = images != null && images.isNotEmpty ? images.first.toString() : itemData['imageUrl']?.toString();
                    
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      child: Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              width: 50, height: 50,
                              color: Colors.grey.shade100,
                              child: imageUrl != null
                                  ? AppNetworkImage(imageUrl: imageUrl, width: 50, height: 50, fit: BoxFit.cover, errorWidget: const Icon(Icons.broken_image))
                                  : const Icon(Icons.inventory_2, color: Colors.grey),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(itemData['name']?.toString() ?? 'Item', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                                const SizedBox(height: 4),
                                Text("Quantity: ${itemData['quantity'] ?? 1}", style: TextStyle(color: Colors.grey.shade600, fontSize: 13)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              
              const SizedBox(height: 24),
              const Text("Job Details", style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              const SizedBox(height: 16),
              
              Row(
                children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(color: theme.cardColor, borderRadius: BorderRadius.circular(16), border: Border.all(color: theme.dividerColor.withValues(alpha: 0.5))),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.access_time, size: 20, color: Colors.grey),
                          const SizedBox(height: 8),
                          const Text("Creation Time", style: TextStyle(fontSize: 12, color: Colors.grey)),
                          const SizedBox(height: 4),
                          Text(formattedDate, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(color: theme.cardColor, borderRadius: BorderRadius.circular(16), border: Border.all(color: theme.dividerColor.withValues(alpha: 0.5))),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.payment, size: 20, color: Colors.grey),
                          const SizedBox(height: 8),
                          const Text("Customer Pay", style: TextStyle(fontSize: 12, color: Colors.grey)),
                          const SizedBox(height: 4),
                          Text(paymentMethod, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSellersList(List dynamicItems) {
    if (dynamicItems.isEmpty) return Text("No pickup points", style: TextStyle(color: Colors.grey.shade600, fontSize: 12));
    
    final sellerIds = dynamicItems
        .map((e) => (e is Map) ? (e['seller_id'] ?? e['sellerId'])?.toString() : null)
        .where((id) => id != null && id.isNotEmpty)
        .toSet()
        .toList();
        
    if (sellerIds.isEmpty) return Text("Verified Regional Farm", style: TextStyle(color: Colors.grey.shade600, fontSize: 12));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: sellerIds.map((sid) {
        final matchingItem = dynamicItems.firstWhere(
          (e) => (e is Map) && ((e['seller_id'] ?? e['sellerId'])?.toString() == sid),
          orElse: () => null,
        );
        final farmLabel = (matchingItem is Map ? (matchingItem['supplier_name'] ?? matchingItem['supplierName']) : null)?.toString() ??
            "Partner Farm (${sid!.length > 8 ? sid.substring(0, 8).toUpperCase() : sid})";

        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 4.0),
                child: Icon(Icons.circle, size: 8, color: Colors.green.shade600),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(farmLabel, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                    const SizedBox(height: 2),
                    Text("Pickup location verified by AgriSell", style: TextStyle(color: Colors.grey.shade600, fontSize: 12, height: 1.3)),
                  ],
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}
