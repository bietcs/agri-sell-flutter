import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:agri_sell/services/api/delivery_api_service.dart';
import 'package:agri_sell/services/notifications/notification_service.dart';
import 'package:agri_sell/controllers/user_role_controller.dart';
import 'package:get/get.dart';

class DeliveryOrdersFeedView extends StatefulWidget {
  const DeliveryOrdersFeedView({super.key});

  @override
  State<DeliveryOrdersFeedView> createState() => _DeliveryOrdersFeedViewState();
}

class _DeliveryOrdersFeedViewState extends State<DeliveryOrdersFeedView> {
  final DeliveryApiService _deliveryApi = DeliveryApiService();
  late Future<List<Map<String, dynamic>>> _feedFuture;

  @override
  void initState() {
    super.initState();
    AppNotificationService().stopRinging();
    _loadFeed();
  }

  void _loadFeed() {
    _feedFuture = _deliveryApi.getAvailableFeed();
  }

  void _refresh() {
    setState(() {
      _loadFeed();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text("Available Deliveries", style: TextStyle(fontWeight: FontWeight.w700)),
        centerTitle: true,
        elevation: 0,
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _refresh),
        ],
      ),
      body: Obx(() {
        final isVerifiedPartner = Get.isRegistered<UserRoleController>() &&
            UserRoleController.to.isDeliveryPartner.value;
        if (!isVerifiedPartner) {
          final hasApplied = Get.isRegistered<UserRoleController>() &&
              UserRoleController.to.hasAppliedToBeDeliveryPartner.value;
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(22),
                      decoration: BoxDecoration(
                        color: Colors.orange.withValues(alpha: 0.14),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.verified_user_outlined, size: 56, color: Colors.orange),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      hasApplied ? "Document Verification Pending" : "Verification Required",
                      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      hasApplied
                          ? "You have already applied to become a delivery partner. Your status is pending for document verification. Only admin-verified partners can take up delivery requests."
                          : "Please apply and get verified by an admin before taking up delivery requests.",
                      textAlign: TextAlign.center,
                      style: TextStyle(color: theme.textTheme.bodySmall?.color, height: 1.5),
                    ),
                    const SizedBox(height: 24),
                    ElevatedButton.icon(
                      onPressed: () => context.go('/becomeDeliveryPartner'),
                      icon: const Icon(Icons.badge_outlined),
                      label: Text(hasApplied ? "View Application Status" : "Apply Now"),
                    ),
                  ],
                ),
              ),
            ),
          );
        }
        return FutureBuilder<List<Map<String, dynamic>>>(
        future: _feedFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator(color: Colors.green));
          }
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Text(
                  "Error loading feed:\n${snapshot.error}",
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
                return _DeliveryJobCard(orderId: orderId, orderData: data);
              },
            ),
          );
        },
      );
      }),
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
                decoration: BoxDecoration(
                  color: Colors.green.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.check_circle_outline, size: 60, color: Colors.green),
              ),
              const SizedBox(height: 16),
              Text(
                "No Pending Orders",
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: theme.textTheme.titleLarge?.color,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                "Everything is delivered for now!\nCheck back later.",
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

class _DeliveryJobCard extends StatelessWidget {
  final String orderId;
  final Map<String, dynamic> orderData;

  const _DeliveryJobCard({required this.orderId, required this.orderData});

  String _extractCity(dynamic addressVal) {
    if (addressVal != null && addressVal is Map) {
      return addressVal['city']?.toString() ?? "Local Area";
    }
    return "Local Area";
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    DateTime date = DateTime.now();
    final createdVal = orderData['createdAt'] ?? orderData['created_at'];
    if (createdVal is String) {
      date = DateTime.tryParse(createdVal) ?? DateTime.now();
    }

    final formattedDate = DateFormat('dd MMM, hh:mm a').format(date);
    final distance = (orderData['distanceKm'] as num?)?.toDouble() ?? 5.2;
    final totalAmount = (orderData['totalAmount'] as num?)?.toDouble() ?? 0.0;
    final destinationCity = _extractCity(orderData['shippingAddress']);

    return Card(
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () {
          AppNotificationService().stopRinging();
          context.push('/acceptDeliveryOrder', extra: {
            'orderId': orderId,
            'id': orderId,
            ...orderData,
            'orderData': orderData,
          });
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
                      color: Colors.orange.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text("Ready to Pick", style: TextStyle(color: Colors.orange, fontWeight: FontWeight.bold, fontSize: 12)),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  const Icon(Icons.location_on_outlined, size: 18, color: Colors.green),
                  const SizedBox(width: 6),
                  Text("Deliver to: $destinationCity (~${distance.toStringAsFixed(1)} km)", style: const TextStyle(fontWeight: FontWeight.w600)),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text("Amount: ₹${totalAmount.toStringAsFixed(2)}", style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.green)),
                  Text(formattedDate, style: TextStyle(color: theme.textTheme.bodySmall?.color, fontSize: 12)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
