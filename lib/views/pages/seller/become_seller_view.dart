import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:agri_sell/services/api/upload_api_service.dart';
import 'package:agri_sell/views/widgets/protected_network_image.dart';
import 'package:image_picker/image_picker.dart';
import 'package:agri_sell/services/nominatim_service.dart';
import 'dart:async';
import 'package:url_launcher/url_launcher.dart';
import 'package:latlong2/latlong.dart' as ll;
import 'package:agri_sell/views/widgets/map_picker_widget.dart';
import 'package:get/get.dart';
import 'package:agri_sell/controllers/user_role_controller.dart';
import 'package:agri_sell/services/api/seller_api_service.dart';
import 'package:agri_sell/services/api/auth_api_service.dart';

class BecomeSellerPage extends StatefulWidget {
  const BecomeSellerPage({super.key});

  @override
  State<BecomeSellerPage> createState() => _BecomeSellerPageState();
}

class _BecomeSellerPageState extends State<BecomeSellerPage> {
  final _formKey = GlobalKey<FormState>();
  bool _isLoading = false;
  bool _isEditing = false; // Track if we are editing an existing application
  String? _existingIdProofUrl; // Track previously uploaded document URL

  // Controllers
  final TextEditingController _storeNameController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _roomNoController = TextEditingController();
  final TextEditingController _addressController = TextEditingController();
  final TextEditingController _cityController = TextEditingController();
  final TextEditingController _zipController = TextEditingController();
  final TextEditingController _gstnController = TextEditingController();
  
  // Autocomplete state
  final TextEditingController _searchAddressController = TextEditingController();
  double _lat = 0.0;
  double _lng = 0.0;
  List<PlaceSuggestion> _suggestions = [];
  bool _isSearching = false;
  Timer? _debounce;
  final GlobalKey _searchKey = GlobalKey();
  OverlayEntry? _overlayEntry;

  XFile? _idProofImage;

  String _selectedCategory = 'Grains';
  final List<String> _categories = ['Grains', 'Vegetables', 'Fruits', 'Dairy', 'Organic', 'Spices'];

  String? _selectedState;
  final List<String> _indianStates = [
    'Andhra Pradesh', 'Arunachal Pradesh', 'Assam', 'Bihar', 'Chhattisgarh', 'Goa', 'Gujarat',
    'Haryana', 'Himachal Pradesh', 'Jharkhand', 'Karnataka', 'Kerala', 'Madhya Pradesh',
    'Maharashtra', 'Manipur', 'Meghalaya', 'Mizoram', 'Nagaland', 'Odisha', 'Punjab',
    'Rajasthan', 'Sikkim', 'Tamil Nadu', 'Telangana', 'Tripura', 'Uttar Pradesh',
    'Uttarakhand', 'West Bengal', 'Andaman and Nicobar Islands', 'Chandigarh',
    'Dadra and Nagar Haveli and Daman and Diu', 'Delhi', 'Jammu and Kashmir',
    'Ladakh', 'Lakshadweep', 'Puducherry'
  ];

  @override
  void dispose() {
    _storeNameController.dispose();
    _descriptionController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _roomNoController.dispose();
    _addressController.dispose();
    _cityController.dispose();
    _zipController.dispose();
    _gstnController.dispose();
    _searchAddressController.dispose();
    _debounce?.cancel();
    _removeOverlay();
    super.dispose();
  }

  Future<void> _pickIdProof() async {
    final ImagePicker picker = ImagePicker();
    final XFile? image = await picker.pickImage(source: ImageSource.gallery);
    
    if (image != null) {
      setState(() {
        _idProofImage = image;
        _existingIdProofUrl = null; // Clear existing if new one is picked
      });
    }
  }

  Future<void> _registerAsSeller() async {
    if (!_formKey.currentState!.validate()) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Please fill all required fields correctly. Some errors might be higher up in the form."),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }
    
    if (_idProofImage == null && (_existingIdProofUrl == null || _existingIdProofUrl!.trim().isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("ID Proof is mandatory. Please upload an image."), backgroundColor: Colors.red),
      );
      return;
    }

    final isLoggedIn = await AuthApiService().isLoggedIn();
    if (!isLoggedIn) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please sign in to register as a seller")),
      );
      context.push('/login', extra: '/becomeSeller');
      return;
    }

    setState(() => _isLoading = true);

    try {
      String? idProofUrl = _existingIdProofUrl;
      if (_idProofImage != null) {
        final bytes = await _idProofImage!.readAsBytes();
        idProofUrl = await UploadApiService().uploadKycDocument(
          bytes: bytes,
          fileName: _idProofImage!.name,
          purpose: 'seller_id_proof',
        );

        if (idProofUrl == null || idProofUrl.isEmpty) {
          throw Exception("Failed to upload encrypted ID proof.");
        }
      }

      final sellerData = {
        'business_name': _storeNameController.text.trim(),
        'store_description': _descriptionController.text.trim(),
        'contact_email': _emailController.text.trim(),
        'phone_number': _phoneController.text.trim(),
        'address': {
          'Room No.': _roomNoController.text.trim(),
          'State': _selectedState,
          'city': _cityController.text.trim(),
          'pincode': int.tryParse(_zipController.text.trim()) ?? 0,
          'street': _addressController.text.trim(),
        },
        'category': [_selectedCategory],
        'gstn_id': _gstnController.text.trim(),
        'id_proof_url': idProofUrl ?? '',
        'latitude': _lat,
        'longitude': _lng,
      };

      final wasEditing = _isEditing;
      final success = await SellerApiService().applyAsSeller(sellerData);
      if (success) {
        _isEditing = false;
        await UserRoleController.to.refreshRoles();
        if (mounted) {
          setState(() => _isLoading = false);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                wasEditing
                    ? "Your seller application has been updated successfully."
                    : "Congratulations! Your seller application has been submitted.",
              ),
              backgroundColor: Colors.green,
            ),
          );
          context.go('/');
        }
      } else {
        throw Exception("Failed to submit seller application");
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Error: ${e.toString()}"), backgroundColor: Colors.red),
        );
      }
    }
  }
  
  Future<void> _fillFormWithExistingData() async {
    final isLoggedIn = await AuthApiService().isLoggedIn();
    if (!isLoggedIn) return;

    setState(() => _isLoading = true);
    try {
      final data = await SellerApiService().getSellerProfile();
      if (data != null) {
        _storeNameController.text = data['business_name'] ?? '';
        _descriptionController.text = data['store_description'] ?? '';
        _emailController.text = data['contact_email'] ?? '';
        _phoneController.text = data['phone_number'] ?? '';
        _gstnController.text = data['gstn_id'] ?? '';
        
        final address = data['address'] as Map<String, dynamic>? ?? {};
        _roomNoController.text = (address['Room No.'] ?? address['room_no'] ?? '').toString();
        _addressController.text = (address['street'] ?? '').toString();
        _cityController.text = (address['city'] ?? '').toString();
        final rawPin = (address['pincode'] ?? '').toString();
        _zipController.text = (rawPin == '0') ? '' : rawPin;

        final rawState = (address['State'] ?? address['state'])?.toString().trim() ?? '';
        final matchedState = _indianStates.firstWhere(
          (s) => s.toLowerCase() == rawState.toLowerCase(),
          orElse: () => '',
        );
        _selectedState = matchedState.isNotEmpty ? matchedState : null;

        final cats = data['category'] as List<dynamic>? ?? [];
        if (cats.isNotEmpty) {
          final firstCat = cats.first.toString();
          final matchedCat = _categories.firstWhere(
            (c) => c.toLowerCase() == firstCat.toLowerCase(),
            orElse: () => '',
          );
          if (matchedCat.isNotEmpty) {
            _selectedCategory = matchedCat;
          }
        }

        final latVal = data['latitude'] as num?;
        final lngVal = data['longitude'] as num?;
        if (latVal != null && lngVal != null) {
          _lat = latVal.toDouble();
          _lng = lngVal.toDouble();
        }

        final rawProof = data['id_proof_url']?.toString().trim();
        _existingIdProofUrl = (rawProof != null && rawProof.isNotEmpty) ? rawProof : null;
        if (mounted) {
          setState(() => _isEditing = true);
        }
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error loading data: $e"), backgroundColor: Colors.red),
      );
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _pickOnMap() async {
    final ll.LatLng? result = await showGeneralDialog<ll.LatLng>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Map Picker',
      pageBuilder: (context, _, __) => const MapPickerWidget(),
    );

    if (result != null) {
      setState(() => _isLoading = true);
      final suggestion = await NominatimService.reverseGeocode(result.latitude, result.longitude);
      
      if (mounted) {
        if (suggestion != null) {
          _selectSuggestion(suggestion);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("Location details auto-filled from map!"), backgroundColor: Colors.green),
          );
        } else {
          setState(() {
            _lat = result.latitude;
            _lng = result.longitude;
            _isLoading = false;
          });
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("Location picked, but address details could not be found. Please enter manually.")),
          );
        }
        setState(() => _isLoading = false);
      }
    }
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
        // Always show overlay if search is done, it will handle empty state
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _showOverlay();
        });
      }
    });
  }

  void _selectSuggestion(PlaceSuggestion suggestion) {
    setState(() {
      _lat = suggestion.lat;
      _lng = suggestion.lon;
      _addressController.text = suggestion.road;
      _cityController.text = suggestion.city;
      _zipController.text = suggestion.postcode;

      final matched = _indianStates.firstWhere(
        (s) => s.toLowerCase() == suggestion.state.toLowerCase(),
        orElse: () => '',
      );
      if (matched.isNotEmpty) _selectedState = matched;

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
          constraints: const BoxConstraints(maxHeight: 300),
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
                    return Material(
                      color: Colors.transparent,
                      child: ListTile(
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
                      ),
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

  Widget _buildAddressAutocompleteField() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: OutlinedButton.icon(
            onPressed: _isLoading ? null : _pickOnMap,
            icon: const Icon(Icons.map, size: 20),
            label: const Text("Choose Location on Map"),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(double.infinity, 50),
              side: BorderSide(color: Colors.green.shade700),
              foregroundColor: Colors.green.shade700,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: TextFormField(
              key: _searchKey,
              controller: _searchAddressController,
              onChanged: _onSearchChanged,
              onTap: () {
                if (_suggestions.isNotEmpty) _showOverlay();
              },
              decoration: InputDecoration(
                labelText: "Search Address",
                hintText: "Type famous place, locality, or nearby town...",
                prefixIcon: Icon(Icons.search, color: Colors.green[700]),
                suffixIcon: _isSearching
                    ? const Padding(
                        padding: EdgeInsets.all(12),
                        child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                      )
                    : IconButton(
                        icon: const Icon(Icons.clear, size: 18),
                        onPressed: () {
                          _searchAddressController.clear();
                          _addressController.clear();
                          _cityController.clear();
                          _zipController.clear();
                          setState(() {
                            _suggestions = [];
                            _lat = 0;
                            _lng = 0;
                            _selectedState = null;
                          });
                          _removeOverlay();
                        },
                      ),
                filled: true,
                fillColor: Theme.of(context).cardColor.withOpacity(0.5),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                helperText: 'Tip: For villages, search for a nearby town or famous landmark.',
                helperStyle: const TextStyle(fontSize: 10, color: Colors.blueGrey, fontStyle: FontStyle.italic),
              ),
            ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = MediaQuery.of(context).size.width > 800;
    final roleCtrl = Get.find<UserRoleController>();

    return Obx(() {
      final bool isLoggedIn = (roleCtrl.currentUser.value != null) || FirebaseAuth.instance.currentUser != null;
      if (!isLoggedIn) {
        return _buildUnauthenticatedPrompt(context);
      }

      // Accessing .value directly ensures GetX tracks these variables
      final bool isVerified = roleCtrl.isSeller.value == true;
      final bool hasApplied = roleCtrl.hasAppliedToBeSeller.value == true;
      roleCtrl.sellerApplicationStatus.value;
      roleCtrl.sellerRejectionReason.value;
      
      if (isVerified) {
        return _buildSuccessScreen();
      }

      if (hasApplied && _isEditing == false) {
        // Since we accessed status and reason above, this view will now 
        // reactively rebuild whenever they change in Firestore.
        return _buildStatusScreen(roleCtrl);
      }

      return _buildRegistrationForm(isDesktop);
    });
  }

  Widget _buildUnauthenticatedPrompt(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text("Become a Seller", style: TextStyle(fontWeight: FontWeight.w700)),
        centerTitle: true,
        elevation: 0,
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Colors.green.shade50,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.green.shade100, width: 2),
                ),
                child: Icon(Icons.storefront_outlined, size: 64, color: Colors.green.shade700),
              ),
              const SizedBox(height: 24),
              Text(
                "Sign In to Become a Seller",
                style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Text(
                  "You must be signed in to submit a seller registration, upload produce catalogs, or review your vendor application status.",
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey.shade600, fontSize: 14.5, height: 1.5),
                ),
              ),
              const SizedBox(height: 32),
              ElevatedButton.icon(
                onPressed: () => context.go('/login', extra: '/becomeSeller'),
                icon: const Icon(Icons.login_rounded),
                label: const Text("Sign In Now", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green.shade700,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 16),
                  elevation: 2,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSuccessScreen() {
    return Center(
      child: Container(
        constraints: const BoxConstraints(maxWidth: 500),
        padding: const EdgeInsets.all(32),
        margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 40),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 20)],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: const BoxDecoration(color: Colors.green, shape: BoxShape.circle),
              child: const Icon(Icons.check_circle_outline, size: 60, color: Colors.white),
            ),
            const SizedBox(height: 24),
            const Text(
              "Account Verified!",
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            const Text(
              "Congratulations! You are now a verified seller on Agri Sell. You can start adding products and managing your orders.",
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey, height: 1.5),
            ),
            const SizedBox(height: 32),
            ElevatedButton(
              onPressed: () => context.go('/'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green,
                foregroundColor: Colors.white,
                minimumSize: const Size(double.infinity, 50),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: const Text("Go to Dashboard", style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRegistrationForm(bool isDesktop) {
    return _isLoading 
      ? const Center(child: CircularProgressIndicator())
      : SingleChildScrollView(
        padding: EdgeInsets.symmetric(
          horizontal: isDesktop ? MediaQuery.of(context).size.width * 0.2 : 20,
          vertical: 30,
        ),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_isEditing)
                Padding(
                  padding: const EdgeInsets.only(bottom: 20),
                  child: Row(
                    children: [
                      IconButton(
                        onPressed: () => setState(() => _isEditing = false),
                        icon: const Icon(Icons.arrow_back),
                      ),
                      const Text("Edit Your Application", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    ],
                  ),
                )
              else
                _buildHeader(),
              const SizedBox(height: 32),
              _buildSectionTitle("Store Information"),
              _buildCard([
                _buildTextField(
                  controller: _storeNameController,
                  label: "Store Name",
                  hint: "e.g. Green Valley Farms",
                  icon: Icons.store_outlined,
                  validator: (v) => v!.isEmpty ? "Required" : null,
                ),
                _buildCategoryDropdownField(),
                _buildTextField(
                  controller: _descriptionController,
                  label: "Store Description",
                  hint: "Tell buyers about your products and farm...",
                  icon: Icons.description_outlined,
                  maxLines: 3,
                  validator: (v) => v!.isEmpty ? "Required" : null,
                ),
              ]),
              const SizedBox(height: 24),
              _buildSectionTitle("Contact Details"),
              _buildCard([
                _buildTextField(
                  controller: _emailController,
                  label: "Business Email",
                  hint: "contact@yourfarm.com",
                  icon: Icons.email_outlined,
                  keyboardType: TextInputType.emailAddress,
                  validator: (v) => v!.contains('@') ? null : "Invalid email",
                ),
                _buildTextField(
                  controller: _phoneController,
                  label: "Business Phone",
                  hint: "10-digit mobile number",
                  icon: Icons.phone_outlined,
                  keyboardType: TextInputType.phone,
                  validator: (v) => (v != null && v.length == 10) ? null : "Invalid phone number (10 digits)",
                ),
              ]),
              const SizedBox(height: 24),
              _buildSectionTitle("Verification Documents"),
              _buildCard([
                _buildTextField(
                  controller: _gstnController,
                  label: "GSTN ID (Optional)",
                  hint: "Enter your GST number",
                  icon: Icons.receipt_long_outlined,
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.grey.withOpacity(0.3)),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.badge_outlined, color: Colors.blueGrey, size: 28),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text("Upload ID Proof *", style: TextStyle(fontWeight: FontWeight.bold)),
                            const SizedBox(height: 4),
                            if (_idProofImage != null)
                              Text(
                                _idProofImage!.name,
                                style: const TextStyle(color: Colors.green, fontSize: 13),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              )
                            else if (_existingIdProofUrl != null && _existingIdProofUrl!.isNotEmpty)
                              InkWell(
                                onTap: () => showDialog(
                                  context: context,
                                  builder: (ctx) => Dialog(
                                    child: ConstrainedBox(
                                      constraints: const BoxConstraints(maxWidth: 500, maxHeight: 500),
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          AppBar(
                                            title: const Text("Current ID Proof"),
                                            automaticallyImplyLeading: false,
                                            actions: [
                                              IconButton(
                                                icon: const Icon(Icons.close),
                                                onPressed: () => Navigator.pop(ctx),
                                              ),
                                            ],
                                          ),
                                          Flexible(
                                            child: Padding(
                                              padding: const EdgeInsets.all(12),
                                              child: ProtectedNetworkImage(
                                                url: _existingIdProofUrl!,
                                                fit: BoxFit.contain,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                child: Text(
                                  "View Current ID document ↗",
                                  style: TextStyle(color: Colors.blue[700], fontSize: 13, decoration: TextDecoration.underline),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              )
                            else
                              const Text(
                                "Allowed: JPG, PNG",
                                style: TextStyle(color: Colors.grey, fontSize: 13),
                              ),
                          ],
                        ),
                      ),
                      ElevatedButton(
                        onPressed: _pickIdProof,
                        child: Text(_idProofImage != null ? "Change" : "Upload"),
                      ),
                    ],
                  ),
                ),
                if (_isEditing)
                  const Padding(
                    padding: EdgeInsets.only(top: 8.0),
                    child: Text("Note: You don't need to re-upload if your current document is correct.", style: TextStyle(fontSize: 11, color: Colors.grey, fontStyle: FontStyle.italic)),
                  ),
              ]),
              const SizedBox(height: 24),
              _buildSectionTitle("Business Address"),
              _buildCard([
                _buildAddressAutocompleteField(),
                if (_addressController.text.isNotEmpty && _lat != 0.0)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: InkWell(
                      onTap: () async {
                        final Uri url = Uri.parse('https://www.google.com/maps?q=$_lat,$_lng');
                        if (await canLaunchUrl(url)) {
                          await launchUrl(url);
                        }
                      },
                      child: Row(
                        children: [
                          Icon(Icons.map_outlined, color: Colors.blue[700], size: 18),
                          const SizedBox(width: 6),
                          Text('Verify on Google Maps',
                              style: TextStyle(color: Colors.blue[700], fontSize: 13,
                                  decoration: TextDecoration.underline)),
                        ],
                      ),
                    ),
                  ),
                _buildTextField(
                  controller: _roomNoController,
                  label: "Room No. / Flat No.",
                  hint: "e.g. A-101",
                  icon: Icons.meeting_room_outlined,
                  validator: (v) => v!.isEmpty ? "Required" : null,
                ),
                _buildTextField(
                  controller: _addressController,
                  label: "Street Address",
                  hint: "Auto-filled from search",
                  icon: Icons.location_on_outlined,
                  validator: (v) => v!.isEmpty ? "Required" : null,
                ),
                if (isDesktop)
                  Row(
                    children: [
                      Expanded(
                        child: _buildTextField(
                          controller: _cityController,
                          label: "City",
                          validator: (v) => v!.isEmpty ? "Required" : null,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildStateDropdownField(),
                      ),
                    ],
                  )
                else ...[
                  _buildTextField(
                    controller: _cityController,
                    label: "City",
                    validator: (v) => v!.isEmpty ? "Required" : null,
                  ),
                  _buildStateDropdownField(),
                ],
                _buildTextField(
                  controller: _zipController,
                  label: "Pincode",
                  keyboardType: TextInputType.number,
                  validator: (v) => (v != null && v.length == 6) ? null : "Invalid pincode",
                ),
              ]),
              const SizedBox(height: 40),
              SizedBox(
                width: double.infinity,
                height: 55,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _registerAsSeller,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green[700],
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    elevation: 2,
                  ),
                  child: _isLoading
                      ? const CircularProgressIndicator(color: Colors.white)
                      : Text(
                          _isEditing ? "Update Application" : "Register as Seller",
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                        ),
                ),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      );
  }

  Widget _buildStatusScreen(UserRoleController roleCtrl) {
    final status = roleCtrl.sellerApplicationStatus.value;
    final isRejected = status == 'rejected';

    return Center(
      child: Container(
        constraints: const BoxConstraints(maxWidth: 500),
        padding: const EdgeInsets.all(32),
        margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 40),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 20)],
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: isRejected ? Colors.red.shade50 : Colors.blue.shade50,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  isRejected ? Icons.error_outline_rounded : Icons.hourglass_top_rounded,
                  size: 60,
                  color: isRejected ? Colors.red : Colors.blue,
                ),
              ),
              const SizedBox(height: 24),
              Text(
                isRejected ? "Application Rejected" : "Application Under Review",
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              Text(
                isRejected
                    ? "Unfortunately, your application was not approved by our verification team."
                    : "We've received your application! Our team is currently verifying your documents. This usually takes 24-48 hours.",
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey.shade600, height: 1.5),
              ),
              if (isRejected) ...[
                const SizedBox(height: 24),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.red.shade100),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        "REASON FOR REJECTION:",
                        style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.blueGrey),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        roleCtrl.sellerRejectionReason.value.isNotEmpty
                            ? roleCtrl.sellerRejectionReason.value
                            : "Please contact support for more information.",
                        style: const TextStyle(fontSize: 14, color: Colors.red),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 32),
                ElevatedButton.icon(
                  onPressed: () {
                    // Switch to edit mode instead of deleting the document
                    _fillFormWithExistingData();
                  },
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text("Update & Re-Apply"),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(double.infinity, 50),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ] else ...[
                const SizedBox(height: 32),
                ElevatedButton.icon(
                  onPressed: _isLoading ? null : _fillFormWithExistingData,
                  icon: const Icon(Icons.edit_note_rounded),
                  label: const Text("View & Edit Application"),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blue.shade600,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(double.infinity, 50),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () => context.go('/'),
                  icon: const Icon(Icons.home_outlined),
                  label: const Text("Back to Home"),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(double.infinity, 45),
                  ),
                ),
                const SizedBox(height: 24),
                const Divider(),
                const SizedBox(height: 12),
                const Text("Checking for updates...", style: TextStyle(fontSize: 11, color: Colors.grey, fontStyle: FontStyle.italic)),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          "Grow Your Business with Agri-Sell",
          style: TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.bold,
            color: theme.brightness == Brightness.dark ? Colors.green[400] : Colors.green[900],
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          "Join thousands of farmers and sellers reaching customers directly.",
          style: theme.textTheme.bodyMedium,
        ),
      ],
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 12),
      child: Text(
        title.toUpperCase(),
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.bold,
          color: Colors.green,
          letterSpacing: 1.2,
        ),
      ),
    );
  }

  Widget _buildCard(List<Widget> children) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(children: children),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    String? hint,
    IconData? icon,
    int maxLines = 1,
    TextInputType keyboardType = TextInputType.text,
    String? Function(String?)? validator,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextFormField(
        controller: controller,
        maxLines: maxLines,
        keyboardType: keyboardType,
        validator: validator,
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          prefixIcon: icon != null ? Icon(icon, color: Colors.green[700]) : null,
          filled: true,
          fillColor: Theme.of(context).cardColor.withOpacity(0.5),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        ),
      ),
    );
  }

  Widget _buildCategoryDropdownField() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: DropdownButtonFormField<String>(
        value: _selectedCategory,
        decoration: InputDecoration(
          labelText: "Store Category",
          prefixIcon: Icon(Icons.category_outlined, color: Colors.green[700]),
          filled: true,
          fillColor: Theme.of(context).cardColor.withOpacity(0.5),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
        items: _categories.map((cat) => DropdownMenuItem(value: cat, child: Text(cat))).toList(),
        onChanged: (v) => setState(() => _selectedCategory = v!),
      ),
    );
  }

  Widget _buildStateDropdownField() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: DropdownButtonFormField<String>(
        value: _selectedState,
        isExpanded: true,
        decoration: InputDecoration(
          labelText: "State",
          filled: true,
          fillColor: Theme.of(context).cardColor.withOpacity(0.5),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        ),
        hint: const Text("Select State"),
        items: _indianStates.map((state) => DropdownMenuItem(value: state, child: Text(state))).toList(),
        onChanged: (v) => setState(() => _selectedState = v!),
        validator: (v) => v == null ? "Required" : null,
      ),
    );
  }
}
