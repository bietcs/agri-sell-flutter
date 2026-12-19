import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import 'package:agri_sell/controllers/cart/cart_controller.dart';
import 'package:agri_sell/controllers/user_role_controller.dart';
import 'package:agri_sell/controllers/wishlist/wishlist_controller.dart';
import 'package:agri_sell/services/api/notification_api_service.dart';
import 'package:agri_sell/services/api/order_api_service.dart';
import 'package:agri_sell/theme/app_theme.dart';
import 'package:agri_sell/views/widgets/dashboard_widgets.dart';

class BuyerDashboardView extends StatefulWidget {
  const BuyerDashboardView({super.key});

  @override
  State<BuyerDashboardView> createState() => _BuyerDashboardViewState();
}

class _BuyerDashboardViewState extends State<BuyerDashboardView> {
  final OrderApiService _orderApi = OrderApiService();
  final NotificationApiService _notifApi = NotificationApiService();

  bool _isLoading = true;
  String? _errorMessage;
  List<Map<String, dynamic>> _orders = [];
  List<Map<String, dynamic>> _notifications = [];

  @override
  void initState() {
    super.initState();
    _loadBuyerActivity();
  }

  Future<void> _loadBuyerActivity() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final results = await Future.wait([
        _orderApi.getBuyerOrders(),
        _notifApi.getNotifications(),
      ]);

      final orders = List<Map<String, dynamic>>.from(results[0]);
      orders.sort((a, b) => _parseDate(b['created_at'] ?? b['createdAt'])
          .compareTo(_parseDate(a['created_at'] ?? a['createdAt'])));

      if (mounted) {
        setState(() {
          _orders = orders;
          _notifications = List<Map<String, dynamic>>.from(results[1]);
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.toString();
          _isLoading = false;
        });
      }
    }
  }

  DateTime _parseDate(dynamic raw) {
    if (raw is DateTime) return raw;
    if (raw is String) return DateTime.tryParse(raw) ?? DateTime.now();
    return DateTime.now();
  }

  double _orderTotal(Map<String, dynamic> o) {
    final val = o['total_amount'] ?? o['totalAmount'] ?? 0;
    return (val is num) ? val.toDouble() : double.tryParse(val.toString()) ?? 0.0;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDesktop = MediaQuery.of(context).size.width >= 900;
    final roleCtrl = Get.isRegistered<UserRoleController>() ? UserRoleController.to : null;
    final cartCtrl = Get.isRegistered<CartController>() ? Get.find<CartController>() : null;
    final wishlistCtrl = Get.isRegistered<WishlistController>() ? Get.find<WishlistController>() : null;

    final user = roleCtrl?.currentUser.value;
    final buyerName = (user?['full_name'] ?? user?['fullName'] ?? user?['name'] ?? 'Shopper').toString();

    final int totalOrders = _orders.length;
    int deliveredCount = 0;
    int activeCount = 0;
    int cancelledCount = 0;
    double totalSpent = 0.0;

    for (final o in _orders) {
      final s = (o['status'] ?? 'pending').toString().toLowerCase();
      if (s.contains('deliver')) {
        deliveredCount++;
        totalSpent += _orderTotal(o);
      } else if (s.contains('cancel')) {
        cancelledCount++;
      } else {
        activeCount++;
        totalSpent += _orderTotal(o);
      }
    }

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: RefreshIndicator(
        onRefresh: _loadBuyerActivity,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
          padding: EdgeInsets.symmetric(
            horizontal: isDesktop ? 28 : 16,
            vertical: 20,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1180),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  DashboardHeroBanner(
                    roleTag: 'Buyer Dashboard',
                    title: 'Welcome back, $buyerName',
                    subtitle: 'Track your farm-fresh orders, active shipments, spending summary, and account alerts.',
                    icon: Icons.shopping_bag_rounded,
                    gradientColors: const [Color(0xFF0B1120), Color(0xFF1E3A8A), Color(0xFF0284C7)],
                    onRefresh: _loadBuyerActivity,
                    isRefreshing: _isLoading,
                    actions: [
                      ElevatedButton.icon(
                        onPressed: () => context.go('/Shopping'),
                        icon: const Icon(Icons.storefront_rounded, size: 18),
                        label: const Text('Shop Marketplace'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: AppColors.primaryDark,
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => context.go('/myOrder'),
                        icon: const Icon(Icons.receipt_long_rounded, size: 18),
                        label: const Text('All Orders'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: BorderSide(color: Colors.white.withValues(alpha: 0.45)),
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => context.go('/cart'),
                        icon: const Icon(Icons.shopping_cart_outlined, size: 18),
                        label: const Text('My Cart'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: BorderSide(color: Colors.white.withValues(alpha: 0.45)),
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),

                  if (_isLoading)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 60),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (_errorMessage != null)
                    DashboardEmptyCard(
                      icon: Icons.error_outline_rounded,
                      title: 'Could not load buyer activity',
                      message: _errorMessage!,
                      actionLabel: 'Retry',
                      onAction: _loadBuyerActivity,
                    )
                  else ...[
                    // KPI GRID
                    Obx(() {
                      final cartCount = cartCtrl?.cartItems.length ?? 0;
                      final wishCount = wishlistCtrl?.wishlistItems.length ?? 0;
                      return DashboardKpiGrid(
                        items: [
                          DashboardKpiItem(
                            label: 'Total Orders',
                            value: '$totalOrders',
                            subtitle: '$deliveredCount delivered',
                            icon: Icons.receipt_long_rounded,
                            color: AppColors.accent,
                            onTap: () => context.go('/myOrder'),
                          ),
                          DashboardKpiItem(
                            label: 'Total Spent',
                            value: '₹${totalSpent.toStringAsFixed(0)}',
                            subtitle: 'Across ${totalOrders - cancelledCount} active/completed orders',
                            icon: Icons.account_balance_wallet_rounded,
                            color: AppColors.success,
                            onTap: () => context.go('/myOrder'),
                          ),
                          DashboardKpiItem(
                            label: 'Active Shipments',
                            value: '$activeCount',
                            subtitle: activeCount > 0 ? 'In progress now' : 'All deliveries completed',
                            icon: Icons.local_shipping_rounded,
                            color: Colors.orange,
                            onTap: () => context.go('/myOrder'),
                          ),
                          DashboardKpiItem(
                            label: 'Cart & Saved',
                            value: '$cartCount / $wishCount',
                            subtitle: '$cartCount in cart • $wishCount wishlisted',
                            icon: Icons.favorite_rounded,
                            color: Colors.pinkAccent,
                            onTap: () => context.go('/wishlist'),
                          ),
                        ],
                      );
                    }),

                    const SizedBox(height: 28),

                    // ORDER STATUS SUMMARY
                    if (_orders.isNotEmpty) ...[
                      _buildOrderBreakdownCard(theme, totalOrders, activeCount, deliveredCount, cancelledCount),
                      const SizedBox(height: 28),
                    ],

                    // RESPONSIVE TWO-COLUMN ACTIVITY: RECENT ORDERS + NOTIFICATIONS
                    if (isDesktop)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: 3, child: _buildRecentOrdersSection(theme)),
                          const SizedBox(width: 24),
                          Expanded(flex: 2, child: _buildNotificationsSection(theme)),
                        ],
                      )
                    else ...[
                      _buildRecentOrdersSection(theme),
                      const SizedBox(height: 28),
                      _buildNotificationsSection(theme),
                    ],
                  ],

                  const SizedBox(height: 40),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildOrderBreakdownCard(ThemeData theme, int total, int active, int delivered, int cancelled) {
    double pct(int count) => total == 0 ? 0.0 : count / total;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: theme.dividerColor.withValues(alpha: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const DashboardSectionHeader(
            title: 'Order Lifecycle Overview',
            subtitle: 'Breakdown of all your marketplace purchases',
            icon: Icons.analytics_rounded,
            iconColor: AppColors.accent,
          ),
          const SizedBox(height: 18),
          _buildProgressRow('Active / In Transit', active, total, pct(active), Colors.orange),
          const SizedBox(height: 12),
          _buildProgressRow('Delivered Successfully', delivered, total, pct(delivered), AppColors.success),
          const SizedBox(height: 12),
          _buildProgressRow('Cancelled', cancelled, total, pct(cancelled), AppColors.error),
        ],
      ),
    );
  }

  Widget _buildProgressRow(String label, int count, int total, double value, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            Text('$count / $total', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: color)),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: value,
            minHeight: 7,
            backgroundColor: color.withValues(alpha: 0.12),
            color: color,
          ),
        ),
      ],
    );
  }

  Widget _buildRecentOrdersSection(ThemeData theme) {
    final recentOrders = _orders.take(6).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DashboardSectionHeader(
          title: 'Recent Orders & Shipments',
          subtitle: 'Tap any order to inspect live tracking & PIN',
          icon: Icons.local_shipping_outlined,
          iconColor: AppColors.primary,
          actionLabel: 'View All',
          onAction: () => context.go('/myOrder'),
        ),
        const SizedBox(height: 14),
        if (recentOrders.isEmpty)
          DashboardEmptyCard(
            icon: Icons.shopping_basket_outlined,
            title: 'No orders placed yet',
            message: 'Explore fresh farm produce from verified local sellers.',
            actionLabel: 'Start Shopping',
            onAction: () => context.go('/Shopping'),
          )
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: recentOrders.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final order = recentOrders[index];
              final orderId = (order['id'] ?? order['orderId'] ?? '').toString();
              final shortId = orderId.length > 8 ? orderId.substring(0, 8).toUpperCase() : orderId.toUpperCase();
              final status = (order['status'] ?? 'Pending').toString();
              final date = _parseDate(order['created_at'] ?? order['createdAt']);
              final formattedDate = DateFormat('dd MMM yyyy, hh:mm a').format(date);
              final items = order['items'] is List ? (order['items'] as List) : [];
              final total = _orderTotal(order);
              final otp = order['delivery_otp'] ?? order['deliveryOtp'];

              return Material(
                color: theme.cardColor,
                borderRadius: BorderRadius.circular(16),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => context.push('/shipmentDetails', extra: {
                    'orderId': orderId,
                    ...order,
                  }),
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: theme.dividerColor.withValues(alpha: 0.6)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Order #$shortId',
                              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5),
                            ),
                            DashboardStatusChip(status: status),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '$formattedDate • ${items.length} item${items.length == 1 ? '' : 's'}',
                          style: TextStyle(fontSize: 12, color: theme.textTheme.bodySmall?.color),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              '₹${total.toStringAsFixed(2)}',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w900,
                                color: AppColors.success,
                              ),
                            ),
                            if (otp != null && otp.toString().isNotEmpty && !status.toLowerCase().contains('deliver'))
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: AppColors.primary.withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  'PIN: $otp',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.primary,
                                  ),
                                ),
                              )
                            else
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    'Track',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: theme.colorScheme.primary,
                                    ),
                                  ),
                                  const SizedBox(width: 2),
                                  Icon(Icons.chevron_right_rounded, size: 16, color: theme.colorScheme.primary),
                                ],
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
      ],
    );
  }

  Widget _buildNotificationsSection(ThemeData theme) {
    final recentNotifs = _notifications.take(8).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DashboardSectionHeader(
          title: 'Recent Activity Feed',
          subtitle: 'Order updates and alerts',
          icon: Icons.notifications_active_outlined,
          iconColor: Colors.orange,
          actionLabel: 'All Alerts',
          onAction: () => context.push('/notifications'),
        ),
        const SizedBox(height: 14),
        if (recentNotifs.isEmpty)
          const DashboardEmptyCard(
            icon: Icons.notifications_none_rounded,
            title: 'No recent activity',
            message: 'Order confirmations and delivery alerts will appear here.',
          )
        else
          Container(
            decoration: BoxDecoration(
              color: theme.cardColor,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: theme.dividerColor.withValues(alpha: 0.6)),
            ),
            child: ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: recentNotifs.length,
              separatorBuilder: (_, _) => Divider(height: 1, color: theme.dividerColor.withValues(alpha: 0.4)),
              itemBuilder: (context, index) {
                final n = recentNotifs[index];
                final title = (n['title'] ?? 'Update').toString();
                final body = (n['body'] ?? '').toString();
                final isRead = n['is_read'] == true || n['isRead'] == true;
                final date = _parseDate(n['created_at'] ?? n['createdAt']);

                return Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: (isRead ? Colors.grey : AppColors.accent).withValues(alpha: 0.12),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.notifications_rounded,
                          size: 16,
                          color: isRead ? Colors.grey : AppColors.accent,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: isRead ? FontWeight.w600 : FontWeight.w800,
                              ),
                            ),
                            if (body.isNotEmpty) ...[
                              const SizedBox(height: 3),
                              Text(
                                body,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: theme.textTheme.bodySmall?.color,
                                ),
                              ),
                            ],
                            const SizedBox(height: 4),
                            Text(
                              DateFormat('dd MMM, hh:mm a').format(date),
                              style: TextStyle(
                                fontSize: 10.5,
                                color: theme.textTheme.bodySmall?.color?.withValues(alpha: 0.7),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}
