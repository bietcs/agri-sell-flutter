import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import 'package:agri_sell/services/api/delivery_api_service.dart';
import 'package:agri_sell/services/api/notification_api_service.dart';
import 'package:agri_sell/theme/app_theme.dart';
import 'package:agri_sell/views/widgets/dashboard_widgets.dart';

class DeliveryDashboardView extends StatefulWidget {
  const DeliveryDashboardView({super.key});

  @override
  State<DeliveryDashboardView> createState() => _DeliveryDashboardViewState();
}

class _DeliveryDashboardViewState extends State<DeliveryDashboardView> {
  final DeliveryApiService _deliveryService = DeliveryApiService();
  final NotificationApiService _notifService = NotificationApiService();

  String _filterType = 'Monthly'; // 'Monthly', 'Yearly', 'All Time'
  String _sortBy = 'Newest'; // 'Newest', 'Oldest'

  bool _isLoading = true;
  String? _errorMessage;
  Map<String, dynamic> _stats = {};
  Map<String, dynamic>? _profile;
  List<Map<String, dynamic>> _allData = [];
  List<Map<String, dynamic>> _activeDeliveries = [];
  List<Map<String, dynamic>> _availableFeed = [];
  List<Map<String, dynamic>> _notifications = [];

  @override
  void initState() {
    super.initState();
    _loadDashboard();
  }

  Future<void> _loadDashboard() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final results = await Future.wait([
        _deliveryService.getDashboardStats(),
        _deliveryService.getDeliveryProfile(),
        _deliveryService.getActiveDeliveries(),
        _deliveryService.getAvailableFeed().catchError((_) => <Map<String, dynamic>>[]),
        _notifService.getNotifications(),
      ]);

      final stats = results[0] as Map<String, dynamic>?;
      final historyList = stats?['history'] as List? ?? [];

      final allData = historyList.map((d) {
        final data = Map<String, dynamic>.from(d as Map);
        final rawDate = data['completed_at'] ?? data['completedAt'];
        return {
          'id': data['id'] ?? '',
          'orderId': data['order_id'] ?? data['orderId'] ?? '',
          'amount': data['amount'] ?? 0.0,
          ...data,
          'date': _parseDate(rawDate),
        };
      }).toList();

      if (mounted) {
        setState(() {
          _stats = stats ?? {};
          _profile = results[1] as Map<String, dynamic>?;
          _activeDeliveries = List<Map<String, dynamic>>.from(results[2] as List);
          _availableFeed = List<Map<String, dynamic>>.from(results[3] as List);
          _notifications = List<Map<String, dynamic>>.from(results[4] as List);
          _allData = allData;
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDesktop = MediaQuery.of(context).size.width >= 900;

    final partnerName = (_profile?['full_name'] ?? 'Delivery Partner').toString();
    final vehicleType = (_profile?['vehicle_type'] ?? _stats['vehicleType'] ?? 'Partner Fleet').toString();
    final vehicleReg = (_profile?['vehicle_registration'] ?? '').toString();

    final sortedHistory = List<Map<String, dynamic>>.from(_allData);
    sortedHistory.sort((a, b) {
      final DateTime d1 = a['date'];
      final DateTime d2 = b['date'];
      return _sortBy == 'Newest' ? d2.compareTo(d1) : d1.compareTo(d2);
    });

    final filteredData = _filterData(sortedHistory);
    final double calculatedTotal = filteredData.fold<double>(
      0.0,
      (sum, item) => sum + ((item['amount'] as num?)?.toDouble() ?? 0.0),
    );
    final double totalEarnings = (_stats['totalEarnings'] as num?)?.toDouble() ?? calculatedTotal;
    final int completedCount = (_stats['deliveriesCompleted'] as num?)?.toInt() ?? _allData.length;
    final double rating = (_stats['rating'] as num?)?.toDouble() ?? (_profile?['rating'] as num?)?.toDouble() ?? 0.0;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: RefreshIndicator(
        onRefresh: _loadDashboard,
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
                    roleTag: 'Delivery Partner • $vehicleType${vehicleReg.isNotEmpty ? ' ($vehicleReg)' : ''}',
                    title: 'Fleet Hub — $partnerName',
                    subtitle: 'Manage active deliveries, inspect available pickup jobs, and track your earnings.',
                    icon: Icons.two_wheeler_rounded,
                    gradientColors: const [Color(0xFF172554), Color(0xFF1E3A8A), Color(0xFF0369A1)],
                    onRefresh: _loadDashboard,
                    isRefreshing: _isLoading,
                    actions: [
                      ElevatedButton.icon(
                        onPressed: () => context.go('/deliveryFeed'),
                        icon: const Icon(Icons.explore_rounded, size: 18),
                        label: Text('Available Feed (${_availableFeed.length})'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: AppColors.primaryDark,
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => context.go('/activeDeliveries'),
                        icon: const Icon(Icons.local_shipping_rounded, size: 18),
                        label: Text('Active Jobs (${_activeDeliveries.length})'),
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
                      title: 'Could not load delivery activity',
                      message: _errorMessage!,
                      actionLabel: 'Retry',
                      onAction: _loadDashboard,
                    )
                  else ...[
                    DashboardKpiGrid(
                      items: [
                        DashboardKpiItem(
                          label: 'Total Earnings',
                          value: '₹${totalEarnings.toStringAsFixed(0)}',
                          subtitle: '$completedCount completed deliver${completedCount == 1 ? 'y' : 'ies'}',
                          icon: Icons.account_balance_wallet_rounded,
                          color: AppColors.success,
                        ),
                        DashboardKpiItem(
                          label: 'Active Deliveries',
                          value: '${_activeDeliveries.length}',
                          subtitle: _activeDeliveries.isNotEmpty ? 'Tap to manage route & OTP' : 'No jobs in progress',
                          icon: Icons.local_shipping_rounded,
                          color: Colors.orange,
                          onTap: () => context.go('/activeDeliveries'),
                        ),
                        DashboardKpiItem(
                          label: 'Available Jobs',
                          value: '${_availableFeed.length}',
                          subtitle: 'Ready for pickup now',
                          icon: Icons.two_wheeler_rounded,
                          color: AppColors.accent,
                          onTap: () => context.go('/deliveryFeed'),
                        ),
                        DashboardKpiItem(
                          label: 'Partner Rating',
                          value: rating > 0 ? rating.toStringAsFixed(1) : '5.0',
                          subtitle: '$vehicleType • Verified',
                          icon: Icons.star_rounded,
                          color: Colors.amber.shade700,
                        ),
                      ],
                    ),
                    const SizedBox(height: 28),

                    // ACTIVE DELIVERIES SNAPSHOT
                    _buildActiveDeliveriesSection(theme),
                    const SizedBox(height: 28),

                    // EARNINGS CHART SECTION
                    _buildEarningsChartCard(theme, filteredData),
                    const SizedBox(height: 28),

                    // COMPLETED HISTORY + ACTIVITY ALERTS
                    if (isDesktop)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: 3, child: _buildCompletedHistorySection(theme, sortedHistory)),
                          const SizedBox(width: 24),
                          Expanded(flex: 2, child: _buildNotificationsSection(theme)),
                        ],
                      )
                    else ...[
                      _buildCompletedHistorySection(theme, sortedHistory),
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

  List<Map<String, dynamic>> _filterData(List<Map<String, dynamic>> data) {
    final now = DateTime.now();
    if (_filterType == 'Monthly') {
      return data
          .where((d) => (d['date'] as DateTime).month == now.month && (d['date'] as DateTime).year == now.year)
          .toList();
    } else if (_filterType == 'Yearly') {
      return data.where((d) => (d['date'] as DateTime).year == now.year).toList();
    }
    return data;
  }

  Widget _buildActiveDeliveriesSection(ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DashboardSectionHeader(
          title: 'Active Assigned Deliveries',
          subtitle: 'Pickups and drop-offs currently assigned to you',
          icon: Icons.route_rounded,
          iconColor: Colors.orange,
          actionLabel: 'Manage All',
          onAction: () => context.go('/activeDeliveries'),
        ),
        const SizedBox(height: 14),
        if (_activeDeliveries.isEmpty)
          DashboardEmptyCard(
            icon: Icons.two_wheeler_outlined,
            title: 'No active deliveries right now',
            message: 'Browse the delivery feed to accept nearby orders and start earning.',
            actionLabel: 'Open Delivery Feed',
            onAction: () => context.go('/deliveryFeed'),
          )
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _activeDeliveries.take(4).length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final order = _activeDeliveries[index];
              final id = (order['id'] ?? '').toString();
              final shortId = id.length > 8 ? id.substring(0, 8).toUpperCase() : id.toUpperCase();
              final status = (order['status'] ?? 'Assigned').toString();
              final addr = order['shippingAddress'] ?? order['shipping_address'];
              String city = 'Customer Drop-off';
              if (addr is Map) {
                city = [addr['city'], addr['state']]
                    .where((e) => e != null && e.toString().trim().isNotEmpty)
                    .join(', ');
                if (city.isEmpty) city = 'Customer Drop-off';
              }
              final dist = (order['distanceKm'] ?? order['distance_km'] ?? 5.0) as num;

              return Material(
                color: theme.cardColor,
                borderRadius: BorderRadius.circular(16),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => context.go('/activeDeliveries'),
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.orange.withValues(alpha: 0.35)),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.orange.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(Icons.local_shipping_rounded, color: Colors.orange, size: 22),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Order #$shortId', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5)),
                              const SizedBox(height: 3),
                              Text(
                                '$city • ~${dist.toStringAsFixed(1)} km',
                                style: TextStyle(fontSize: 12.5, color: theme.textTheme.bodySmall?.color),
                              ),
                            ],
                          ),
                        ),
                        DashboardStatusChip(status: status),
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

  Widget _buildEarningsChartCard(ThemeData theme, List<Map<String, dynamic>> data) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: theme.dividerColor.withValues(alpha: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Expanded(
                child: DashboardSectionHeader(
                  title: 'Earnings Analytics',
                  subtitle: 'Payout breakdown across completed trips',
                  icon: Icons.bar_chart_rounded,
                  iconColor: AppColors.accent,
                ),
              ),
              const SizedBox(width: 8),
              Wrap(
                spacing: 6,
                children: ['Monthly', 'Yearly', 'All Time'].map((type) {
                  final isSelected = _filterType == type;
                  return ChoiceChip(
                    label: Text(type),
                    selected: isSelected,
                    onSelected: (_) => setState(() => _filterType = type),
                    selectedColor: AppColors.accent,
                    labelStyle: TextStyle(
                      color: isSelected ? Colors.white : theme.textTheme.bodyMedium?.color,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
          const SizedBox(height: 20),
          if (data.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 40),
              child: Center(
                child: Text(
                  'No completed delivery payouts for this period',
                  style: TextStyle(color: theme.textTheme.bodySmall?.color),
                ),
              ),
            )
          else
            SizedBox(
              height: 220,
              child: BarChart(
                BarChartData(
                  alignment: BarChartAlignment.spaceAround,
                  maxY: data.fold(
                        0.0,
                        (max, e) => (e['amount'] as num) > max ? (e['amount'] as num).toDouble() : max,
                      ) +
                      20,
                  barTouchData: BarTouchData(enabled: true),
                  titlesData: FlTitlesData(
                    show: true,
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        getTitlesWidget: (val, meta) {
                          if (val.toInt() >= data.length || val < 0) return const SizedBox.shrink();
                          final date = data[val.toInt()]['date'] as DateTime;
                          final text = _filterType == 'Monthly'
                              ? date.day.toString()
                              : (_filterType == 'Yearly'
                                  ? DateFormat('MMM').format(date)
                                  : DateFormat('MM/dd').format(date));
                          return Padding(
                            padding: const EdgeInsets.only(top: 8.0),
                            child: Text(
                              text,
                              style: const TextStyle(fontSize: 10, color: Colors.grey, fontWeight: FontWeight.bold),
                            ),
                          );
                        },
                      ),
                    ),
                    leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  ),
                  gridData: const FlGridData(show: false),
                  borderData: FlBorderData(show: false),
                  barGroups: data.asMap().entries.map((entry) {
                    return BarChartGroupData(
                      x: entry.key,
                      barRods: [
                        BarChartRodData(
                          toY: (entry.value['amount'] as num).toDouble(),
                          color: AppColors.accent,
                          width: 14,
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
                        ),
                      ],
                    );
                  }).toList(),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildCompletedHistorySection(ThemeData theme, List<Map<String, dynamic>> data) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Expanded(
              child: DashboardSectionHeader(
                title: 'Completed Trips History',
                subtitle: 'Verified payouts per order',
                icon: Icons.history_rounded,
                iconColor: AppColors.success,
              ),
            ),
            DropdownButton<String>(
              value: _sortBy,
              underline: const SizedBox(),
              items: ['Newest', 'Oldest']
                  .map((s) => DropdownMenuItem(value: s, child: Text(s, style: const TextStyle(fontSize: 12.5))))
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _sortBy = v);
              },
            ),
          ],
        ),
        const SizedBox(height: 14),
        if (data.isEmpty)
          const DashboardEmptyCard(
            icon: Icons.receipt_outlined,
            title: 'No completed deliveries yet',
            message: 'Completed trips and earnings will appear here after OTP verification.',
          )
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: data.take(10).length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final item = data[index];
              final DateTime date = item['date'];
              final orderId = item['orderId']?.toString() ?? 'ORDER';
              final shortId = orderId.length > 8 ? orderId.substring(orderId.length - 8).toUpperCase() : orderId.toUpperCase();

              return Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: theme.cardColor,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: theme.dividerColor.withValues(alpha: 0.6)),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.success.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.check_circle_rounded, color: AppColors.success, size: 22),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Order #$shortId', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                          const SizedBox(height: 4),
                          Text(
                            DateFormat('MMM dd, yyyy • hh:mm a').format(date),
                            style: TextStyle(color: theme.textTheme.bodySmall?.color, fontSize: 11.5),
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          '₹${(item['amount'] as num).toStringAsFixed(2)}',
                          style: const TextStyle(fontWeight: FontWeight.w900, color: AppColors.success, fontSize: 15),
                        ),
                        Text(
                          'Earned',
                          style: TextStyle(fontSize: 10.5, color: theme.textTheme.bodySmall?.color),
                        ),
                      ],
                    ),
                  ],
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
          title: 'Fleet Activity Alerts',
          subtitle: 'Dispatch & order updates',
          icon: Icons.notifications_active_outlined,
          iconColor: AppColors.accent,
          actionLabel: 'All Alerts',
          onAction: () => context.push('/notifications'),
        ),
        const SizedBox(height: 14),
        if (recentNotifs.isEmpty)
          const DashboardEmptyCard(
            icon: Icons.notifications_none_rounded,
            title: 'No alerts yet',
            message: 'New delivery assignments and package ready alerts appear here.',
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
                final title = (n['title'] ?? 'Delivery Alert').toString();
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
                          color: Colors.orange.withValues(alpha: 0.12),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.two_wheeler_rounded, size: 16, color: Colors.orange),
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
