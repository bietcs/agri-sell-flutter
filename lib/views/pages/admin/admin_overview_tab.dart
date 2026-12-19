import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'package:agri_sell/services/api/admin_api_service.dart';
import 'package:agri_sell/services/api/catalog_api_service.dart';
import 'package:agri_sell/theme/app_theme.dart';
import 'package:agri_sell/views/widgets/dashboard_widgets.dart';

class AdminOverviewTab extends StatefulWidget {
  final ValueChanged<int>? onSelectTab;

  const AdminOverviewTab({super.key, this.onSelectTab});

  @override
  State<AdminOverviewTab> createState() => _AdminOverviewTabState();
}

class _AdminOverviewTabState extends State<AdminOverviewTab>
    with AutomaticKeepAliveClientMixin {
  final AdminApiService _adminApi = AdminApiService();
  final CatalogApiService _catalogApi = CatalogApiService();

  bool _isLoading = true;
  bool _hasLoadedOnce = false;
  String? _errorMessage;

  Map<String, dynamic> _metrics = {};
  List<Map<String, dynamic>> _sellers = [];
  List<Map<String, dynamic>> _partners = [];
  List<Map<String, dynamic>> _orders = [];
  int _categoryCount = 0;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _loadOverview();
  }

  Future<void> _loadOverview() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    int failures = 0;
    Object? lastErr;

    await Future.wait([
      _adminApi.getDashboardMetrics().then((val) {
        if (!mounted) return;
        setState(() {
          _metrics = Map<String, dynamic>.from(val);
          _hasLoadedOnce = true;
        });
      }).catchError((Object e) {
        failures++;
        lastErr = e;
      }),
      _adminApi.listSellers().then((val) {
        if (!mounted) return;
        setState(() {
          _sellers = List<Map<String, dynamic>>.from(val);
          _hasLoadedOnce = true;
        });
      }).catchError((Object e) {
        failures++;
        lastErr = e;
      }),
      _adminApi.listDeliveryPartners().then((val) {
        if (!mounted) return;
        setState(() {
          _partners = List<Map<String, dynamic>>.from(val);
          _hasLoadedOnce = true;
        });
      }).catchError((Object e) {
        failures++;
        lastErr = e;
      }),
      _adminApi.getAllOrders().then((val) {
        if (!mounted) return;
        setState(() {
          _orders = List<Map<String, dynamic>>.from(val);
          _hasLoadedOnce = true;
        });
      }).catchError((Object e) {
        failures++;
        lastErr = e;
      }),
      _catalogApi.getCategories().then((val) {
        if (!mounted) return;
        setState(() {
          _categoryCount = val.length;
          _hasLoadedOnce = true;
        });
      }).catchError((Object e) {
        failures++;
        lastErr = e;
      }),
    ]);

    if (mounted) {
      setState(() {
        _isLoading = false;
        if (failures == 5 && lastErr != null) {
          _errorMessage = lastErr.toString();
        }
      });
    }
  }

  DateTime _parseDate(dynamic raw) {
    if (raw is DateTime) return raw;
    if (raw is String) return DateTime.tryParse(raw) ?? DateTime.now();
    return DateTime.now();
  }

  String _statusOf(Map<String, dynamic> item) {
    final isVerified = item['is_verified'] == true;
    return (item['status'] ?? (isVerified ? 'approved' : 'pending')).toString().toLowerCase();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final theme = Theme.of(context);
    final isDesktop = MediaQuery.of(context).size.width >= 900;

    if (_isLoading && !_hasLoadedOnce) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: DashboardEmptyCard(
            icon: Icons.error_outline_rounded,
            title: 'Failed to load admin metrics',
            message: _errorMessage!,
            actionLabel: 'Retry',
            onAction: _loadOverview,
          ),
        ),
      );
    }

    final int pendingSellers = _sellers.where((s) => _statusOf(s) == 'pending').length;
    final int approvedSellers = _sellers.where((s) => _statusOf(s) == 'approved').length;

    final int pendingPartners = _partners.where((p) => _statusOf(p) == 'pending').length;
    final int approvedPartners = _partners.where((p) => _statusOf(p) == 'approved').length;

    double gmv = 0.0;
    int pendingOrders = 0;
    int packedOrders = 0;
    int transitOrders = 0;
    int deliveredOrders = 0;
    int cancelledOrders = 0;

    for (final o in _orders) {
      final s = (o['status'] ?? 'pending').toString().toLowerCase();
      final totalRaw = o['total_amount'] ?? o['totalAmount'] ?? 0;
      final total = (totalRaw is num) ? totalRaw.toDouble() : double.tryParse(totalRaw.toString()) ?? 0.0;

      if (s.contains('cancel')) {
        cancelledOrders++;
        continue;
      }
      gmv += total;
      if (s.contains('deliver')) {
        deliveredOrders++;
      } else if (s.contains('out') || s.contains('accept') || s.contains('assign')) {
        transitOrders++;
      } else if (s.contains('pack') || s.contains('ready')) {
        packedOrders++;
      } else {
        pendingOrders++;
      }
    }

    final int totalOrders = (_metrics['totalOrders'] as num?)?.toInt() ?? _orders.length;
    final double totalRevenue = (_metrics['totalRevenue'] as num?)?.toDouble() ?? gmv;
    final int totalUsers = (_metrics['totalUsers'] as num?)?.toInt() ?? (_sellers.length + _partners.length);

    // Unified chronological activity timeline across orders + registrations
    final List<Map<String, dynamic>> activityFeed = [];
    for (final o in _orders) {
      final id = (o['id'] ?? '').toString();
      final shortId = id.length > 8 ? id.substring(0, 8).toUpperCase() : id.toUpperCase();
      final totalRaw = o['total_amount'] ?? o['totalAmount'] ?? 0;
      activityFeed.add({
        'type': 'order',
        'title': 'Order #$shortId • ₹$totalRaw',
        'subtitle': 'Status: ${o['status'] ?? 'Pending'}',
        'status': (o['status'] ?? 'Pending').toString(),
        'date': _parseDate(o['created_at'] ?? o['createdAt']),
        'tabIndex': 3,
      });
    }
    for (final s in _sellers) {
      activityFeed.add({
        'type': 'seller',
        'title': 'Seller: ${s['business_name'] ?? 'Store Application'}',
        'subtitle': 'Verification status: ${_statusOf(s).toUpperCase()}',
        'status': _statusOf(s),
        'date': _parseDate(s['updated_at'] ?? s['created_at']),
        'tabIndex': 1,
      });
    }
    for (final p in _partners) {
      activityFeed.add({
        'type': 'partner',
        'title': 'Partner: ${p['full_name'] ?? 'Driver Application'}',
        'subtitle': '${p['vehicle_type'] ?? 'Fleet'} • ${_statusOf(p).toUpperCase()}',
        'status': _statusOf(p),
        'date': _parseDate(p['updated_at'] ?? p['created_at']),
        'tabIndex': 2,
      });
    }
    activityFeed.sort((a, b) => (b['date'] as DateTime).compareTo(a['date'] as DateTime));

    return RefreshIndicator(
      onRefresh: _loadOverview,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
        padding: EdgeInsets.symmetric(horizontal: isDesktop ? 28 : 16, vertical: 20),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1180),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DashboardHeroBanner(
                  roleTag: 'Admin Command Center',
                  title: 'Marketplace Overview & Activity',
                  subtitle:
                      'Live platform metrics across $totalUsers+ accounts, $_categoryCount categories, and $totalOrders total orders.',
                  icon: Icons.admin_panel_settings_rounded,
                  gradientColors: const [Color(0xFF0F172A), Color(0xFF1E293B), Color(0xFF1E3A8A)],
                  onRefresh: _loadOverview,
                  isRefreshing: _isLoading,
                  actions: [
                    ElevatedButton.icon(
                      onPressed: () => widget.onSelectTab?.call(1),
                      icon: const Icon(Icons.store_rounded, size: 17),
                      label: Text('Review Sellers ($pendingSellers)'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: AppColors.primaryDark,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => widget.onSelectTab?.call(2),
                      icon: const Icon(Icons.two_wheeler_rounded, size: 17),
                      label: Text('Review Fleet ($pendingPartners)'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: BorderSide(color: Colors.white.withValues(alpha: 0.45)),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => widget.onSelectTab?.call(4),
                      icon: const Icon(Icons.category_rounded, size: 17),
                      label: Text('Categories ($_categoryCount)'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: BorderSide(color: Colors.white.withValues(alpha: 0.45)),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),

                // KPI GRID
                DashboardKpiGrid(
                  items: [
                    DashboardKpiItem(
                      label: 'Platform GMV',
                      value: '₹${totalRevenue.toStringAsFixed(0)}',
                      subtitle: '$deliveredOrders delivered • ${totalOrders - cancelledOrders} valid orders',
                      icon: Icons.trending_up_rounded,
                      color: AppColors.success,
                      onTap: () => widget.onSelectTab?.call(3),
                    ),
                    DashboardKpiItem(
                      label: 'Total Orders',
                      value: '$totalOrders',
                      subtitle: '$pendingOrders pending • $transitOrders in transit',
                      icon: Icons.receipt_long_rounded,
                      color: AppColors.accent,
                      onTap: () => widget.onSelectTab?.call(3),
                    ),
                    DashboardKpiItem(
                      label: 'Seller Network',
                      value: '$approvedSellers / ${_sellers.length}',
                      subtitle: pendingSellers > 0 ? '$pendingSellers awaiting approval' : 'No pending applications',
                      icon: Icons.storefront_rounded,
                      color: pendingSellers > 0 ? Colors.orange : AppColors.success,
                      onTap: () => widget.onSelectTab?.call(1),
                    ),
                    DashboardKpiItem(
                      label: 'Delivery Fleet',
                      value: '$approvedPartners / ${_partners.length}',
                      subtitle: pendingPartners > 0 ? '$pendingPartners awaiting verification' : 'All applications reviewed',
                      icon: Icons.two_wheeler_rounded,
                      color: pendingPartners > 0 ? Colors.orange : AppColors.info,
                      onTap: () => widget.onSelectTab?.call(2),
                    ),
                  ],
                ),
                const SizedBox(height: 24),

                // PENDING APPROVALS ACTION CARD
                if (pendingSellers > 0 || pendingPartners > 0) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.orange.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.orange.withValues(alpha: 0.3)),
                    ),
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.pending_actions_rounded, color: Colors.orange),
                            const SizedBox(width: 10),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Pending KYC Approvals',
                                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                                ),
                                Text(
                                  '$pendingSellers seller(s) and $pendingPartners delivery partner(s) waiting for verification.',
                                  style: TextStyle(fontSize: 12.5, color: theme.textTheme.bodySmall?.color),
                                ),
                              ],
                            ),
                          ],
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (pendingSellers > 0)
                              ElevatedButton(
                                onPressed: () => widget.onSelectTab?.call(1),
                                style: ElevatedButton.styleFrom(backgroundColor: Colors.orange.shade700),
                                child: Text('Sellers ($pendingSellers)'),
                              ),
                            if (pendingSellers > 0 && pendingPartners > 0) const SizedBox(width: 8),
                            if (pendingPartners > 0)
                              ElevatedButton(
                                onPressed: () => widget.onSelectTab?.call(2),
                                style: ElevatedButton.styleFrom(backgroundColor: AppColors.accent),
                                child: Text('Delivery ($pendingPartners)'),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                ],

                // ORDER PIPELINE + RECENT PLATFORM ACTIVITY
                if (isDesktop)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 2,
                        child: _buildOrderPipelineCard(
                          theme,
                          totalOrders,
                          pendingOrders,
                          packedOrders,
                          transitOrders,
                          deliveredOrders,
                          cancelledOrders,
                        ),
                      ),
                      const SizedBox(width: 24),
                      Expanded(
                        flex: 3,
                        child: _buildActivityFeed(theme, activityFeed),
                      ),
                    ],
                  )
                else ...[
                  _buildOrderPipelineCard(
                    theme,
                    totalOrders,
                    pendingOrders,
                    packedOrders,
                    transitOrders,
                    deliveredOrders,
                    cancelledOrders,
                  ),
                  const SizedBox(height: 24),
                  _buildActivityFeed(theme, activityFeed),
                ],
                const SizedBox(height: 40),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildOrderPipelineCard(
    ThemeData theme,
    int total,
    int pending,
    int packed,
    int transit,
    int delivered,
    int cancelled,
  ) {
    Widget row(String label, int count, Color color) {
      final ratio = total == 0 ? 0.0 : count / total;
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                Text('$count', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: color)),
              ],
            ),
            const SizedBox(height: 5),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: ratio,
                minHeight: 7,
                backgroundColor: color.withValues(alpha: 0.12),
                color: color,
              ),
            ),
          ],
        ),
      );
    }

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
          DashboardSectionHeader(
            title: 'Order Pipeline',
            subtitle: 'Fulfillment stage breakdown',
            icon: Icons.pie_chart_outline_rounded,
            iconColor: AppColors.accent,
            actionLabel: 'Orders',
            onAction: () => widget.onSelectTab?.call(3),
          ),
          const SizedBox(height: 18),
          row('Pending Seller Action', pending, Colors.orange),
          row('Packed & Ready', packed, Colors.teal),
          row('Out / Assigned Transit', transit, AppColors.info),
          row('Delivered', delivered, AppColors.success),
          row('Cancelled', cancelled, AppColors.error),
        ],
      ),
    );
  }

  Widget _buildActivityFeed(ThemeData theme, List<Map<String, dynamic>> feed) {
    final topFeed = feed.take(12).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const DashboardSectionHeader(
          title: 'Recent Platform Activity',
          subtitle: 'Latest orders, seller applications, and fleet signups',
          icon: Icons.timeline_rounded,
          iconColor: AppColors.primary,
        ),
        const SizedBox(height: 14),
        if (topFeed.isEmpty)
          const DashboardEmptyCard(
            icon: Icons.history_rounded,
            title: 'No platform activity yet',
            message: 'New orders and partner applications will appear here in real time.',
          )
        else
          Container(
            decoration: BoxDecoration(
              color: theme.cardColor,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: theme.dividerColor.withValues(alpha: 0.6)),
            ),
            child: ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: topFeed.length,
              separatorBuilder: (_, _) => Divider(height: 1, color: theme.dividerColor.withValues(alpha: 0.4)),
              itemBuilder: (context, index) {
                final item = topFeed[index];
                final type = item['type'] as String;
                final IconData icon = type == 'order'
                    ? Icons.receipt_long_rounded
                    : (type == 'seller' ? Icons.store_rounded : Icons.two_wheeler_rounded);
                final Color color = type == 'order'
                    ? AppColors.accent
                    : (type == 'seller' ? AppColors.success : Colors.orange);

                return InkWell(
                  onTap: () => widget.onSelectTab?.call(item['tabIndex'] as int),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(9),
                          decoration: BoxDecoration(
                            color: color.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(icon, size: 18, color: color),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item['title'] as String,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${item['subtitle']} • ${DateFormat('dd MMM, hh:mm a').format(item['date'] as DateTime)}',
                                style: TextStyle(fontSize: 11.5, color: theme.textTheme.bodySmall?.color),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        DashboardStatusChip(status: item['status'] as String),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}
