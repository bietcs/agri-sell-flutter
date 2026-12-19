import 'package:agri_sell/views/pages/buyer/myorder/shipment_details_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';

void main() {
  testWidgets('ShipmentDetailsView displays date and time for each tracking status',
      (WidgetTester tester) async {
    final createdAt = DateTime(2026, 12, 13, 9, 15);
    final partnerAssignedAt = DateTime(2026, 12, 13, 9, 30);
    final packedAt = DateTime(2026, 12, 13, 10, 05);
    final outForDeliveryAt = DateTime(2026, 12, 13, 10, 30);
    final deliveredAt = DateTime(2026, 12, 13, 11, 20);

    await tester.pumpWidget(
      MaterialApp(
        home: ShipmentDetailsView(
          orderData: {
            'id': '',
            'status': 'Delivered',
            'created_at': createdAt.toIso8601String(),
            'partner_assigned_at': partnerAssignedAt.toIso8601String(),
            'packed_at': packedAt.toIso8601String(),
            'out_for_delivery_at': outForDeliveryAt.toIso8601String(),
            'delivered_at': deliveredAt.toIso8601String(),
            'payment_method': 'UPI',
            'total_amount': '250',
            'shipping_address': {
              'full_name': 'Asha',
              'phone': '9999999999',
              'street': '12 Farm Rd',
              'city': 'Pune',
              'state': 'MH',
              'pin_code': '411001',
            },
            'items': const [],
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    final fmt = DateFormat('dd MMM yyyy, hh:mm a');
    expect(find.text('Tracking Status'), findsOneWidget);
    expect(find.text(fmt.format(createdAt.toLocal())), findsOneWidget);
    expect(find.text(fmt.format(partnerAssignedAt.toLocal())), findsOneWidget);
    expect(find.text(fmt.format(packedAt.toLocal())), findsOneWidget);
    expect(find.text(fmt.format(outForDeliveryAt.toLocal())), findsOneWidget);
    expect(find.text(fmt.format(deliveredAt.toLocal())), findsOneWidget);
  });
}
