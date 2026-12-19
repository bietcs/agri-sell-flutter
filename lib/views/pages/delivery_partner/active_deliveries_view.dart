import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:agri_sell/services/api/delivery_api_service.dart';

class ActiveDeliveriesView extends StatefulWidget {
  const ActiveDeliveriesView({super.key});

  @override
  State<ActiveDeliveriesView> createState() => _ActiveDeliveriesViewState();
}

class _ActiveDeliveriesViewState extends State<ActiveDeliveriesView> {
  final DeliveryApiService _deliveryApi = DeliveryApiService();
  late Future<List<Map<String, dynamic>>> _deliveriesFuture;

  @override
  void initState() {
    super.initState();
    _loadDeliveries();
  }

  void _loadDeliveries() {
    _deliveriesFuture = _deliveryApi.getActiveDeliveries();
  }

  void _refresh() {
    setState(() {
      _loadDeliveries();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text("Active Assigned Deliveries", style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18)),
        centerTitle: true,
        elevation: 0,
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _refresh),
        ],
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _deliveriesFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator(color: Colors.blue));
          }
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Text(
                  "Error loading active deliveries:\n${snapshot.error}",
                  style: TextStyle(color: Colors.red.shade700),
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }

          final orders = snapshot.data ?? [];

          if (orders.isEmpty) {
            return _buildEmptyState();
          }

          return RefreshIndicator(
            onRefresh: () async => _refresh(),
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
              itemCount: orders.length,
              separatorBuilder: (_, __) => const SizedBox(height: 16),
              itemBuilder: (context, index) {
                final data = orders[index];
                final orderId = data['id']?.toString() ?? '';
                return _ActiveJobCard(
                  orderId: orderId,
                  orderData: data,
                  onRefreshNeeded: _refresh,
                );
              },
            ),
          );
        },
      ),
    );
  }

  Widget _buildEmptyState() {
    return Builder(
      builder: (context) {
        final theme = Theme.of(context);
        return Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(color: Colors.green.withValues(alpha: 0.12), shape: BoxShape.circle),
                child: const Icon(Icons.motorcycle, size: 60, color: Colors.green),
              ),
              const SizedBox(height: 16),
              Text(
                "No Active Deliveries",
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: theme.textTheme.titleLarge?.color),
              ),
              const SizedBox(height: 8),
              Text(
                "You haven't accepted any jobs yet.\nBrowse available deliveries to earn!",
                textAlign: TextAlign.center,
                style: TextStyle(color: theme.textTheme.bodySmall?.color, height: 1.5),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ActiveJobCard extends StatelessWidget {
  final String orderId;
  final Map<String, dynamic> orderData;
  final VoidCallback onRefreshNeeded;

  const _ActiveJobCard({
    required this.orderId,
    required this.orderData,
    required this.onRefreshNeeded,
  });

  String _extractCity(dynamic addressVal) {
    if (addressVal != null && addressVal is Map) {
      return addressVal['city']?.toString() ?? "Local Area";
    }
    return "Local Area";
  }

  @override
  Widget build(BuildContext context) {
    final status = orderData['status']?.toString() ?? 'Accepted';
    final distance = ((orderData['distanceKm'] ?? orderData['distance_km']) as num?)?.toDouble() ?? 5.0;
    final totalAmount = ((orderData['totalAmount'] ?? orderData['total_amount']) as num?)?.toDouble() ?? 0.0;
    final destinationCity = _extractCity(orderData['shippingAddress'] ?? orderData['shipping_address']);

    final isOutForDelivery = status.toLowerCase().contains('out');
    final pickupOtp = (orderData['pickup_otp'] ?? orderData['pickupOtp'] ?? orderData['delivery_otp'] ?? orderData['deliveryOtp'])?.toString() ?? '';

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () async {
          await context.push('/completeDelivery', extra: {
            'orderId': orderId,
            'orderData': orderData,
          });
          onRefreshNeeded();
        },
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text("Order #$orderId", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: (isOutForDelivery ? Colors.blue : Colors.orange).withOpacity(0.1),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      status,
                      style: TextStyle(
                        color: isOutForDelivery ? Colors.blue : Colors.orange,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  const Icon(Icons.location_on_outlined, size: 18, color: Colors.blue),
                  const SizedBox(width: 6),
                  Text("Deliver to: $destinationCity (~${distance.toStringAsFixed(1)} km)",
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                ],
              ),
              const SizedBox(height: 8),
              if (pickupOtp.isNotEmpty && !isOutForDelivery) ...[
                Container(
                  margin: const EdgeInsets.only(top: 8, bottom: 12),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.amber.shade50,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.amber.shade700, width: 1.5),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: Colors.amber.shade100,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(Icons.vpn_key_rounded, size: 18, color: Colors.amber.shade900),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              "OTP TO GIVE TO SELLER",
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w900,
                                color: Colors.amber.shade900,
                                letterSpacing: 0.5,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              "Give to seller before pickup:",
                              style: TextStyle(fontSize: 11, color: Colors.grey.shade700),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.amber.shade800),
                        ),
                        child: Text(
                          pickupOtp,
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 2,
                            color: Colors.amber.shade900,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text("Total: ₹${totalAmount.toStringAsFixed(2)}",
                      style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.green)),
                  const Text("Tap to view details >", style: TextStyle(color: Colors.blue, fontSize: 12, fontWeight: FontWeight.bold)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
