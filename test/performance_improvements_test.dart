import 'package:agri_sell/controllers/product_controller.dart';
import 'package:agri_sell/views/widgets/app_network_image.dart';
import 'package:agri_sell/views/widgets/splash_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('SplashScreen stays visible until frame renders and then dismisses',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: SplashScreen(
          child: Scaffold(body: Text('Home Content')),
        ),
      ),
    );

    // Child page is mounted and splash text is present on initial build.
    expect(find.text('Home Content'), findsOneWidget);
    expect(find.text('Agri Sell'), findsOneWidget);

    // After frame + 250ms fade animation completes, splash overlay unmounts.
    await tester.pumpAndSettle(const Duration(milliseconds: 350));
    expect(find.text('Home Content'), findsOneWidget);
    expect(find.text('Agri Sell'), findsNothing);
  });

  test('ProductDoc precomputes lowercase searchText across product fields', () {
    final doc = ProductDoc(
      id: 'p1',
      data: {
        'name': 'Organic Alphonso Mango',
        'description': 'Fresh Ratnagiri Harvest',
        'category': 'Fruits',
        'supplierName': 'Konkan Farms',
      },
    );

    expect(doc.searchText, contains('alphonso mango'));
    expect(doc.searchText, contains('ratnagiri'));
    expect(doc.searchText, contains('fruits'));
    expect(doc.searchText, contains('konkan farms'));
  });

  testWidgets('AppNetworkImage renders errorWidget immediately for empty URL',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: AppNetworkImage(
            imageUrl: '   ',
            errorWidget: Text('Fallback'),
          ),
        ),
      ),
    );

    expect(find.text('Fallback'), findsOneWidget);
  });
}
