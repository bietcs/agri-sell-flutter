import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

class DeliveryRouteMap extends StatelessWidget {
  final Map<String, dynamic> orderData;

  const DeliveryRouteMap({super.key, required this.orderData});

  Future<void> _launchGoogleMaps() async {
    final buyerAddress = (orderData['shipping_address'] ?? orderData['shippingAddress']) as Map<String, dynamic>?;
    final String dropOff = buyerAddress != null
        ? "${buyerAddress['street'] ?? ''}, ${buyerAddress['city'] ?? ''}, ${buyerAddress['state'] ?? ''}"
        : "";

    final url = 'https://www.google.com/maps/dir/?api=1&destination=${Uri.encodeComponent(dropOff)}&travelmode=driving';
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final buyerAddress = (orderData['shipping_address'] ?? orderData['shippingAddress']) as Map<String, dynamic>?;
    final rawOrderId = (orderData['orderId'] ?? orderData['id'])?.toString() ?? "ORDER";
    final String orderId = rawOrderId.length > 8 ? rawOrderId.substring(0, 8).toUpperCase() : rawOrderId.toUpperCase();

    final fullName = buyerAddress?['fullName'] ?? buyerAddress?['full_name'] ?? '';
    final street = buyerAddress?['street'] ?? '';
    final city = buyerAddress?['city'] ?? '';
    final state = buyerAddress?['state'] ?? '';
    final pinCode = buyerAddress?['pinCode'] ?? buyerAddress?['pin_code'] ?? '';

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text("Route for #$orderId", style: const TextStyle(fontWeight: FontWeight.w700)),
        centerTitle: true,
      ),
      body: Column(
        children: [
          // 1. Map Visualization Area
          Expanded(
            flex: 3,
            child: Container(
              width: double.infinity,
              margin: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.blue.shade50,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: Colors.blue.shade100, width: 2),
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  // Mock Map Design
                  Opacity(
                    opacity: 0.3,
                    child: Icon(Icons.map, size: 200, color: Colors.blue.shade200),
                  ),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(color: Colors.blue.shade700, shape: BoxShape.circle),
                          child: const Icon(Icons.navigation, color: Colors.white, size: 40),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          "Route Visualization",
                          style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.w700, color: Colors.blue.shade800),
                        ),
                        Text(
                          "Tap below for live turn-by-turn GPS",
                          style: TextStyle(color: Colors.blue.shade600, fontSize: 13),
                        ),
                      ],
                    ),
                  ),

                  // Pickup & Dropoff Labels on Map
                  Positioned(
                    top: 40,
                    left: 40,
                    child: _mapPin("Pick-up (Farms)", Colors.green),
                  ),
                  Positioned(
                    bottom: 40,
                    right: 40,
                    child: _mapPin("Drop-off (Customer)", Colors.red),
                  ),
                ],
              ),
            ),
          ),

          // 2. Address Details Card
          Expanded(
            flex: 2,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: theme.cardColor,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
                boxShadow: [
                  BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 20, offset: const Offset(0, -10))
                ],
              ),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text("Destination Address", style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        const Icon(Icons.location_on, color: Colors.red, size: 20),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            buyerAddress != null
                                ? "$fullName\n$street, $city\n$state - $pinCode"
                                : "No address available",
                            style: const TextStyle(height: 1.5, fontSize: 15),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    ElevatedButton.icon(
                      onPressed: _launchGoogleMaps,
                      icon: const Icon(Icons.directions),
                      label: const Text("Start Live Navigation"),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.blue.shade700,
                        foregroundColor: Colors.white,
                        minimumSize: const Size(double.infinity, 60),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        elevation: 0,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _mapPin(String label, Color color) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(4), border: Border.all(color: color)),
          child: Text(label, style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: color)),
        ),
        Icon(Icons.location_on, color: color, size: 30),
      ],
    );
  }
}
