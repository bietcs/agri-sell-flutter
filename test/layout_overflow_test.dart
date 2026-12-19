import 'package:agri_sell/controllers/cart/cart_controller.dart';
import 'package:agri_sell/controllers/theme_controller.dart';
import 'package:agri_sell/controllers/wishlist/wishlist_controller.dart';
import 'package:agri_sell/views/fragments/bottom_nav_fragment.dart';
import 'package:agri_sell/views/fragments/footer.dart';
import 'package:agri_sell/views/fragments/header.dart';
import 'package:agri_sell/views/fragments/sidebar.dart';
import 'package:agri_sell/views/widgets/product_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';

void main() {
  setUp(() {
    Get.reset();
    Get.put(ThemeController());
    Get.put(CartController());
    Get.put(WishlistController());
    Get.put(SidebarController());
  });

  tearDown(() {
    Get.reset();
  });

  testWidgets('FooterFragment does not overflow on narrow 320px mobile width',
      (WidgetTester tester) async {
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => const Scaffold(
            body: SingleChildScrollView(child: FooterFragment()),
          ),
        ),
      ],
    );

    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();
  });

  testWidgets('SidebarFragment animates between collapsed and expanded without overflow',
      (WidgetTester tester) async {
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => const Scaffold(
            body: Row(
              children: [
                SidebarFragment(),
                Expanded(child: SizedBox()),
              ],
            ),
          ),
        ),
      ],
    );

    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();

    // Collapse then expand while pumping intermediate animation frames
    final ctrl = SidebarController.to;
    ctrl.isCollapsed.value = true;
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpAndSettle();

    ctrl.isCollapsed.value = false;
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpAndSettle();
  });

  testWidgets('ProductCard does not overflow on narrow card width with long price/unit',
      (WidgetTester tester) async {
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => Scaffold(
            body: SizedBox(
              width: 170,
              height: 290,
              child: ProductCard(
                product: {
                  'id': 'p-overflow',
                  'name': 'Premium Organic Basmati Rice Super Long Grain',
                  'price': 12500.50,
                  'unit': 'quintal',
                  'location': 'Punjab Agricultural Cooperative',
                  'rating': 4.9,
                  'reviewCount': 128,
                },
              ),
            ),
          ),
        ),
      ],
    );

    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();
  });

  testWidgets('SidebarFragment(forceExpanded: true) fits drawer width without overflow',
      (WidgetTester tester) async {
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => const Scaffold(
            body: Row(
              children: [
                SidebarFragment(forceExpanded: true),
                Expanded(child: SizedBox()),
              ],
            ),
          ),
        ),
      ],
    );

    tester.view.physicalSize = const Size(360, 700);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();
  });

  testWidgets('HeaderFragment and BottomNavFragment do not overflow on 320px mobile or 780px tablet',
      (WidgetTester tester) async {
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => const Scaffold(
            appBar: HeaderFragment(),
            body: SizedBox.expand(),
            bottomNavigationBar: BottomNavFragment(),
          ),
        ),
      ],
    );

    for (final width in <double>[320, 780, 1200]) {
      tester.view.physicalSize = Size(width, 700);
      tester.view.devicePixelRatio = 1.0;

      await tester.pumpWidget(MaterialApp.router(routerConfig: router));
      await tester.pumpAndSettle();
    }
    tester.view.resetPhysicalSize();
  });
}
