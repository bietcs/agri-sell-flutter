import 'package:agri_sell/controllers/cart/cart_controller.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:agri_sell/services/nominatim_service.dart';
import 'dart:async';
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:agri_sell/services/api/order_api_service.dart';
import 'package:agri_sell/controllers/user_role_controller.dart';

class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key});

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  int _currentStep = 0;
  String _paymentMethod = 'UPI';
  bool _isLoadingAddress = false;
  
  late double _distanceKm;
  final double _platformCharge = 10.0;
  // Dynamic shipping from controller
  
  // Address Controllers
  final _fullNameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _streetController = TextEditingController();
  final _villageCityController = TextEditingController();
  String? _selectedState;          // Replaces text controller for state
  final _pinCodeController = TextEditingController();
  final _countryController = TextEditingController(text: 'India');

  // Autocomplete state
  final TextEditingController _searchAddressController = TextEditingController();
  List<PlaceSuggestion> _suggestions = [];
  bool _isSearching = false;
  Timer? _debounce;
  final GlobalKey _searchKey = GlobalKey();
  OverlayEntry? _overlayEntry;

  static const List<String> _indianStates = [
    'Andhra Pradesh', 'Arunachal Pradesh', 'Assam', 'Bihar', 'Chhattisgarh',
    'Goa', 'Gujarat', 'Haryana', 'Himachal Pradesh', 'Jharkhand', 'Karnataka',
    'Kerala', 'Madhya Pradesh', 'Maharashtra', 'Manipur', 'Meghalaya',
    'Mizoram', 'Nagaland', 'Odisha', 'Punjab', 'Rajasthan', 'Sikkim',
    'Tamil Nadu', 'Telangana', 'Tripura', 'Uttar Pradesh', 'Uttarakhand',
    'West Bengal',
    // Union Territories
    'Andaman and Nicobar Islands', 'Chandigarh',
    'Dadra and Nagar Haveli and Daman and Diu', 'Delhi (NCT)',
    'Jammu and Kashmir', 'Ladakh', 'Lakshadweep', 'Puducherry',
  ];

  final _addressFormKey = GlobalKey<FormState>();

  @override
  void initState() {
    super.initState();
    _distanceKm = (DateTime.now().millisecond % 9 + 3).toDouble(); // Dynamic mock distance: 3-11 KM
    _loadSavedAddress();
  }

  Future<void> _loadSavedAddress() async {
    setState(() => _isLoadingAddress = true);
    try {
      Map<String, dynamic>? saved;

      // 1. On native targets, try local cache in SharedPreferences first (never persist PII in Web localStorage)
      if (!kIsWeb) {
        try {
          final prefs = await SharedPreferences.getInstance();
          final raw = prefs.getString('savedAddress') ?? prefs.getString('saved_address');
          if (raw != null && raw.isNotEmpty) {
            final decoded = jsonDecode(raw);
            if (decoded is Map) {
              saved = Map<String, dynamic>.from(decoded);
            }
          }
        } catch (_) {}
      }

      // 2. Try Firestore user profile if authenticated via Firebase
      final user = FirebaseAuth.instance.currentUser;
      if (saved == null && user != null) {
        try {
          final doc = await FirebaseFirestore.instance.collection('users').doc(user.uid).get();
          final data = doc.data();
          if (data != null) {
            final s = data['savedAddress'] ?? data['saved_address'] ?? data['shippingAddress'] ?? data['address'];
            if (s is Map) {
              saved = Map<String, dynamic>.from(s);
            }
          }
        } catch (_) {}
      }

      // 3. Fallback: Retrieve previous address from buyer's most recent order (Reorder support!)
      if (saved == null) {
        try {
          final orders = await OrderApiService().getBuyerOrders();
          if (orders.isNotEmpty) {
            final latest = orders.first;
            final prevAddr = latest['addressMap'] ?? latest['shippingAddress'] ?? latest['shipping_address'];
            if (prevAddr is Map) {
              saved = Map<String, dynamic>.from(prevAddr);
            }
          }
        } catch (_) {}
      }

      // 4. Fallback: Check user role profile for name/phone/address
      if (saved == null) {
        try {
          final roleCtrl = Get.find<UserRoleController>();
          final apiUser = roleCtrl.currentUser.value;
          if (apiUser != null) {
            final addr = apiUser['address'] ?? apiUser['shippingAddress'];
            if (addr is Map) {
              saved = Map<String, dynamic>.from(addr);
            } else if (mounted) {
              if (_fullNameController.text.isEmpty && (apiUser['full_name'] != null || apiUser['name'] != null)) {
                _fullNameController.text = (apiUser['full_name'] ?? apiUser['name'] ?? '').toString();
              }
              if (_phoneController.text.isEmpty && apiUser['phone'] != null) {
                _phoneController.text = apiUser['phone'].toString();
              }
            }
          }
        } catch (_) {}
      }

      if (saved != null && mounted) {
        _populateSavedAddress(saved);
      }
    } catch (e) {
      debugPrint("Error loading saved address: $e");
    } finally {
      if (mounted) setState(() => _isLoadingAddress = false);
    }
  }

  void _populateSavedAddress(Map<String, dynamic> saved) {
    _fullNameController.text = (saved['fullName'] ?? saved['full_name'] ?? saved['name'] ?? '').toString();
    _phoneController.text = (saved['phone'] ?? saved['phoneNumber'] ?? saved['phone_number'] ?? '').toString();
    _streetController.text = (saved['street'] ?? saved['streetAddress'] ?? saved['address'] ?? '').toString();
    _villageCityController.text = (saved['city'] ?? saved['village'] ?? '').toString();

    final savedState = (saved['state'] ?? '').toString().trim();
    if (savedState.isNotEmpty) {
      if (_indianStates.contains(savedState)) {
        _selectedState = savedState;
      } else {
        _indianStates.add(savedState);
        _selectedState = savedState;
      }
    }

    _pinCodeController.text = (saved['pinCode'] ?? saved['pincode'] ?? saved['postalCode'] ?? '').toString();
    _countryController.text = (saved['country'] ?? 'India').toString();

    if (_streetController.text.isNotEmpty || _villageCityController.text.isNotEmpty) {
      _searchAddressController.text = _formattedAddress;
    }
  }

  @override
  void dispose() {
    _fullNameController.dispose();
    _phoneController.dispose();
    _streetController.dispose();
    _villageCityController.dispose();
    // _selectedState is a String, no dispose needed
    _pinCodeController.dispose();
    _countryController.dispose();
    _searchAddressController.dispose();
    _debounce?.cancel();
    _removeOverlay();
    super.dispose();
  }

  void _onSearchChanged(String query) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 600), () async {
      if (query.length < 3) {
        setState(() => _suggestions = []);
        _removeOverlay();
        return;
      }
      setState(() => _isSearching = true);
      final results = await NominatimService.searchPlaces(query);
      if (mounted) {
        setState(() {
          _suggestions = results;
          _isSearching = false;
        });
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _showOverlay();
        });
      }
    });
  }

  void _selectSuggestion(PlaceSuggestion suggestion) {
    setState(() {
      _streetController.text = suggestion.road;
      _villageCityController.text = suggestion.city;
      _pinCodeController.text = suggestion.postcode;

      final matched = _indianStates.firstWhere(
        (s) => s.toLowerCase() == suggestion.state.toLowerCase(),
        orElse: () => '',
      );
      if (matched.isNotEmpty) {
        _selectedState = matched;
        // Trigger shipping charge update
        Get.find<CartController>().updateShippingCharge(matched);
      }

      _searchAddressController.text = suggestion.displayName.split(',').take(3).join(',');
      _suggestions = [];
    });
    _removeOverlay();
  }

  void _showOverlay() {
    _removeOverlay();
    final RenderBox? renderBox = _searchKey.currentContext?.findRenderObject() as RenderBox?;
    if (renderBox == null || !renderBox.hasSize) return;

    final size = renderBox.size;
    final RenderBox? overlay = Overlay.of(context).context.findRenderObject() as RenderBox?;
    final offset = renderBox.localToGlobal(Offset.zero, ancestor: overlay);

    _overlayEntry = OverlayEntry(
      builder: (ctx) => Positioned(
        left: offset.dx,
        top: offset.dy + size.height + 5,
        width: size.width,
        child: Container(
          constraints: const BoxConstraints(maxHeight: 250),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 10, spreadRadius: 2)],
          ),
          child: _suggestions.isEmpty
              ? const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text("No suggestions found. Try a landmark or town.", style: TextStyle(color: Colors.grey)),
                )
              : ListView.separated(
                  padding: EdgeInsets.zero,
                  shrinkWrap: true,
                  itemCount: _suggestions.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (_, i) {
                    final s = _suggestions[i];
                    return ListTile(
                      dense: true,
                      leading: const Icon(Icons.location_pin, color: Colors.green, size: 20),
                      title: Text(
                        s.displayName.split(',').take(3).join(', '),
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        '${s.city}, ${s.state} ${s.postcode}',
                        style: const TextStyle(fontSize: 11),
                      ),
                      onTap: () => _selectSuggestion(s),
                    );
                  },
                ),
        ),
      ),
    );
    Overlay.of(context).insert(_overlayEntry!);
  }

  void _removeOverlay() {
    _overlayEntry?.remove();
    _overlayEntry = null;
  }

  String get _formattedAddress {
    return "${_fullNameController.text.trim()} (${_phoneController.text.trim()})\n"
           "${_streetController.text.trim()}, ${_villageCityController.text.trim()}\n"
           "${_selectedState ?? ''}, ${_countryController.text.trim()} - ${_pinCodeController.text.trim()}";
  }

  bool _validateAddress() {
    if (_addressFormKey.currentState?.validate() ?? false) {
      return true;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final CartController cartCtrl = Get.find<CartController>();
    final theme = Theme.of(context);

    // If step is out of bounds due to fast clicking, cap it
    if (_currentStep < 0) _currentStep = 0;
    if (_currentStep > 2) _currentStep = 2;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text("Checkout", style: TextStyle(fontWeight: FontWeight.w700)),
        centerTitle: true,
        elevation: 0,
      ),
      body: Stepper(
        type: StepperType.horizontal,
        elevation: 0,
        currentStep: _currentStep,
        controlsBuilder: (context, details) {
          final isLastStep = _currentStep == 2;
          return Padding(
            padding: const EdgeInsets.only(top: 30.0),
            child: Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    onPressed: () {
                      if (_currentStep == 0) {
                        if (!_validateAddress()) return;
                      }
                      
                      if (isLastStep) {
                        _handlePlaceOrder();
                      } else {
                        details.onStepContinue!();
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green.shade600,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      elevation: 0,
                    ),
                    child: Text(
                      isLastStep ? "Place Order" : "Continue",
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
                    ),
                  ),
                ),
                if (_currentStep > 0) ...[
                  const SizedBox(width: 16),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: details.onStepCancel,
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        side: BorderSide(color: theme.dividerColor),
                      ),
                      child: Text("Back", style: TextStyle(fontSize: 16, color: theme.colorScheme.onSurface.withValues(alpha: 0.7), fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              ],
            ),
          );
        },
        onStepContinue: () {
          if (_currentStep < 2) setState(() => _currentStep += 1);
        },
        onStepCancel: () {
          if (_currentStep > 0) setState(() => _currentStep -= 1);
        },
        steps: [
          // STEP 1: DELIVERY ADDRESS
          Step(
            title: const Text("Address"),
            isActive: _currentStep >= 0,
            state: _currentStep > 0 ? StepState.complete : StepState.indexed,
            content: _isLoadingAddress
              ? const Padding(
                  padding: EdgeInsets.symmetric(vertical: 40),
                  child: Center(child: CircularProgressIndicator(color: Colors.green)),
                )
              : Form(
                  key: _addressFormKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.location_on, color: Colors.green, size: 20),
                          const SizedBox(width: 8),
                          const Text("Shipping Details", style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text("We'll save this for your next order", style: TextStyle(fontSize: 12, color: Colors.grey.shade500)),
                      const SizedBox(height: 20),
                      _buildTextField(_fullNameController, "Full Name", Icons.person, "Enter your full name"),
                      const SizedBox(height: 16),
                      _buildTextField(_phoneController, "Phone Number", Icons.phone, "Enter your phone number", keyboardType: TextInputType.phone),
                      const SizedBox(height: 16),
                      _buildAddressAutocompleteField(),
                      const SizedBox(height: 16),
                      _buildTextField(_streetController, "House No. / Street", Icons.home, "Enter house no. & street"),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(child: _buildTextField(_villageCityController, "Village / City", Icons.location_city, "Village or City")),
                          const SizedBox(width: 16),
                          Expanded(child: _buildTextField(_pinCodeController, "PIN Code", Icons.pin_drop, "PIN Code", keyboardType: TextInputType.number)),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              value: _selectedState,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'State',
                                prefixIcon: Icon(Icons.map_outlined),
                              ),
                              hint: const Text('Select State'),
                              validator: (v) => v == null || v.isEmpty ? 'Required' : null,
                              items: _indianStates.map((state) => DropdownMenuItem(
                                value: state,
                                child: Text(state, overflow: TextOverflow.ellipsis),
                              )).toList(),
                              onChanged: (val) {
                                if (val != null) {
                                  setState(() => _selectedState = val);
                                  cartCtrl.updateShippingCharge(val);
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(child: _buildTextField(_countryController, "Country", Icons.flag, "Country")),
                        ],
                      ),
                    ],
                  ),
                ),
          ),

          // STEP 2: PAYMENT METHOD
          Step(
            title: const Text("Payment"),
            isActive: _currentStep >= 1,
            state: _currentStep > 1 ? StepState.complete : StepState.indexed,
            content: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text("Select Payment Method", style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                const SizedBox(height: 20),
                _buildPaymentOption(
                  title: "UPI (GPay, PhonePe, Paytm)",
                  subtitle: "Fast and secure payments via UPI",
                  value: 'UPI',
                  icon: Icons.account_balance_wallet,
                ),
                const SizedBox(height: 12),
                _buildPaymentOption(
                  title: "Credit / Debit Card",
                  subtitle: "Visa, MasterCard, RuPay",
                  value: 'Card',
                  icon: Icons.credit_card,
                ),
                const SizedBox(height: 12),
                _buildPaymentOption(
                  title: "Cash on Delivery (COD)",
                  subtitle: "Pay when you receive the order",
                  value: 'COD',
                  icon: Icons.local_shipping,
                ),
              ],
            ),
          ),

          // STEP 3: CONFIRMATION
          Step(
            title: const Text("Review"),
            isActive: _currentStep >= 2,
            content: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "Order Summary",
                  style: GoogleFonts.outfit(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 20),
                
                // Total Amount Card
                Obx(() {
                  final devCharge = cartCtrl.deliveryCharge.value;
                  final subtotal = cartCtrl.subtotalAmount;
                  final total = cartCtrl.totalAmount + _platformCharge; // Platform fee is separate from delivery

                  return Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary.withValues(alpha: 0.05),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: theme.colorScheme.primary.withValues(alpha: 0.1)),
                    ),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              "Subtotal",
                              style: GoogleFonts.outfit(
                                fontSize: 15,
                                color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                              ),
                            ),
                            Text(
                              "₹${subtotal.toStringAsFixed(2)}",
                              style: GoogleFonts.outfit(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              "Shipping Charges",
                              style: GoogleFonts.outfit(
                                fontSize: 15,
                                color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                              ),
                            ),
                            Text(
                              "₹${devCharge.toStringAsFixed(2)}",
                              style: GoogleFonts.outfit(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: theme.colorScheme.primary,
                              ),
                            ),
                          ],
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              "Platform Fee",
                              style: GoogleFonts.outfit(
                                fontSize: 15,
                                color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                              ),
                            ),
                            Text(
                              "₹${_platformCharge.toStringAsFixed(2)}",
                              style: GoogleFonts.outfit(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: theme.colorScheme.primary,
                              ),
                            ),
                          ],
                        ),
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 16),
                          child: Divider(height: 1),
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              "Total Amount",
                              style: GoogleFonts.outfit(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              "₹${total.toStringAsFixed(2)}",
                              style: GoogleFonts.outfit(
                                fontSize: 24,
                                fontWeight: FontWeight.w800,
                                color: theme.colorScheme.primary,
                                letterSpacing: -0.5,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                }),
                const SizedBox(height: 24),

                // Deliver To
                const Text("Deliver To", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.grey)),
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: theme.cardColor,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: theme.dividerColor),
                  ),
                  child: Text(
                    _currentStep == 2 ? _formattedAddress : "Address not complete", 
                    style: const TextStyle(fontSize: 15, height: 1.5)
                  ),
                ),
                const SizedBox(height: 20),

                // Payment Method
                const Text("Payment Method", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.grey)),
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: theme.cardColor,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: theme.dividerColor),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        _paymentMethod == 'UPI' ? Icons.account_balance_wallet : 
                        _paymentMethod == 'Card' ? Icons.credit_card : Icons.local_shipping,
                        color: theme.colorScheme.primary,
                      ),
                      const SizedBox(width: 12),
                      Text(
                        _paymentMethod == 'UPI' ? "UPI (GPay/PhonePe)" : 
                        _paymentMethod == 'Card' ? "Credit/Debit Card" : "Cash on Delivery", 
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAddressAutocompleteField() {
    return TextFormField(
      key: _searchKey,
      controller: _searchAddressController,
      onChanged: _onSearchChanged,
      onTap: () {
        if (_suggestions.isNotEmpty) _showOverlay();
      },
      decoration: InputDecoration(
        labelText: "Search Location",
        hintText: "Type famous place, locality, or town...",
        prefixIcon: const Icon(Icons.search),
        suffixIcon: _isSearching
            ? const Padding(
                padding: EdgeInsets.all(12),
                child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
              )
            : IconButton(
                icon: const Icon(Icons.clear, size: 18),
                onPressed: () {
                  _searchAddressController.clear();
                  _streetController.clear();
                  _villageCityController.clear();
                  _pinCodeController.clear();
                  setState(() {
                    _suggestions = [];
                    _selectedState = null;
                  });
                  _removeOverlay();
                },
              ),
        helperText: 'Auto-fills address for quicker checkout.',
        helperStyle: const TextStyle(fontSize: 10, color: Colors.blueGrey, fontStyle: FontStyle.italic),
      ),
    );
  }

  Widget _buildTextField(TextEditingController controller, String label, IconData icon, String hint, {TextInputType keyboardType = TextInputType.text}) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      validator: (value) => value == null || value.trim().isEmpty ? "Required" : null,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: Icon(icon),
        // Inherits border, fill color, focus colors from InputDecorationTheme in AppTheme
      ),
    );
  }

  Widget _buildPaymentOption({required String title, required String subtitle, required String value, required IconData icon}) {
    final isSelected = _paymentMethod == value;
    return Builder(builder: (context) {
      final theme = Theme.of(context);
      return GestureDetector(
        onTap: () => setState(() => _paymentMethod = value),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: isSelected ? theme.colorScheme.primary.withValues(alpha: 0.08) : theme.cardColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isSelected ? theme.colorScheme.primary.withValues(alpha: 0.6) : theme.dividerColor,
              width: isSelected ? 2 : 1,
            ),
            boxShadow: isSelected
                ? [BoxShadow(color: theme.colorScheme.primary.withValues(alpha: 0.08), blurRadius: 10, offset: const Offset(0, 4))]
                : [],
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isSelected ? theme.colorScheme.primary.withValues(alpha: 0.15) : theme.colorScheme.onSurface.withValues(alpha: 0.06),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: isSelected ? theme.colorScheme.primary : theme.colorScheme.onSurface.withValues(alpha: 0.5)),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: isSelected ? theme.colorScheme.primary : theme.colorScheme.onSurface)),
                    const SizedBox(height: 4),
                    Text(subtitle, style: TextStyle(fontSize: 13, color: theme.colorScheme.onSurface.withValues(alpha: 0.55))),
                  ],
                ),
              ),
              Radio<String>(
                value: value,
                groupValue: _paymentMethod,
                onChanged: (val) => setState(() => _paymentMethod = val!),
                activeColor: theme.colorScheme.primary,
              ),
            ],
          ),
        ),
      );
    });
  }

  void _handlePlaceOrder() async {
    final cartCtrl = Get.find<CartController>();

    // Build a structured address map for Firestore
    final addressMap = {
      'fullName': _fullNameController.text.trim(),
      'phone': _phoneController.text.trim(),
      'street': _streetController.text.trim(),
      'city': _villageCityController.text.trim(),
      'state': _selectedState ?? '',
      'pinCode': _pinCodeController.text.trim(),
      'country': _countryController.text.trim(),
    };

    // Save to SharedPreferences only on native targets (avoid PII in browser localStorage)
    if (!kIsWeb) {
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('savedAddress', jsonEncode(addressMap));
      } catch (_) {}
    }

    // Save to Firestore user profile if authenticated
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      try {
        await FirebaseFirestore.instance.collection('users').doc(user.uid).set(
          {'savedAddress': addressMap},
          SetOptions(merge: true),
        );
      } catch (_) {}
    }

    // Show loading indicator
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(
        child: SizedBox(
          width: 300,
          child: Card(
            shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(16))),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: const [
                  CircularProgressIndicator(color: Colors.green),
                  SizedBox(height: 16),
                  Text("Placing your order...", style: TextStyle(fontWeight: FontWeight.w600)),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    bool success = await cartCtrl.placeOrder(
      addressMap: addressMap,
      paymentMethod: _paymentMethod,
      totalAmount: cartCtrl.totalAmount + _platformCharge, 
      customDistance: 5.0, // Mock distance for order doc
      customPlatformCharge: _platformCharge,
    );

    if (mounted) {
      // Safely close the dialog
      if (context.canPop()) {
        context.pop(); 
      }

      // Briefly wait for the pop dialog animation to clear the navigator lock
      await Future.delayed(const Duration(milliseconds: 150));

      if (!mounted) return;

      if (success) {
        context.go('/order-success');
      } else {
        final errMsg = cartCtrl.lastOrderError ?? "Failed to place order. Please try again.";
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(children: [
              const Icon(Icons.error_outline, color: Colors.white),
              const SizedBox(width: 8),
              Expanded(child: Text(errMsg)),
            ]),
            backgroundColor: Colors.red.shade700,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        );
      }
    }
  }
}