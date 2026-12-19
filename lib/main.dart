import 'dart:async';
import 'package:agri_sell/firebase_options.dart';
import 'package:agri_sell/services/app_router.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'controllers/theme_controller.dart';
import 'controllers/cart/cart_controller.dart';
import 'controllers/wishlist/wishlist_controller.dart';
import 'controllers/user_role_controller.dart';
import 'controllers/product_controller.dart';
import 'controllers/category_controller.dart';
import 'services/theme_service.dart';
import 'services/notifications/notification_service.dart';
import 'views/widgets/splash_screen.dart';
import 'package:google_fonts/google_fonts.dart';

Future<void> main() async {
  // Catch all async errors across the entire app to prevent crashes
  runZonedGuarded(() async {
    usePathUrlStrategy();

    WidgetsFlutterBinding.ensureInitialized();

    // Enable Google Fonts network fetching — required for Outfit font on Web
    GoogleFonts.config.allowRuntimeFetching = true;

    // Catch Flutter framework errors (e.g. build exceptions)
    FlutterError.onError = (FlutterErrorDetails details) {
      debugPrint("FLUTTER ERROR CAUGHT: ${details.exceptionAsString()}");
      debugPrint("Stack: ${details.stack}");
      // Do NOT rethrow — keep app alive
    };

    // 1. Initialize Firebase (Standard)
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );

    // 2. Configure Firestore Settings for the default instance
    if (kIsWeb) {
      FirebaseFirestore.instance.settings = const Settings(
        persistenceEnabled: false,
        cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
        host: 'firestore.googleapis.com',
        sslEnabled: true,
        webExperimentalForceLongPolling: true, // ULTIMATE FIX for aggregator crashes
      );
    }

    // Register core auth/cart/theme controllers permanently; lazily load catalog
    // controllers so non-catalog routes (/login, /admin, etc.) don't fetch products on startup.
    Get.put(ThemeController(), permanent: true);
    Get.put(UserRoleController(), permanent: true);
    Get.put(CartController(), permanent: true);
    Get.put(WishlistController(), permanent: true);
    Get.lazyPut<ProductController>(() => ProductController(), fenix: true);
    Get.lazyPut<CategoryController>(() => CategoryController(), fenix: true);

    // Initialize Global Notification Service (for Delivery Partner Bell alert)
    AppNotificationService().init();

    runApp(const MyApp());
  }, (error, stack) {
    debugPrint("ZONE ERROR CAUGHT: $error");
    debugPrint("Stack: $stack");
  });
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    final ThemeController themeController = Get.find();

    return Obx(() => SplashScreen(
      child: GetMaterialApp.router(
        title: 'Agri-Tech AI',
        debugShowCheckedModeBanner: false,

        // Theme Settings
        theme: ThemeService.lightTheme,
        darkTheme: ThemeService.darkTheme,
        themeMode: themeController.isDarkMode.value ? ThemeMode.dark : ThemeMode.light,

        // Router Integration
        routeInformationParser: AppRouter.router.routeInformationParser,
        routerDelegate: AppRouter.router.routerDelegate,
        routeInformationProvider: AppRouter.router.routeInformationProvider,
      ),
    ));
  }
}