import 'dart:async';
import 'package:get/get.dart';
import '../services/api/auth_api_service.dart';
import '../services/api/seller_api_service.dart';
import '../services/api/delivery_api_service.dart';
import '../services/api/token_storage.dart';

/// A permanent controller that reactively tracks the current user's roles via the Go backend.
/// Register with [Get.put(UserRoleController(), permanent: true)] in main().
class UserRoleController extends GetxController {
  static UserRoleController get to => Get.find();

  final RxBool isDeliveryPartner = false.obs;
  final RxBool isSeller = false.obs;
  final RxBool isAdmin = false.obs;
  final RxString activeRole = 'buyer'.obs;
  final RxBool hasAppliedToBeSeller = false.obs;
  final RxString sellerApplicationStatus = ''.obs;
  final RxString sellerRejectionReason = ''.obs;
  final RxBool hasAppliedToBeDeliveryPartner = false.obs;
  final RxString deliveryApplicationStatus = ''.obs;
  final RxString deliveryRejectionReason = ''.obs;
  final Rx<Map<String, dynamic>?> deliveryProfile = Rx<Map<String, dynamic>?>(null);
  final RxInt pendingOrderCount = 0.obs;
  final RxBool isInitialized = false.obs; // Signals when core roles have been established

  String get displayRoleLabel {
    switch (activeRole.value) {
      case 'admin':
        return 'Admin';
      case 'seller':
        return 'Seller';
      case 'delivery_partner':
        return 'Delivery Partner';
      case 'buyer':
      default:
        return 'Buyer';
    }
  }

  void setActiveRole(String role) {
    final normalized = role.toLowerCase();
    if (normalized == 'admin' && isAdmin.value) {
      activeRole.value = 'admin';
    } else if (normalized == 'seller' && isSeller.value) {
      activeRole.value = 'seller';
    } else if (normalized == 'delivery_partner' && isDeliveryPartner.value) {
      activeRole.value = 'delivery_partner';
    } else {
      activeRole.value = 'buyer';
    }
  }

  final Rx<Map<String, dynamic>?> currentUser = Rx<Map<String, dynamic>?>(null);

  final AuthApiService _authApi = AuthApiService();
  final SellerApiService _sellerApi = SellerApiService();
  final DeliveryApiService _deliveryApi = DeliveryApiService();
  Future<void>? _inFlightInit;

  @override
  void onInit() {
    super.onInit();
    initRoles();
  }

  Future<void> initRoles() {
    if (_inFlightInit != null) return _inFlightInit!;
    final future = _performInitRoles().whenComplete(() {
      _inFlightInit = null;
    });
    _inFlightInit = future;
    return future;
  }

  Future<void> _performInitRoles() async {
    if (currentUser.value == null) {
      isInitialized.value = false;
    }
    try {
      final isLoggedIn = await _authApi.isLoggedIn();
      if (!isLoggedIn) {
        _resetRoles();
        isInitialized.value = true;
        return;
      }

      // 1. Apply local cached profile immediately so UI renders without waiting for network
      final cachedUser = await TokenStorage.getUserProfile();
      if (cachedUser != null) {
        _applyUserRoles(cachedUser);
      }

      // 2. Fetch fresh profile from Go API
      final user = await _authApi.getProfile();
      if (user != null) {
        _applyUserRoles(user);

        // Fetch seller profile & delivery profile in parallel
        await Future.wait([
          _checkSellerStatus(),
          _checkDeliveryStatus(),
        ]);
      } else if (cachedUser != null) {
        // Retain cached profile on network glitches or offline state
        _applyUserRoles(cachedUser);
      } else {
        // Token exists but profile couldn't be loaded and no cache
        final stillLoggedIn = await _authApi.isLoggedIn();
        if (!stillLoggedIn) {
          _resetRoles();
        }
      }
    } catch (e) {
      Get.log('UserRoleController init error: $e');
    } finally {
      isInitialized.value = true;
    }
  }

  void _applyUserRoles(Map<String, dynamic> user) {
    currentUser.value = Map<String, dynamic>.from(user);
    final role = (user['role'] ?? '').toString().toUpperCase();
    final roles = (user['roles'] is List)
        ? List<String>.from((user['roles'] as List).map((e) => e.toString().toLowerCase()))
        : <String>[];

    isAdmin.value = role.contains('ADMIN') || roles.contains('admin') || roles.contains('role_admin');
    isSeller.value = role.contains('SELLER') || roles.contains('seller') || roles.contains('role_seller');
    isDeliveryPartner.value = role.contains('DELIVERY') || roles.contains('delivery_partner') || roles.contains('role_delivery');
  }

  Future<void> _checkSellerStatus() async {
    try {
      final sellerProfile = await _sellerApi.getSellerProfile();
      if (sellerProfile != null) {
        hasAppliedToBeSeller.value = true;
        final status = (sellerProfile['status'] ?? 'pending').toString().toLowerCase();
        sellerApplicationStatus.value = status;
        sellerRejectionReason.value = sellerProfile['rejection_reason']?.toString() ?? '';
        if (status == 'approved') {
          isSeller.value = true;
        }
      }
    } catch (_) {}
  }

  Future<void> _checkDeliveryStatus() async {
    try {
      final profile = await _deliveryApi.getDeliveryProfile();
      if (profile != null) {
        deliveryProfile.value = Map<String, dynamic>.from(profile);
        hasAppliedToBeDeliveryPartner.value = true;
        final status = (profile['status'] ?? 'pending').toString().toLowerCase();
        final isVerified = profile['is_verified'] == true;
        deliveryApplicationStatus.value = status;
        deliveryRejectionReason.value = profile['rejection_reason']?.toString() ?? '';
        isDeliveryPartner.value = status == 'approved' && isVerified;
      } else {
        deliveryProfile.value = null;
        hasAppliedToBeDeliveryPartner.value = false;
        deliveryApplicationStatus.value = '';
        deliveryRejectionReason.value = '';
        isDeliveryPartner.value = false;
      }
    } catch (_) {}
  }

  void _resetRoles() {
    isDeliveryPartner.value = false;
    isSeller.value = false;
    isAdmin.value = false;
    activeRole.value = 'buyer';
    hasAppliedToBeSeller.value = false;
    sellerApplicationStatus.value = '';
    sellerRejectionReason.value = '';
    hasAppliedToBeDeliveryPartner.value = false;
    deliveryApplicationStatus.value = '';
    deliveryRejectionReason.value = '';
    deliveryProfile.value = null;
    pendingOrderCount.value = 0;
    currentUser.value = null;
  }

  /// Refreshes roles explicitly after login, application, or role upgrade
  Future<void> refreshRoles() async {
    await initRoles();
  }

  /// Backward compatibility for any listeners
  void startBackgroundListeners() {
    // In REST architecture, polling or refreshRoles on lifecycle resume replaces continuous Firestore sockets
    refreshRoles();
  }
}
