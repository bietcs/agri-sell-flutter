import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../services/api/admin_api_service.dart';

class AdminOrdersTab extends StatefulWidget {
  const AdminOrdersTab({super.key});

  @override
  State<AdminOrdersTab> createState() => _AdminOrdersTabState();
}

class _AdminOrdersTabState extends State<AdminOrdersTab> {
  final AdminApiService _adminService = AdminApiService();
  String _searchQuery = "";
  int _sortColumnIndex = 1; // Default to Date
  bool _isAscending = false; // Default to Newest First
  final ScrollController _horizontalScrollController = ScrollController();
  final ScrollController _verticalScrollController = ScrollController();

  bool _isLoading = true;
  String? _errorMessage;
  List<Map<String, dynamic>> _rawOrders = [];
  Map<String, String> _partnerMap = {};

  @override
  void initState() {
    super.initState();
    _loadOrdersAndPartners();
  }

  Future<void> _loadOrdersAndPartners() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final results = await Future.wait([
        _adminService.getAllOrders(),
        _adminService.listDeliveryPartners(),
      ]);

      final orders = results[0];
      final partners = results[1];

      Map<String, String> pMap = {};
      for (var p in partners) {
        final id = p['user_id']?.toString() ?? p['id']?.toString() ?? '';
        final name = p['full_name']?.toString() ?? id;
        if (id.isNotEmpty) {
          pMap[id] = name;
        }
      }

      if (mounted) {
        setState(() {
          _rawOrders = orders;
          _partnerMap = pMap;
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

  @override
  void dispose() {
    _horizontalScrollController.dispose();
    _verticalScrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_errorMessage != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text("Error: $_errorMessage", style: TextStyle(color: Colors.red.shade700)),
            const SizedBox(height: 12),
            ElevatedButton(onPressed: _loadOrdersAndPartners, child: const Text("Retry")),
          ],
        ),
      );
    }

    // 1. Map to structured data
    List<Map<String, dynamic>> orders = _rawOrders.map((data) {
      final id = data['id']?.toString() ?? '';
      DateTime date = DateTime.now();
      final rawDate = data['created_at'] ?? data['createdAt'];
      if (rawDate != null) {
        if (rawDate is DateTime) {
          date = rawDate;
        } else if (rawDate is String) {
          date = DateTime.tryParse(rawDate) ?? DateTime.now();
        }
      }

      final partnerId = data['delivery_partner_id'] ?? data['deliveryPartnerId'];
      final assignedTo = partnerId != null && partnerId.toString().isNotEmpty
          ? (_partnerMap[partnerId.toString()] ?? partnerId.toString())
          : 'Unassigned';

      final total = data['total_amount'] ?? data['totalAmount'] ?? '0';

      return {
        'id': id,
        'shortId': id.length > 8 ? id.substring(0, 8).toUpperCase() : id.toUpperCase(),
        'buyerName': data['buyer_name'] ?? data['buyerName'] ?? 'Unknown',
        'amount': double.tryParse(total.toString()) ?? 0.0,
        'payment': data['payment_method'] ?? data['paymentMethod'] ?? 'Unknown',
        'status': data['status']?.toString() ?? 'Pending',
        'date': date,
        'assignedTo': assignedTo,
      };
    }).toList();

    // 2. Apply Search Filter
    if (_searchQuery.isNotEmpty) {
      orders = orders.where((o) {
        final combinedString = "${o['shortId']} ${o['buyerName']} ${o['assignedTo']}".toLowerCase();
        return combinedString.contains(_searchQuery);
      }).toList();
    }

    // 3. Apply Sorting
    orders.sort((a, b) {
      int result;
      switch (_sortColumnIndex) {
        case 0:
          result = a['shortId'].compareTo(b['shortId']);
          break;
        case 1:
          result = a['date'].compareTo(b['date']);
          break;
        case 2:
          result = a['buyerName'].toString().toLowerCase().compareTo(b['buyerName'].toString().toLowerCase());
          break;
        case 3:
          result = a['amount'].compareTo(b['amount']);
          break;
        case 4:
          result = a['payment'].toString().toLowerCase().compareTo(b['payment'].toString().toLowerCase());
          break;
        case 5:
          result = a['assignedTo'].toString().toLowerCase().compareTo(b['assignedTo'].toString().toLowerCase());
          break;
        case 6:
          result = a['status'].toString().toLowerCase().compareTo(b['status'].toString().toLowerCase());
          break;
        default:
          result = 0;
      }
      return _isAscending ? result : -result;
    });

    return RefreshIndicator(
      onRefresh: _loadOrdersAndPartners,
      child: Column(
        children: [
          // Top Search Bar
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: TextField(
              decoration: InputDecoration(
                hintText: "Search by Order ID, Buyer, or Partner...",
                prefixIcon: const Icon(Icons.search),
                filled: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
              onChanged: (val) {
                setState(() {
                  _searchQuery = val.toLowerCase();
                });
              },
            ),
          ),
          Expanded(
            child: orders.isEmpty
                ? const Center(child: Text("No orders match your search criteria."))
                : Scrollbar(
                    thumbVisibility: true,
                    controller: _verticalScrollController,
                    child: SingleChildScrollView(
                      controller: _verticalScrollController,
                      scrollDirection: Axis.vertical,
                      physics: const AlwaysScrollableScrollPhysics(),
                      child: Scrollbar(
                        thumbVisibility: true,
                        controller: _horizontalScrollController,
                        child: SingleChildScrollView(
                          controller: _horizontalScrollController,
                          scrollDirection: Axis.horizontal,
                          child: DataTable(
                            headingRowColor: WidgetStateProperty.all(Colors.blue.withOpacity(0.1)),
                            sortColumnIndex: _sortColumnIndex,
                            sortAscending: _isAscending,
                            columns: [
                              DataColumn(
                                label: const Text('Order ID', style: TextStyle(fontWeight: FontWeight.bold)),
                                onSort: _onSort,
                              ),
                              DataColumn(
                                label: const Text('Date', style: TextStyle(fontWeight: FontWeight.bold)),
                                onSort: _onSort,
                              ),
                              DataColumn(
                                label: const Text('Buyer Name', style: TextStyle(fontWeight: FontWeight.bold)),
                                onSort: _onSort,
                              ),
                              DataColumn(
                                label: const Text('Amount (₹)', style: TextStyle(fontWeight: FontWeight.bold)),
                                numeric: true,
                                onSort: _onSort,
                              ),
                              DataColumn(
                                label: const Text('Payment Method', style: TextStyle(fontWeight: FontWeight.bold)),
                                onSort: _onSort,
                              ),
                              DataColumn(
                                label: const Text('Assigned To', style: TextStyle(fontWeight: FontWeight.bold)),
                                onSort: _onSort,
                              ),
                              DataColumn(
                                label: const Text('Status', style: TextStyle(fontWeight: FontWeight.bold)),
                                onSort: _onSort,
                              ),
                            ],
                            rows: orders.map((o) {
                              final dateStr = DateFormat('dd MMM yyyy, HH:mm').format(o['date']);
                              final assignedText = o['assignedTo'];

                              return DataRow(
                                cells: [
                                  DataCell(Text(o['shortId'], style: const TextStyle(fontWeight: FontWeight.w500))),
                                  DataCell(Text(dateStr)),
                                  DataCell(Text(o['buyerName'])),
                                  DataCell(Text('₹${o['amount'].toStringAsFixed(2)}',
                                      style: const TextStyle(color: Colors.green, fontWeight: FontWeight.bold))),
                                  DataCell(Text(o['payment'])),
                                  DataCell(Text(assignedText,
                                      style: TextStyle(
                                          color: assignedText == 'Unassigned'
                                              ? Colors.red
                                              : Theme.of(context).textTheme.bodyMedium?.color,
                                          fontStyle:
                                              assignedText == 'Unassigned' ? FontStyle.italic : FontStyle.normal))),
                                  DataCell(Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: _getStatusColor(o['status']).withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(color: _getStatusColor(o['status'])),
                                    ),
                                    child: Text(
                                      o['status'],
                                      style: TextStyle(
                                          color: _getStatusColor(o['status']),
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold),
                                    ),
                                  )),
                                ],
                              );
                            }).toList(),
                          ),
                        ),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  void _onSort(int columnIndex, bool ascending) {
    setState(() {
      _sortColumnIndex = columnIndex;
      _isAscending = ascending;
    });
  }

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'pending':
        return Colors.orange;
      case 'paid':
        return Colors.blue;
      case 'processing':
        return Colors.amber;
      case 'shipped':
      case 'out for delivery':
        return Colors.purple;
      case 'delivered':
        return Colors.green;
      case 'cancelled':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }
}
