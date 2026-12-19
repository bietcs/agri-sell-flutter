import 'package:get/get.dart';
import 'package:agri_sell/controllers/user_role_controller.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:agri_sell/services/api/notification_api_service.dart';

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key});

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  final NotificationApiService _notifApi = NotificationApiService();
  late Future<List<Map<String, dynamic>>> _notifsFuture;

  @override
  void initState() {
    super.initState();
    _loadNotifications();
  }

  void _loadNotifications() {
    _notifsFuture = _notifApi.getNotifications();
  }

  Future<void> _refresh() async {
    setState(() {
      _loadNotifications();
    });
  }

  Future<void> _markAllAsRead() async {
    final success = await _notifApi.markAllAsRead();
    if (success && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("All notifications marked as read"),
          backgroundColor: Colors.green,
          duration: Duration(seconds: 2),
        ),
      );
      _refresh();
    }
  }

  static Map<String, String> _getActionDetails(Map<String, dynamic> n) {
    final type = (n['type'] ?? '').toString().toLowerCase();
    final roleCtrl = Get.isRegistered<UserRoleController>() ? UserRoleController.to : null;
    final isSeller = roleCtrl?.isSeller.value ?? false;
    final isPartner = roleCtrl?.isDeliveryPartner.value ?? false;

    if (type.contains('accepted') || type.contains('placed') || type.contains('packed')) {
      if (isSeller) {
        return {'label': 'Package & Handover', 'path': '/sellerOrders'};
      }
      if (isPartner) {
        return {'label': 'Pickup Order', 'path': '/activeDeliveries'};
      }
      return {'label': 'Track Order', 'path': '/myOrder'};
    }
    if (type.contains('out') || type.contains('delivery')) {
      if (isPartner) {
        return {'label': 'Drop-off & OTP', 'path': '/activeDeliveries'};
      }
      return {'label': 'View Delivery PIN', 'path': '/myOrder'};
    }
    return {'label': 'View Details', 'path': '/myOrder'};
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bool isDesktop = MediaQuery.of(context).size.width >= 600;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text("Notifications", style: TextStyle(fontWeight: FontWeight.w700)),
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
          TextButton.icon(
            onPressed: _markAllAsRead,
            icon: const Icon(Icons.done_all_rounded, size: 18),
            label: const Text("Mark all read"),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Center(
        child: Container(
          constraints: BoxConstraints(maxWidth: isDesktop ? 780 : double.infinity),
          child: FutureBuilder<List<Map<String, dynamic>>>(
            future: _notifsFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator(color: Colors.green));
              }

              final notifications = snapshot.data ?? [];

              if (notifications.isEmpty) {
                return RefreshIndicator(
                  onRefresh: _refresh,
                  child: ListView(
                    children: [
                      SizedBox(height: MediaQuery.of(context).size.height * 0.28),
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
                              child: const Icon(Icons.notifications_none_rounded, size: 56, color: Colors.green),
                            ),
                            const SizedBox(height: 16),
                            const Text(
                              "No Notifications Yet",
                              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              "You will receive alerts here when orders are placed\nor delivery partners are assigned.",
                              textAlign: TextAlign.center,
                              style: TextStyle(color: theme.textTheme.bodySmall?.color, height: 1.4),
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
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                  itemCount: notifications.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final item = notifications[index];
                    final action = _getActionDetails(item);
                    return _NotificationTile(
                      notification: item,
                      actionLabel: action['label']!,
                      onTap: () {
                        final id = item['id']?.toString();
                        if (id != null && id.isNotEmpty) {
                          _notifApi.markAsRead(id);
                        }
                        context.push(action['path']!);
                      },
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

class _NotificationTile extends StatelessWidget {
  final Map<String, dynamic> notification;
  final String actionLabel;
  final VoidCallback? onTap;

  const _NotificationTile({
    required this.notification,
    required this.actionLabel,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final type = (notification['type'] ?? 'order').toString().toLowerCase();
    final isRead = notification['is_read'] == true || notification['isRead'] == true;
    final title = (notification['title'] ?? 'Notification').toString();
    final body = (notification['body'] ?? '').toString();

    DateTime date = DateTime.now();
    final rawDate = notification['created_at'] ?? notification['createdAt'];
    if (rawDate != null) {
      if (rawDate is DateTime) {
        date = rawDate;
      } else if (rawDate is String) {
        date = DateTime.tryParse(rawDate) ?? DateTime.now();
      }
    }
    final formattedTime = DateFormat('dd MMM, hh:mm a').format(date);

    IconData icon = Icons.notifications_rounded;
    Color iconColor = Colors.green;

    if (type.contains('placed')) {
      icon = Icons.shopping_bag_outlined;
      iconColor = Colors.orange;
    } else if (type.contains('accepted') || type.contains('delivery')) {
      icon = Icons.two_wheeler_rounded;
      iconColor = Colors.blue;
    } else if (type.contains('delivered')) {
      icon = Icons.check_circle_outline_rounded;
      iconColor = Colors.green;
    }

    return Material(
      color: isRead
          ? (isDark ? const Color(0xFF1E293B) : Colors.white)
          : (isDark ? const Color(0xFF0F2537) : const Color(0xFFF0FDF4)),
      elevation: isRead ? 0.5 : 1.5,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: isRead
              ? theme.dividerColor.withValues(alpha: 0.15)
              : Colors.green.withValues(alpha: 0.4),
          width: isRead ? 1 : 1.5,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: iconColor.withValues(alpha: 0.15),
                child: Icon(icon, color: iconColor, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Text(
                            title,
                            style: TextStyle(
                              fontWeight: isRead ? FontWeight.w600 : FontWeight.bold,
                              fontSize: 14,
                              color: isDark ? Colors.white : Colors.black87,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (!isRead)
                          Container(
                            width: 8,
                            height: 8,
                            margin: const EdgeInsets.only(left: 6),
                            decoration: const BoxDecoration(
                              color: Colors.green,
                              shape: BoxShape.circle,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      body,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: theme.textTheme.bodyMedium?.color?.withValues(alpha: 0.85),
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          formattedTime,
                          style: TextStyle(fontSize: 11.5, color: theme.textTheme.bodySmall?.color),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.green.withValues(alpha: isDark ? 0.2 : 0.12),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.green.withValues(alpha: 0.35)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.touch_app_rounded, size: 13, color: isDark ? const Color(0xFF4ADE80) : Colors.green.shade800),
                              const SizedBox(width: 4),
                              Text(
                                "Action: $actionLabel",
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.bold,
                                  color: isDark ? const Color(0xFF4ADE80) : Colors.green.shade800,
                                ),
                              ),
                              const SizedBox(width: 3),
                              Icon(Icons.arrow_forward_rounded, size: 12, color: isDark ? const Color(0xFF4ADE80) : Colors.green.shade800),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
