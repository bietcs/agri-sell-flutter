import 'dart:async';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:get/get.dart';
import 'package:agri_sell/controllers/user_role_controller.dart';
import 'package:agri_sell/services/api/notification_api_service.dart';

class NotificationIcon extends StatefulWidget {
  final Color? color;
  const NotificationIcon({super.key, this.color});

  @override
  State<NotificationIcon> createState() => _NotificationIconState();
}

class _NotificationIconState extends State<NotificationIcon> {
  final NotificationApiService _api = NotificationApiService();
  List<Map<String, dynamic>> _notifications = [];
  bool _isLoading = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _fetch();
    // Auto refresh notifications every 30 seconds for live pending action updates
    _timer = Timer.periodic(const Duration(seconds: 30), (_) => _fetch());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _fetch() async {
    if (!mounted) return;
    final list = await _api.getNotifications();
    if (!mounted) return;
    final sameLength = list.length == _notifications.length;
    final sameHead = sameLength &&
        (list.isEmpty ||
            (list.first['id'] == _notifications.first['id'] &&
                list.first['is_read'] == _notifications.first['is_read'] &&
                list.first['isRead'] == _notifications.first['isRead']));
    if (!sameHead) {
      setState(() {
        _notifications = list;
      });
    }
  }

  Map<String, String> _getActionDetails(Map<String, dynamic> n) {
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
    return {'label': 'View Order', 'path': '/myOrder'};
  }

  Future<void> _handleActionTap(Map<String, dynamic> n) async {
    final id = n['id']?.toString();
    if (id != null && id.isNotEmpty) {
      _api.markAsRead(id);
    }
    final action = _getActionDetails(n);
    if (mounted) {
      context.push(action['path']!);
      _fetch();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final iconColor = widget.color ?? theme.textTheme.bodyLarge?.color;

    final unreadCount = _notifications.where((n) => n['is_read'] != true && n['isRead'] != true).length;
    final recent = _notifications.take(5).toList();

    return PopupMenuButton<void>(
      offset: const Offset(0, 50),
      elevation: 6,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      tooltip: unreadCount > 0 ? "$unreadCount pending actions/notifications" : "Notifications",
      onOpened: _fetch,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: Icon(
              unreadCount > 0 ? Icons.notifications_active_rounded : Icons.notifications_none_rounded,
              color: unreadCount > 0 ? (widget.color != null ? const Color(0xFFFBBF24) : const Color(0xFF1E3A8A)) : iconColor,
              size: 23,
            ),
          ),
          if (unreadCount > 0)
            Positioned(
              right: 2,
              top: 4,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.redAccent,
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.redAccent.withValues(alpha: 0.4),
                      blurRadius: 4,
                      offset: const Offset(0, 1),
                    ),
                  ],
                ),
                constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                child: Text(
                  unreadCount > 9 ? "9+" : "$unreadCount",
                  style: const TextStyle(color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.bold),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
        ],
      ),
      itemBuilder: (context) {
        if (_isLoading && _notifications.isEmpty) {
          return const [
            PopupMenuItem(
              enabled: false,
              child: SizedBox(
                width: 300,
                height: 60,
                child: Center(child: CircularProgressIndicator(strokeWidth: 2, color: Colors.green)),
              ),
            ),
          ];
        }

        return [
          PopupMenuItem(
            enabled: false,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    const Text("Action Alerts", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.green)),
                    if (unreadCount > 0) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                        decoration: BoxDecoration(
                          color: Colors.orange.shade100,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          "$unreadCount pending",
                          style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.orange.shade900),
                        ),
                      ),
                    ],
                  ],
                ),
                InkWell(
                  onTap: () {
                    Navigator.pop(context);
                    context.push('/notifications');
                  },
                  child: const Text("View All", style: TextStyle(fontSize: 12, color: Colors.blue, fontWeight: FontWeight.w600)),
                ),
              ],
            ),
          ),
          const PopupMenuDivider(),
          if (recent.isEmpty)
            const PopupMenuItem(
              enabled: false,
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Center(
                  child: Text("No pending actions", style: TextStyle(color: Colors.grey, fontSize: 13)),
                ),
              ),
            )
          else
            ...recent.map((n) {
              final title = (n['title'] ?? 'Notification').toString();
              final body = (n['body'] ?? '').toString();
              final isUnread = n['is_read'] != true && n['isRead'] != true;
              final action = _getActionDetails(n);

              IconData icon = Icons.notifications_rounded;
              Color color = Colors.green;
              if (n['type']?.toString().toLowerCase().contains('accepted') == true) {
                icon = Icons.two_wheeler_rounded;
                color = Colors.blue;
              } else if (n['type']?.toString().toLowerCase().contains('placed') == true) {
                icon = Icons.shopping_bag_outlined;
                color = Colors.orange;
              }

              return PopupMenuItem(
                onTap: () => _handleActionTap(n),
                child: Container(
                  width: 310,
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CircleAvatar(
                        radius: 14,
                        backgroundColor: color.withValues(alpha: 0.15),
                        child: Icon(icon, size: 16, color: color),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    title,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: isUnread ? FontWeight.bold : FontWeight.w600,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (isUnread)
                                  Container(
                                    width: 7,
                                    height: 7,
                                    decoration: const BoxDecoration(color: Colors.orange, shape: BoxShape.circle),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              body,
                              style: const TextStyle(fontSize: 11, color: Colors.grey),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: Colors.green.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: Colors.green.withValues(alpha: 0.3)),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    action['label']!,
                                    style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: Colors.green.shade800),
                                  ),
                                  const SizedBox(width: 4),
                                  Icon(Icons.arrow_forward_rounded, size: 11, color: Colors.green.shade800),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
        ];
      },
    );
  }
}
