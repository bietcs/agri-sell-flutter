import 'package:flutter/material.dart';
import 'package:agri_sell/views/pages/buyer/buyer_dashboard_view.dart';
import 'package:agri_sell/views/pages/buyer/cart/cart_view.dart';
import 'package:agri_sell/views/pages/buyer/cart/checkout_view.dart';
import 'package:agri_sell/views/pages/buyer/myorder/myorder_view.dart';
import 'package:agri_sell/views/pages/buyer/myorder/shipment_details_view.dart';
import 'package:agri_sell/views/pages/buyer/product_details/product_view.dart';
import 'package:agri_sell/views/pages/buyer/shopping/main_home_screen.dart';
import 'package:agri_sell/views/pages/buyer/wishlist/wishlistView.dart';
import 'package:agri_sell/views/pages/login/sign_in.dart';
import 'package:agri_sell/views/pages/login/sign_up.dart';
import 'package:agri_sell/views/pages/login/forgot_password.dart';
import 'package:agri_sell/views/pages/seller/add_product_view.dart';
import 'package:agri_sell/views/pages/seller/become_seller_view.dart';
import 'package:agri_sell/views/pages/delivery_partner/become_delivery_partner_view.dart';
import 'package:agri_sell/views/pages/delivery_partner/delivery_orders_feed_view.dart';
import 'package:agri_sell/views/pages/delivery_partner/accept_order_detail_view.dart';
import 'package:agri_sell/views/pages/delivery_partner/active_deliveries_view.dart';
import 'package:agri_sell/views/pages/delivery_partner/complete_delivery_view.dart';
import 'package:agri_sell/views/pages/delivery_partner/delivery_dashboard_view.dart';
import 'package:agri_sell/views/pages/delivery_partner/delivery_route_map.dart';
import 'package:agri_sell/views/pages/seller/seller_dashboard_view.dart';
import 'package:agri_sell/views/pages/seller/seller_products_view.dart';
import 'package:agri_sell/views/pages/seller/seller_orders_view.dart';
import 'package:agri_sell/views/pages/admin/admin_dashboard_view.dart';
import 'package:go_router/go_router.dart';
import 'package:get/get.dart';
import 'package:agri_sell/controllers/product_controller.dart';
import 'package:agri_sell/services/api/catalog_api_service.dart';
import 'package:agri_sell/views/contact_us.dart';
import 'package:agri_sell/views/home_page.dart';
import 'package:agri_sell/views/notifications_page.dart';
import 'package:agri_sell/views/profile_page.dart';
import 'package:agri_sell/views/search_page.dart';
import 'package:agri_sell/views/settings_page.dart';
import 'package:agri_sell/views/fragments/main_layout.dart';
import 'package:agri_sell/controllers/user_role_controller.dart';
import 'package:agri_sell/services/api/auth_api_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppRouter {
  /// Recursively converts a Map from Firestore's internal type (Map<Object?, Object?>)
  /// to a standard Map<String, dynamic> compatible with Flutter/GoRouter on Web.
  static Map<String, dynamic> _deepConvert(Map src) {
    return src.map((key, value) {
      if (value is Map) {
        return MapEntry(key.toString(), _deepConvert(value));
      } else if (value is List) {
        return MapEntry(key.toString(), value.map((e) => e is Map ? _deepConvert(e) : e).toList());
      }
      return MapEntry(key.toString(), value);
    });
  }

  /// Auth guard for protected routes. If unauthenticated, saves redirect path and routes to /login.
  static Future<String?> _authGuard(BuildContext context, GoRouterState state) async {
    final hasUser = Get.isRegistered<UserRoleController>() &&
        UserRoleController.to.currentUser.value != null;
    final hasFbUser = FirebaseAuth.instance.currentUser != null;

    if (!hasUser && !hasFbUser) {
      final loggedIn = await AuthApiService().isLoggedIn();
      if (!loggedIn) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('auth_redirect_path', state.uri.toString());
        return '/login';
      }
    }
    return null;
  }

  static Future<void> _ensureRolesInitialized() async {
    if (!Get.isRegistered<UserRoleController>()) return;
    final ctrl = UserRoleController.to;
    if (!ctrl.isInitialized.value) {
      await ctrl.initRoles();
    }
  }

  static Future<String?> _adminGuard(BuildContext context, GoRouterState state) async {
    final authRedirect = await _authGuard(context, state);
    if (authRedirect != null) return authRedirect;
    await _ensureRolesInitialized();
    if (!Get.isRegistered<UserRoleController>() || !UserRoleController.to.isAdmin.value) {
      return '/';
    }
    return null;
  }

  static Future<String?> _sellerGuard(BuildContext context, GoRouterState state) async {
    final authRedirect = await _authGuard(context, state);
    if (authRedirect != null) return authRedirect;
    await _ensureRolesInitialized();
    if (!Get.isRegistered<UserRoleController>()) return '/';
    final ctrl = UserRoleController.to;
    if (!ctrl.isSeller.value && !ctrl.isAdmin.value) {
      return '/becomeSeller';
    }
    return null;
  }

  static Future<String?> _deliveryGuard(BuildContext context, GoRouterState state) async {
    final authRedirect = await _authGuard(context, state);
    if (authRedirect != null) return authRedirect;
    await _ensureRolesInitialized();
    if (!Get.isRegistered<UserRoleController>()) return '/';
    final ctrl = UserRoleController.to;
    if (!ctrl.isDeliveryPartner.value) {
      return '/becomeDeliveryPartner';
    }
    return null;
  }

  static final GoRouter router = GoRouter(
    initialLocation: '/',
    routes: [
      // The ShellRoute wraps all internal routes with the MainLayout
      ShellRoute(
        builder: (context, state, child) {
          return MainLayout(child: child);
        },
        routes: [
          GoRoute(
            path: '/',
            builder: (context, state) => const HomePage(), // Use const for stability
          ),
          GoRoute(
            path: '/contact',
            builder: (context, state) => const ContactUsPage(), // Only the Body
          ),
          GoRoute(
            path: '/search',
            builder: (context, state) => const SearchPage(),
          ),
          GoRoute(
            path: '/notifications',
            redirect: _authGuard,
            builder: (context, state) => const NotificationsPage(),
          ),
          GoRoute(
            path: '/settings',
            builder: (context, state) => const SettingsPage(),
          ),
          GoRoute(
            path: '/profile',
            redirect: _authGuard,
            builder: (context, state) => const ProfilePage(),
          ),          
          GoRoute(
            path: '/login',
            builder: (context, state) {
              final returnPath = state.extra as String?;
              return SignInScreen(returnPath: returnPath);
            },
          ),
          GoRoute(
            path: '/signup',
            builder: (context, state) {
              final returnPath = state.extra as String?;
              return AgriSellSignUpScreen(returnPath: returnPath);
            },
          ),
          GoRoute(
            path: '/forgot-password',
            builder: (context, state) => const ForgotPasswordScreen(),
          ),
          GoRoute(
            path: '/buyerDashboard',
            redirect: _authGuard,
            builder: (context, state) => const BuyerDashboardView(),
          ),
          GoRoute(
            path: '/myOrder',
            redirect: _authGuard,
            builder: (context, state) => const MyOrdersScreen(),
          ),
          GoRoute(
            path: '/shipmentDetails',
            redirect: _authGuard,
            builder: (context, state) {
              final extra = state.extra;
              final data = extra is Map ? _deepConvert(extra) : <String, dynamic>{};
              return ShipmentDetailsView(orderData: data);
            },
          ),
          GoRoute(
            path: '/becomeSeller',
            redirect: _authGuard,
            builder: (context, state) => const BecomeSellerPage(),
          ),
          GoRoute(
            path: '/becomeDeliveryPartner',
            redirect: _authGuard,
            builder: (context, state) => const BecomeDeliveryPartnerPage(),
          ),
          GoRoute(
            path: '/admin',
            redirect: _adminGuard,
            builder: (context, state) => const AdminDashboardView(),
          ),
          GoRoute(
            path: '/deliveryFeed',
            redirect: _deliveryGuard,
            builder: (context, state) => const DeliveryOrdersFeedView(),
          ),
          GoRoute(
            path: '/acceptOrderDetails',
            redirect: _deliveryGuard,
            builder: (context, state) {
              final extra = state.extra;
              final data = extra is Map ? _deepConvert(extra) : <String, dynamic>{};
              return AcceptOrderDetailView(orderData: data);
            },
          ),
          GoRoute(
            path: '/acceptDeliveryOrder',
            redirect: _deliveryGuard,
            builder: (context, state) {
              final extra = state.extra;
              final data = extra is Map ? _deepConvert(extra) : <String, dynamic>{};
              return AcceptOrderDetailView(orderData: data);
            },
          ),
          GoRoute(
            path: '/activeDeliveries',
            redirect: _deliveryGuard,
            builder: (context, state) => const ActiveDeliveriesView(),
          ),
          GoRoute(
            path: '/completeDelivery',
            redirect: _deliveryGuard,
            builder: (context, state) {
              final extra = state.extra;
              final data = extra is Map ? _deepConvert(extra) : <String, dynamic>{};
              return CompleteDeliveryView(orderData: data);
            },
          ),
          GoRoute(
            path: '/deliveryDashboard',
            redirect: _deliveryGuard,
            builder: (context, state) => const DeliveryDashboardView(),
          ),
          GoRoute(
            path: '/deliveryRoute',
            redirect: _deliveryGuard,
            builder: (context, state) {
              final extra = state.extra;
              final data = extra is Map ? _deepConvert(extra) : <String, dynamic>{};
              return DeliveryRouteMap(orderData: data);
            },
          ),
          GoRoute(
            path: '/sellerDashboard',
            redirect: _sellerGuard,
            builder: (context, state) => const SellerDashboardView(),
          ),
          GoRoute(
            path: '/addProduct',
            redirect: _sellerGuard,
            builder: (context, state) {
              final extra = state.extra;
              final productData = extra is Map ? _deepConvert(extra) : null;
              return AddProductPage(productData: productData);
            },
          ),
          GoRoute(
            path: '/sellerProducts',
            redirect: _sellerGuard,
            builder: (context, state) => const SellerProductsView(),
          ),
          GoRoute(
            path: '/sellerOrders',
            redirect: _sellerGuard,
            builder: (context, state) => const SellerOrdersView(),
          ),
          GoRoute(
            path: '/cart',
            builder: (context, state) => CartScreen(),
          ),
          GoRoute(
            path: '/checkout',
            redirect: _authGuard,
            builder: (context, state) => CheckoutScreen(),
          ),
          GoRoute(
            path: '/Shopping',
            builder: (context, state) => const MainHomeScreen(), // Use const for stability
          ),
          GoRoute(
            path: '/wishlist',
            builder: (context, state) => WishlistScreen(),
          ),
          GoRoute(
            path: '/Shopping/details',
            builder: (context, state) {
              final extra = state.extra;
              var product = extra is Map ? _deepConvert(extra) : null;
              final id = state.uri.queryParameters['id'];
              if (product == null &&
                  id != null &&
                  id.isNotEmpty &&
                  Get.isRegistered<ProductController>() &&
                  !Get.isPrepared<ProductController>()) {
                final ctrl = ProductController.to;
                final doc = ctrl.freshProducts.firstWhereOrNull((p) => p.id == id) ??
                    ctrl.latestProducts.firstWhereOrNull((p) => p.id == id);
                if (doc != null) {
                  product = doc.data();
                }
              }
              if (product != null) {
                return ProductDetailScreen(product: product);
              }
              if (id != null && id.isNotEmpty) {
                return _ProductByIdLoader(productId: id);
              }
              return const _ProductNotFoundView();
            },
          ),
          GoRoute(
            path: '/order-success',
            builder: (context, state) => const _OrderSuccessPage(),
          ),
        ],
      ),
    ],
  );
}

class _OrderSuccessPage extends StatelessWidget {
  const _OrderSuccessPage();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 120, height: 120,
                decoration: BoxDecoration(
                  color: Colors.green.shade50,
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.check_circle_rounded, size: 72, color: Colors.green.shade600),
              ),
              const SizedBox(height: 32),
              const Text("Order Placed!", style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900, letterSpacing: -0.5)),
              const SizedBox(height: 12),
              Text(
                "Your order has been placed successfully.\nYou can track it from My Orders.",
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 15, color: Colors.grey.shade600, height: 1.5),
              ),
              const SizedBox(height: 40),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton.icon(
                  onPressed: () => context.go('/myOrder'),
                  icon: const Icon(Icons.receipt_long_outlined),
                  label: const Text("View My Orders", style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green.shade700,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    elevation: 0,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              TextButton(
                onPressed: () => context.go('/Shopping'),
                child: Text("Continue Shopping", style: TextStyle(color: Colors.green.shade700, fontWeight: FontWeight.w600)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProductByIdLoader extends StatefulWidget {
  final String productId;
  const _ProductByIdLoader({required this.productId});

  @override
  State<_ProductByIdLoader> createState() => _ProductByIdLoaderState();
}

class _ProductByIdLoaderState extends State<_ProductByIdLoader> {
  late Future<Map<String, dynamic>?> _future;

  @override
  void initState() {
    super.initState();
    _future = CatalogApiService().getProductRawById(widget.productId);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>?>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        final data = snapshot.data;
        if (data == null || data.isEmpty) {
          return const _ProductNotFoundView();
        }
        return ProductDetailScreen(product: ProductDoc(id: widget.productId, data: data).data());
      },
    );
  }
}

class _ProductNotFoundView extends StatelessWidget {
  const _ProductNotFoundView();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.go('/Shopping'),
        ),
        title: const Text("Product Details"),
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.inventory_2_outlined, size: 64, color: Colors.grey),
            const SizedBox(height: 16),
            const Text("Product not found or session expired", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: () => context.go('/Shopping'),
              icon: const Icon(Icons.shopping_bag),
              label: const Text("Return to Shopping"),
              style: ElevatedButton.styleFrom(backgroundColor: Colors.green, foregroundColor: Colors.white),
            ),
          ],
        ),
      ),
    );
  }
}
