import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import 'package:agri_sell/models/product.dart';
import 'package:agri_sell/services/api/notification_api_service.dart';
import 'package:agri_sell/services/api/seller_api_service.dart';
import 'package:agri_sell/theme/app_theme.dart';
import 'package:agri_sell/views/widgets/dashboard_widgets.dart';

class SellerDashboardView extends StatefulWidget {
  const SellerDashboardView({super.key});

  @override
  State<SellerDashboardView> createState() => _SellerDashboardViewState();
}

class _SellerDashboardViewState extends State<SellerDashboardView> {
  final SellerApiService _sellerApi = SellerApiService();
  final NotificationApiService _notifApi = NotificationApiService();

  bool _isLoading = true;
  String? _errorMessage;
  Map<String, dynamic>? _profile;
  List<ProductModel> _products = [];
  List<Map<String, dynamic>> _orders = [];
  List<Map<String, dynamic>> _notifications = [];

  @override
  void initState() {
    super.initState();
    _loadSellerActivity();
  }

  Future<void> _loadSellerActivity() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final results = await Future.wait([
        _sellerApi.getSellerProfile(),
        _sellerApi.getSellerProducts(),
        _sellerApi.getSellerOrders(),
        _notifApi.getNotifications(),
      ]);

      final orders = List<Map<String, dynamic>>.from(results[2] as List);
      orders.sort((a, b) => _parseDate(b['created_at'] ?? b['createdAt'])
          .compareTo(_parseDate(a['created_at'] ?? a['createdAt'])));

      if (mounted) {
        setState(() {
          _profile = results[0] as Map<String, dynamic>?;
          _products = List<ProductModel>.from(results[1] as List);
          _orders = orders;
          _notifications = List<Map<String, dynamic>>.from(results[3] as List);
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

  double _sellerOrderAmount(Map<String, dynamic> order) {
    final items = order['items'] is List ? (order['items'] as List) : [];
    if (items.isNotEmpty) {
      double sum = 0;
      for (final item in items) {
        if (item is Map) {
          final price = ((item['price'] ?? 0) as num).toDouble();
          final qty = ((item['quantity'] ?? 1) as num).toInt();
          sum += price * qty;
        }
      }
      if (sum > 0) return sum;
    }
    final raw = order['total_amount'] ?? order['totalAmount'] ?? 0;
    return (raw is num) ? raw.toDouble() : double.tryParse(raw.toString()) ?? 0.0;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDesktop = MediaQuery.of(context).size.width >= 900;

    final businessName = (_profile?['business_name'] ?? 'My Agri Store').toString();
    final categories = (_profile?['category'] as List?)?.join(', ') ?? 'Agricultural Produce';

    double totalRevenue = 0;
    int pendingActionCount = 0;
    int deliveredCount = 0;
    int inTransitCount = 0;

    for (final order in _orders) {
      final s = (order['status'] ?? 'pending').toString().toLowerCase();
      if (s.contains('cancel')) continue;

      totalRevenue += _sellerOrderAmount(order);
      if (s.contains('deliver')) {
        deliveredCount++;
      } else if (s.contains('out')) {
        inTransitCount++;
      } else {
        pendingActionCount++;
      }
    }

    final lowStockProducts = _products.where((p) => p.stock <= 10).toList()
      ..sort((a, b) => a.stock.compareTo(b.stock));

    double avgRating = 0;
    int totalReviews = 0;
    if (_products.isNotEmpty) {
      double weightedSum = 0;
      for (final p in _products) {
        totalReviews += p.reviewCount;
        weightedSum += p.rating * (p.reviewCount > 0 ? p.reviewCount : 1);
      }
      final denom = totalReviews > 0 ? totalReviews : _products.length;
      avgRating = weightedSum / denom;
    }

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: RefreshIndicator(
        onRefresh: _loadSellerActivity,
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
                    roleTag: 'Seller Hub • $categories',
                    title: businessName,
                    subtitle: 'Monitor your store revenue, packaging queue, inventory stock, and customer orders.',
                    icon: Icons.storefront_rounded,
                    gradientColors: const [Color(0xFF064E3B), Color(0xFF047857), Color(0xFF16A34A)],
                    onRefresh: _loadSellerActivity,
                    isRefreshing: _isLoading,
                    actions: [
                      ElevatedButton.icon(
                        onPressed: () => context.push('/addProduct'),
                        icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
                        label: const Text('Add Product'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: const Color(0xFF064E3B),
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => context.push('/sellerOrders'),
                        icon: const Icon(Icons.inventory_rounded, size: 18),
                        label: Text('Pack & Handover ($pendingActionCount)'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: BorderSide(color: Colors.white.withValues(alpha: 0.45)),
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => context.push('/sellerProducts'),
                        icon: const Icon(Icons.inventory_2_outlined, size: 18),
                        label: Text('My Products (${_products.length})'),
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
                      title: 'Could not load seller activity',
                      message: _errorMessage!,
                      actionLabel: 'Retry',
                      onAction: _loadSellerActivity,
                    )
                  else ...[
                    DashboardKpiGrid(
                      items: [
                        DashboardKpiItem(
                          label: 'Store Revenue',
                          value: '₹${totalRevenue.toStringAsFixed(0)}',
                          subtitle: '$deliveredCount delivered • ${_orders.length} total orders',
                          icon: Icons.currency_rupee_rounded,
                          color: AppColors.success,
                          onTap: () => context.push('/sellerOrders'),
                        ),
                        DashboardKpiItem(
                          label: 'Pending Packaging',
                          value: '$pendingActionCount',
                          subtitle: '$inTransitCount out for delivery',
                          icon: Icons.local_mall_rounded,
                          color: Colors.orange,
                          onTap: () => context.push('/sellerOrders'),
                        ),
                        DashboardKpiItem(
                          label: 'Catalog Products',
                          value: '${_products.length}',
                          subtitle: lowStockProducts.isNotEmpty
                              ? '${lowStockProducts.length} low-stock alert${lowStockProducts.length == 1 ? '' : 's'}'
                              : 'All stock levels healthy',
                          icon: Icons.inventory_2_rounded,
                          color: AppColors.accent,
                          onTap: () => context.push('/sellerProducts'),
                        ),
                        DashboardKpiItem(
                          label: 'Store Rating',
                          value: avgRating > 0 ? avgRating.toStringAsFixed(1) : 'New',
                          subtitle: '$totalReviews customer review${totalReviews == 1 ? '' : 's'}',
                          icon: Icons.star_rounded,
                          color: Colors.amber.shade700,
                          onTap: () => context.push('/sellerProducts'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 28),

                    // LOW STOCK ALERTS (if any)
                    if (lowStockProducts.isNotEmpty) ...[
                      _buildLowStockSection(theme, lowStockProducts),
                      const SizedBox(height: 28),
                    ],

                    // RESPONSIVE TWO-COLUMN: ORDERS QUEUE + ACTIVITY NOTIFICATIONS
                    if (isDesktop)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: 3, child: _buildRecentOrdersSection(theme)),
                          const SizedBox(width: 24),
                          Expanded(flex: 2, child: _buildSellerNotificationsSection(theme)),
                        ],
                      )
                    else ...[
                      _buildRecentOrdersSection(theme),
                      const SizedBox(height: 28),
                      _buildSellerNotificationsSection(theme),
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

  Widget _buildLowStockSection(ThemeData theme, List<ProductModel> lowStock) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.orange.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.orange.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DashboardSectionHeader(
            title: 'Inventory Stock Alerts',
            subtitle: 'Products with 10 or fewer units remaining',
            icon: Icons.warning_amber_rounded,
            iconColor: Colors.orange.shade700,
            actionLabel: 'Manage Stock',
            onAction: () => context.push('/sellerProducts'),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: lowStock.take(6).map((p) {
              return InkWell(
                onTap: () => context.push('/addProduct', extra: {
                  'id': p.id,
                  'name': p.name,
                  'description': p.description,
                  'price': p.price,
                  'originalPrice': p.originalPrice,
                  'imageUrl': p.imageUrl,
                  'images': p.images,
                  'category': p.category,
                  'unit': p.unit,
                  'minOrder': p.minOrder,
                  'stock': p.stock,
                }),
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: theme.cardColor,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.orange.withValues(alpha: 0.3)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        p.name,
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: (p.stock <= 0 ? Colors.red : Colors.orange).withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          p.stock <= 0 ? 'Out of stock' : '${p.stock} ${p.unit} left',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: p.stock <= 0 ? Colors.red : Colors.orange.shade800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildRecentOrdersSection(ThemeData theme) {
    final recentOrders = _orders.take(7).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DashboardSectionHeader(
          title: 'Recent Store Orders',
          subtitle: 'Manage packaging and delivery partner handovers',
          icon: Icons.receipt_long_rounded,
          iconColor: AppColors.success,
          actionLabel: 'Open Orders',
          onAction: () => context.push('/sellerOrders'),
        ),
        const SizedBox(height: 14),
        if (recentOrders.isEmpty)
          DashboardEmptyCard(
            icon: Icons.store_mall_directory_outlined,
            title: 'No store orders yet',
            message: 'Orders for your listed produce will appear here for packaging and dispatch.',
            actionLabel: 'Add New Product',
            onAction: () => context.push('/addProduct'),
          )
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: recentOrders.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final order = recentOrders[index];
              final orderId = (order['id'] ?? '').toString();
              final shortId = orderId.length > 8 ? orderId.substring(0, 8).toUpperCase() : orderId.toUpperCase();
              final status = (order['status'] ?? 'Pending').toString();
              final date = _parseDate(order['created_at'] ?? order['createdAt']);
              final items = order['items'] is List ? (order['items'] as List) : [];
              final amount = _sellerOrderAmount(order);

              final itemNames = items
                  .whereType<Map>()
                  .map((e) => '${e['name'] ?? 'Item'} ×${e['quantity'] ?? 1}')
                  .take(2)
                  .join(', ');

              return Material(
                color: theme.cardColor,
                borderRadius: BorderRadius.circular(16),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => context.push('/sellerOrders'),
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
                        if (itemNames.isNotEmpty)
                          Text(
                            itemNames + (items.length > 2 ? ' +${items.length - 2} more' : ''),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                          ),
                        const SizedBox(height: 6),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              DateFormat('dd MMM yyyy, hh:mm a').format(date),
                              style: TextStyle(fontSize: 11.5, color: theme.textTheme.bodySmall?.color),
                            ),
                            Text(
                              '₹${amount.toStringAsFixed(2)}',
                              style: const TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w900,
                                color: AppColors.success,
                              ),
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

  Widget _buildSellerNotificationsSection(ThemeData theme) {
    final recentNotifs = _notifications.take(8).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DashboardSectionHeader(
          title: 'Seller Activity Log',
          subtitle: 'Recent order & dispatch notifications',
          icon: Icons.bolt_rounded,
          iconColor: Colors.amber.shade700,
          actionLabel: 'All Alerts',
          onAction: () => context.push('/notifications'),
        ),
        const SizedBox(height: 14),
        if (recentNotifs.isEmpty)
          const DashboardEmptyCard(
            icon: Icons.notifications_none_rounded,
            title: 'No seller alerts yet',
            message: 'New customer orders and pickup notifications will show up here.',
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
                final title = (n['title'] ?? 'Store Alert').toString();
                final body = (n['body'] ?? '').toString();
                final date = _parseDate(n['created_at'] ?? n['createdAt']);

                return Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: AppColors.success.withValues(alpha: 0.12),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.store_rounded, size: 16, color: AppColors.success),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                            if (body.isNotEmpty) ...[
                              const SizedBox(height: 3),
                              Text(
                                body,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 12, color: theme.textTheme.bodySmall?.color),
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
