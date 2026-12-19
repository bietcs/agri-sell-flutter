import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/constants/api_constants.dart';
import '../../../services/api/admin_api_service.dart';
import '../../widgets/protected_network_image.dart';

class AdminDeliveryTab extends StatefulWidget {
  const AdminDeliveryTab({super.key});

  @override
  State<AdminDeliveryTab> createState() => _AdminDeliveryTabState();
}

class _AdminDeliveryTabState extends State<AdminDeliveryTab> {
  final AdminApiService _adminService = AdminApiService();
  bool _isLoading = true;
  String? _errorMessage;
  List<Map<String, dynamic>> _allPartners = [];

  @override
  void initState() {
    super.initState();
    _loadPartners();
  }

  Future<void> _loadPartners() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final partners = await _adminService.listDeliveryPartners();
      if (mounted) {
        setState(() {
          _allPartners = partners;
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

  Future<void> _approvePartner(BuildContext context, String userId, String fullName) async {
    final success = await _adminService.approveDeliveryPartner(userId);
    if (!context.mounted) return;

    if (success) {
      Navigator.pop(context); // Close dialog
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("$fullName approved successfully!"), backgroundColor: Colors.green),
      );
      _loadPartners();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Failed to approve delivery partner."), backgroundColor: Colors.red),
      );
    }
  }

  Future<void> _promptRejection(BuildContext context, String userId, String fullName) async {
    final TextEditingController reasonController = TextEditingController();

    await showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: const Text("Reject Delivery Partner"),
          content: SizedBox(
            width: 400,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text("Please provide a reason for rejecting the application for $fullName:"),
                const SizedBox(height: 12),
                TextField(
                  controller: reasonController,
                  decoration: const InputDecoration(
                    hintText: "E.g. Blurred Driving License...",
                    border: OutlineInputBorder(),
                  ),
                  maxLines: 3,
                )
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text("Cancel"),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
              onPressed: () async {
                final reason = reasonController.text.trim();
                if (reason.isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text("A reason is mandatory."), backgroundColor: Colors.orange),
                  );
                  return;
                }

                Navigator.pop(ctx); // Close prompt dialog
                await _rejectPartner(context, userId, fullName, reason);
              },
              child: const Text("Confirm Rejection", style: TextStyle(color: Colors.white)),
            )
          ],
        );
      },
    );
  }

  Future<void> _rejectPartner(BuildContext context, String userId, String fullName, String reason) async {
    final success = await _adminService.rejectDeliveryPartner(userId, reason: reason);
    if (!context.mounted) return;

    if (success) {
      Navigator.pop(context); // Close dialog
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("$fullName rejected."), backgroundColor: Colors.orange),
      );
      _loadPartners();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Failed to reject delivery partner."), backgroundColor: Colors.red),
      );
    }
  }

  void _showPartnerDetailsDialog(BuildContext context, Map<String, dynamic> data) {
    final userId = data['user_id']?.toString() ?? data['id']?.toString() ?? '';
    final fullName = data['full_name'] ?? 'Unknown Name';
    final isVerified = data['is_verified'] ?? false;
    final status = (data['status'] ?? (isVerified ? 'approved' : 'pending')).toString().toLowerCase();
    final rejectionReason = data['rejection_reason'];
    final phone = data['phone_number'] ?? 'N/A';
    final vehicleType = data['vehicle_type'] ?? 'Unknown Vehicle';
    final license = data['driving_license'] ?? 'N/A';
    final vehicleReg = data['vehicle_registration'] ?? 'N/A';
    final drivingLicenseUrl = data['driving_license_url'];

    final addressMap = data['address'] is Map ? Map<String, dynamic>.from(data['address']) : {};
    final address = "${addressMap['street'] ?? ''}, ${addressMap['city'] ?? ''}, ${addressMap['state'] ?? ''} - ${addressMap['pincode'] ?? addressMap['pin_code'] ?? ''}";

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(fullName, style: const TextStyle(fontWeight: FontWeight.bold)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        content: SizedBox(
          width: 550,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildDetailRow(Icons.two_wheeler, "Vehicle Type", vehicleType),
                _buildDetailRow(Icons.pin, "Registration No.", vehicleReg),
                _buildDetailRow(Icons.badge, "Driving License", license),
                _buildDetailRow(Icons.phone, "Phone", phone),
                _buildDetailRow(Icons.location_on, "Address", address),
                const SizedBox(height: 16),
                if (drivingLicenseUrl != null && drivingLicenseUrl.toString().isNotEmpty) ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text("Driving License Document:", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.grey)),
                      TextButton.icon(
                        onPressed: () => ApiConstants.isProtectedKycUrl(drivingLicenseUrl.toString())
                            ? _showImagePreview(context, drivingLicenseUrl.toString(), "Driving License")
                            : launchUrl(Uri.parse(drivingLicenseUrl.toString())),
                        icon: const Icon(Icons.open_in_new, size: 14),
                        label: const Text("View Full Document", style: TextStyle(fontSize: 12)),
                        style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: Size.zero, tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (drivingLicenseUrl.toString().toLowerCase().contains('.pdf'))
                    ElevatedButton.icon(
                      onPressed: () => launchUrl(Uri.parse(drivingLicenseUrl)),
                      icon: const Icon(Icons.picture_as_pdf, color: Colors.blue),
                      label: const Text("View PDF Document"),
                      style: ElevatedButton.styleFrom(backgroundColor: Colors.blue.shade50, foregroundColor: Colors.blue.shade900),
                    )
                  else
                    GestureDetector(
                      onTap: () => _showImagePreview(context, drivingLicenseUrl, "Driving License"),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            ProtectedNetworkImage(
                              url: drivingLicenseUrl.toString(),
                              height: 200,
                              width: double.infinity,
                              fit: BoxFit.cover,
                              errorBuilder: (context) => const Text("Failed to load image"),
                            ),
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(color: Colors.black.withOpacity(0.3), shape: BoxShape.circle),
                              child: const Icon(Icons.zoom_in, color: Colors.white, size: 24),
                            ),
                          ],
                        ),
                      ),
                    ),
                  const SizedBox(height: 16),
                ],
                if (status == 'rejected') ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: Colors.red.shade50, borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.red.shade200)),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text("Rejection Reason:", style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 4),
                        Text(rejectionReason ?? 'No reason provided.', style: const TextStyle(color: Colors.red)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                Row(
                  children: [
                    const Text("Status: ", style: TextStyle(fontWeight: FontWeight.bold)),
                    Flexible(
                      child: Text(
                        status.toUpperCase(),
                        style: TextStyle(
                          color: status == 'approved' ? Colors.green : (status == 'rejected' ? Colors.red : Colors.orange),
                          fontWeight: FontWeight.bold,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                )
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("Close"),
          ),
          if (status == 'pending') ...[
            TextButton.icon(
              onPressed: () => _promptRejection(ctx, userId, fullName),
              style: TextButton.styleFrom(foregroundColor: Colors.red),
              icon: const Icon(Icons.close, size: 18),
              label: const Text("Reject"),
            ),
            ElevatedButton.icon(
              onPressed: () => _approvePartner(ctx, userId, fullName),
              style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
              icon: const Icon(Icons.check, color: Colors.white, size: 18),
              label: const Text("Approve Partner", style: TextStyle(color: Colors.white)),
            ),
          ] else if (status == 'approved') ...[
            TextButton.icon(
              onPressed: () => _promptRejection(ctx, userId, fullName),
              style: TextButton.styleFrom(foregroundColor: Colors.red),
              icon: const Icon(Icons.close, size: 18),
              label: const Text("Revoke Approval"),
            ),
          ] else if (status == 'rejected') ...[
            ElevatedButton.icon(
              onPressed: () => _approvePartner(ctx, userId, fullName),
              style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
              icon: const Icon(Icons.check, color: Colors.white, size: 18),
              label: const Text("Override & Approve", style: TextStyle(color: Colors.white)),
            ),
          ]
        ],
      ),
    );
  }

  Widget _buildDetailRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: Colors.blueGrey),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(fontSize: 12, color: Colors.grey, fontWeight: FontWeight.bold)),
                Text(value, style: const TextStyle(fontSize: 15)),
              ],
            ),
          )
        ],
      ),
    );
  }

  Widget _buildList(String tabType) {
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
            ElevatedButton(onPressed: _loadPartners, child: const Text("Retry")),
          ],
        ),
      );
    }

    final partners = _allPartners.where((data) {
      final isVerified = data['is_verified'] ?? false;
      final status = (data['status'] ?? (isVerified ? 'approved' : 'pending')).toString().toLowerCase();

      if (tabType == 'pending') return status == 'pending';
      if (tabType == 'approved') return status == 'approved';
      if (tabType == 'rejected') return status == 'rejected';
      return false;
    }).toList();

    if (partners.isEmpty) {
      return RefreshIndicator(
        onRefresh: _loadPartners,
        child: ListView(
          children: [
            SizedBox(
              height: 300,
              child: Center(child: Text("No $tabType partners.")),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadPartners,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: partners.length,
        itemBuilder: (context, index) {
          final data = partners[index];
          final fullName = data['full_name'] ?? 'Unknown Name';
          final vehicleType = data['vehicle_type'] ?? 'Unknown Vehicle';
          final phone = data['phone_number'] ?? '';

          Color bgColor = Colors.orange.shade100;
          Color fgColor = Colors.orange.shade700;
          IconData icon = Icons.pending;

          if (tabType == 'approved') {
            bgColor = Colors.blue.shade100;
            fgColor = Colors.blue.shade700;
            icon = Icons.check_circle;
          } else if (tabType == 'rejected') {
            bgColor = Colors.red.shade100;
            fgColor = Colors.red.shade700;
            icon = Icons.cancel;
          }

          return Card(
            margin: const EdgeInsets.only(bottom: 12),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: ListTile(
              contentPadding: const EdgeInsets.all(16),
              leading: CircleAvatar(
                backgroundColor: bgColor,
                foregroundColor: fgColor,
                child: Icon(icon),
              ),
              title: Text(fullName, style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 4),
                  Text("Vehicle: $vehicleType"),
                  Text("Phone: $phone"),
                ],
              ),
              trailing: const Icon(Icons.arrow_forward_ios, size: 16, color: Colors.grey),
              onTap: () => _showPartnerDetailsDialog(context, data),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Column(
        children: [
          Container(
            color: Theme.of(context).cardColor,
            child: const TabBar(
              isScrollable: true,
              tabs: [
                Tab(text: "Pending"),
                Tab(text: "Approved"),
                Tab(text: "Rejected"),
              ],
              labelColor: Colors.blue,
              indicatorColor: Colors.blue,
              unselectedLabelColor: Colors.grey,
            ),
          ),
          Expanded(
            child: TabBarView(
              children: [
                _buildList('pending'),
                _buildList('approved'),
                _buildList('rejected'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showImagePreview(BuildContext context, String imageUrl, String title) {
    showDialog(
      context: context,
      builder: (ctx) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black,
          title: Text(title, style: const TextStyle(color: Colors.white)),
          iconTheme: const IconThemeData(color: Colors.white),
          actions: [
            if (!ApiConstants.isProtectedKycUrl(imageUrl))
              IconButton(
                icon: const Icon(Icons.open_in_new),
                onPressed: () => launchUrl(Uri.parse(imageUrl)),
                tooltip: "Open in Browser",
              ),
          ],
        ),
        body: Center(
          child: InteractiveViewer(
            panEnabled: true,
            minScale: 0.5,
            maxScale: 4.0,
            child: ProtectedNetworkImage(
              url: imageUrl,
              fit: BoxFit.contain,
              width: double.infinity,
              height: double.infinity,
            ),
          ),
        ),
      ),
    );
  }
}
