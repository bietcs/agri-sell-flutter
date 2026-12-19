import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:file_picker/file_picker.dart';
import 'package:agri_sell/services/api/upload_api_service.dart';
import 'package:agri_sell/services/nominatim_service.dart';
import 'dart:async';
import 'package:url_launcher/url_launcher.dart';
import 'package:agri_sell/services/api/delivery_api_service.dart';
import 'package:agri_sell/services/api/auth_api_service.dart';
import 'package:agri_sell/controllers/user_role_controller.dart';
import 'package:get/get.dart';
import 'package:firebase_auth/firebase_auth.dart';

class BecomeDeliveryPartnerPage extends StatefulWidget {
  const BecomeDeliveryPartnerPage({super.key});

  @override
  State<BecomeDeliveryPartnerPage> createState() => _BecomeDeliveryPartnerPageState();
}

class _BecomeDeliveryPartnerPageState extends State<BecomeDeliveryPartnerPage> {
  final _formKey = GlobalKey<FormState>();
  bool _isLoading = false;
  bool _isEditing = false;
  String? _existingLicenseProofUrl;

  // Controllers
  final TextEditingController _fullNameController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _vehicleRegController = TextEditingController();
  final TextEditingController _licenseController = TextEditingController();
  final TextEditingController _addressController = TextEditingController();
  final TextEditingController _cityController = TextEditingController();
  final TextEditingController _zipController = TextEditingController();

  // Autocomplete state
  final TextEditingController _searchAddressController = TextEditingController();
  double _lat = 0.0;
  double _lng = 0.0;
  List<PlaceSuggestion> _suggestions = [];
  bool _isSearching = false;
  Timer? _debounce;
  final GlobalKey _searchKey = GlobalKey();
  OverlayEntry? _overlayEntry;

  PlatformFile? _licenseProofFile;

  String _selectedVehicle = 'Bike/Scooter';
  final List<String> _vehicles = ['Bike/Scooter', 'Cycle', 'Auto Rickshaw', 'Mini Truck', 'Other'];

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
    _fullNameController.dispose();
    _phoneController.dispose();
    _vehicleRegController.dispose();
    _licenseController.dispose();
    _addressController.dispose();
    _cityController.dispose();
    _zipController.dispose();
    _searchAddressController.dispose();
    _debounce?.cancel();
    _removeOverlay();
    super.dispose();
  }

  Future<void> _pickLicenseProof() async {
    FilePickerResult? result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['jpg', 'jpeg', 'png', 'webp'],
      withData: true,
    );
    if (result != null) {
      setState(() {
        _licenseProofFile = result.files.first;
      });
    }
  }

  Future<void> _registerAsDeliveryPartner() async {
    if (!_formKey.currentState!.validate()) return;
    
    // Only enforce license upload if it's a motorized vehicle requiring license
    if (_selectedVehicle != 'Cycle' &&
        _licenseProofFile == null &&
        (_existingLicenseProofUrl == null || _existingLicenseProofUrl!.isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Driving License Proof is mandatory. Please upload document."),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final isLoggedIn = await AuthApiService().isLoggedIn();
    if (!isLoggedIn) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please sign in to apply as a Delivery Partner")),
      );
      context.push('/login', extra: '/becomeDeliveryPartner');
      return;
    }

    setState(() => _isLoading = true);

    try {
      String? licenseProofUrl = _existingLicenseProofUrl;
      if (_selectedVehicle != 'Cycle' && _licenseProofFile != null && _licenseProofFile!.bytes != null) {
        final currentUser = await AuthApiService().getCurrentUser();
        final userId = currentUser?['id'] ?? 'user';
        final ext = _licenseProofFile!.extension ?? 'jpg';
        final fileName = 'license_proof_${userId}_${DateTime.now().millisecondsSinceEpoch}.$ext';
        
        licenseProofUrl = await UploadApiService().uploadKycDocument(
          bytes: _licenseProofFile!.bytes!,
          fileName: fileName,
          purpose: 'driver_license',
        );
      }

      if (_selectedVehicle != 'Cycle' && (licenseProofUrl == null || licenseProofUrl.isEmpty)) {
        throw Exception("Failed to upload driving license proof. Please verify the image file and try again.");
      }

      final partnerData = {
        'full_name': _fullNameController.text.trim(),
        'phone_number': _phoneController.text.trim(),
        'vehicle_type': _selectedVehicle,
        'vehicle_registration': _vehicleRegController.text.trim().toUpperCase(),
        'driving_license': _licenseController.text.trim().toUpperCase(),
        'driving_license_url': licenseProofUrl ?? '',
        'address': {
          'street': _addressController.text.trim(),
          'city': _cityController.text.trim(),
          'state': _selectedState,
          'pincode': int.tryParse(_zipController.text.trim()) ?? 0,
        },
        'latitude': _lat,
        'longitude': _lng,
      };

      // Submit application via Go API
      final success = await DeliveryApiService().applyAsDeliveryPartner(partnerData);
      if (!success) {
        throw Exception("Failed to submit delivery partner application. Please verify details and try again.");
      }
      _isEditing = false;
      await UserRoleController.to.refreshRoles();

      if (mounted) {
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (ctx) => AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: const Row(
              children: [
                Icon(Icons.check_circle, color: Colors.green, size: 28),
                SizedBox(width: 8),
                Flexible(
                  child: Text("Application Submitted", overflow: TextOverflow.ellipsis),
                ),
              ],
            ),
            content: const SizedBox(
              width: 400,
              child: Text("Your application to become a Delivery Partner has been submitted successfully.\n\nYour status is pending for document verification. Once an admin verifies your documents, you can take up delivery requests."),
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  context.go('/');
                },
                child: const Text("Go to Home", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.green)),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Error: ${e.toString()}"), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) {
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
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextFormField(
        key: _searchKey,
        controller: _searchAddressController,
        onChanged: _onSearchChanged,
        onTap: () {
          if (_suggestions.isNotEmpty) _showOverlay();
        },
        decoration: InputDecoration(
          labelText: "Delivery Base Area",
          hintText: "Type famous place, locality, or town...",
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
          helperText: 'For villages, search for a nearby town or landmark.',
          helperStyle: const TextStyle(fontSize: 10, color: Colors.blueGrey, fontStyle: FontStyle.italic),
        ),
      ),
    );
  }

  void _fillFormFromExistingProfile(UserRoleController roleCtrl) {
    final data = roleCtrl.deliveryProfile.value;
    if (data == null) return;

    _fullNameController.text = (data['full_name'] ?? '').toString();
    _phoneController.text = (data['phone_number'] ?? '').toString();
    final vehicle = (data['vehicle_type'] ?? '').toString();
    if (_vehicles.contains(vehicle)) {
      _selectedVehicle = vehicle;
    }
    _vehicleRegController.text = (data['vehicle_registration'] ?? '').toString();
    _licenseController.text = (data['driving_license'] ?? '').toString();
    _existingLicenseProofUrl = data['driving_license_url']?.toString();

    final address = data['address'];
    if (address is Map) {
      _addressController.text = (address['street'] ?? '').toString();
      _cityController.text = (address['city'] ?? '').toString();
      _zipController.text = (address['pincode'] ?? '').toString();
      final stateVal = (address['state'] ?? address['State'])?.toString();
      if (stateVal != null && _indianStates.contains(stateVal)) {
        _selectedState = stateVal;
      }
    }

    final latVal = data['latitude'] as num?;
    final lngVal = data['longitude'] as num?;
    if (latVal != null && lngVal != null) {
      _lat = latVal.toDouble();
      _lng = lngVal.toDouble();
    }

    setState(() => _isEditing = true);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final roleCtrl = Get.isRegistered<UserRoleController>() ? UserRoleController.to : null;

    return Obx(() {
      final isLoggedIn = (roleCtrl?.currentUser.value != null) || FirebaseAuth.instance.currentUser != null;
      if (!isLoggedIn) {
        return _buildUnauthenticatedPrompt(context);
      }

      if (roleCtrl != null && !roleCtrl.isInitialized.value) {
        return Scaffold(
          appBar: AppBar(
            title: const Text("Become a Delivery Partner", style: TextStyle(fontWeight: FontWeight.w700)),
            centerTitle: true,
          ),
          body: const Center(child: CircularProgressIndicator(color: Colors.green)),
        );
      }

      final bool isVerifiedPartner = roleCtrl?.isDeliveryPartner.value == true;
      final bool hasApplied = roleCtrl?.hasAppliedToBeDeliveryPartner.value == true;
      // Subscribe to status and rejection reason reactively
      roleCtrl?.deliveryApplicationStatus.value;
      roleCtrl?.deliveryRejectionReason.value;

      if (isVerifiedPartner) {
        return _buildVerifiedPartnerScreen(context);
      }

      if (hasApplied && !_isEditing && roleCtrl != null) {
        return _buildApplicationStatusScreen(context, roleCtrl);
      }

      return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text("Become a Delivery Partner", style: TextStyle(fontWeight: FontWeight.w700)),
        centerTitle: true,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/');
            }
          },
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildHeader(theme),
                  const SizedBox(height: 28),
                  
                  _buildSectionTitle("Personal Details"),
                  _buildCard([
                    _buildTextField(
                      controller: _fullNameController,
                      label: "Full Name",
                      hint: "As per ID Proof",
                      icon: Icons.person_outline,
                      validator: (v) => v!.isEmpty ? "Required" : null,
                    ),
                    _buildTextField(
                      controller: _phoneController,
                      label: "Mobile Number",
                      hint: "10-digit mobile number",
                      icon: Icons.phone_outlined,
                      keyboardType: TextInputType.phone,
                      validator: (v) => v!.length == 10 ? null : "Invalid phone",
                    ),
                  ]),
                  
                  const SizedBox(height: 24),
                  _buildSectionTitle("Vehicle Information"),
                  _buildCard([
                    _buildVehicleDropdownField(),
                    if (_selectedVehicle != 'Cycle') ...[
                      _buildTextField(
                        controller: _vehicleRegController,
                        label: "Vehicle Registration Number",
                        hint: "e.g. MH 12 AB 1234",
                        icon: Icons.directions_car_filled_outlined,
                        validator: (v) => v!.isEmpty ? "Required" : null,
                      ),
                      _buildTextField(
                        controller: _licenseController,
                        label: "Driving License Number",
                        hint: "Enter DL Number",
                        icon: Icons.badge_outlined,
                        validator: (v) => v!.isEmpty ? "Required" : null,
                      ),
                      const SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.grey.withOpacity(0.3)),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            final isNarrow = constraints.maxWidth < 400;
                            if (isNarrow) {
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      const Icon(Icons.description_outlined, color: Colors.blueGrey, size: 28),
                                      const SizedBox(width: 12),
                                      const Expanded(
                                        child: Text(
                                          "Upload Driving License *",
                                          style: TextStyle(fontWeight: FontWeight.bold),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    _licenseProofFile != null ? _licenseProofFile!.name : "Allowed: JPG, PNG, WEBP",
                                    style: TextStyle(
                                      color: _licenseProofFile != null ? Colors.green : Colors.grey,
                                      fontSize: 13,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 12),
                                  SizedBox(
                                    width: double.infinity,
                                    child: ElevatedButton.icon(
                                      onPressed: _pickLicenseProof,
                                      icon: Icon(_licenseProofFile != null ? Icons.check_circle_outline : Icons.upload_file, size: 18),
                                      label: Text(_licenseProofFile != null ? "Change File" : "Upload File"),
                                    ),
                                  ),
                                ],
                              );
                            }
                            return Row(
                              children: [
                                const Icon(Icons.description_outlined, color: Colors.blueGrey, size: 28),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text("Upload Driving License *", style: TextStyle(fontWeight: FontWeight.bold)),
                                      const SizedBox(height: 4),
                                      Text(
                                        _licenseProofFile != null ? _licenseProofFile!.name : "Allowed: JPG, PNG, WEBP",
                                        style: TextStyle(
                                          color: _licenseProofFile != null ? Colors.green : Colors.grey,
                                          fontSize: 13,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 12),
                                ElevatedButton(
                                  onPressed: _pickLicenseProof,
                                  child: Text(_licenseProofFile != null ? "Change" : "Upload"),
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                    ],
                  ]),

                  const SizedBox(height: 24),
                  _buildSectionTitle("Locality Address"),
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
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.map_outlined, color: Colors.blue[700], size: 18),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  'Verify on Google Maps',
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: Colors.blue[700],
                                    fontSize: 13,
                                    decoration: TextDecoration.underline,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    _buildTextField(
                      controller: _addressController,
                      label: "Street Address",
                      hint: "Auto-filled from search",
                      icon: Icons.location_on_outlined,
                      validator: (v) => v!.isEmpty ? "Required" : null,
                    ),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        if (constraints.maxWidth > 420) {
                          return Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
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
                          );
                        } else {
                          return Column(
                            children: [
                              _buildTextField(
                                controller: _cityController,
                                label: "City",
                                validator: (v) => v!.isEmpty ? "Required" : null,
                              ),
                              _buildStateDropdownField(),
                            ],
                          );
                        }
                      },
                    ),
                    _buildTextField(
                      controller: _zipController,
                      label: "Pincode",
                      keyboardType: TextInputType.number,
                      validator: (v) => v!.length == 6 ? null : "Invalid pincode",
                    ),
                  ]),

                  const SizedBox(height: 36),
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton(
                      onPressed: _isLoading ? null : _registerAsDeliveryPartner,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green[700],
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        elevation: 2,
                      ),
                      child: _isLoading
                          ? const SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5),
                            )
                          : const Text("Submit Application", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Center(
                    child: Text(
                      "By applying, you agree to our Terms & Conditions for Delivery Partners",
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.grey, fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    });
  }

  Widget _buildHeader(ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: Colors.green.shade50, shape: BoxShape.circle),
          child: Icon(Icons.two_wheeler_rounded, size: 40, color: Colors.green.shade700),
        ),
        const SizedBox(height: 16),
        Text(
          "Drive with Agri-Sell",
          style: TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.bold,
            color: theme.brightness == Brightness.dark ? Colors.green[400] : Colors.green[900],
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          "Earn money by delivering fresh agricultural products directly from farms to customers.",
          style: TextStyle(fontSize: 15, color: Colors.grey.shade600, height: 1.5),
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
    TextInputType keyboardType = TextInputType.text,
    String? Function(String?)? validator,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextFormField(
        controller: controller,
        keyboardType: keyboardType,
        validator: validator,
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          prefixIcon: icon != null ? Icon(icon, color: Colors.green[700]) : null,
          filled: true,
          fillColor: Theme.of(context).cardColor.withOpacity(0.5),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        ),
      ),
    );
  }

  Widget _buildVehicleDropdownField() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: DropdownButtonFormField<String>(
        value: _selectedVehicle,
        decoration: InputDecoration(
          labelText: "Vehicle Type",
          prefixIcon: Icon(Icons.moped_outlined, color: Colors.green[700]),
          filled: true,
          fillColor: Theme.of(context).cardColor.withOpacity(0.5),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
        items: _vehicles.map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
        onChanged: (v) => setState(() => _selectedVehicle = v!),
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

  Widget _buildVerifiedPartnerScreen(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text("Delivery Partner Status", style: TextStyle(fontWeight: FontWeight.w700)),
        centerTitle: true,
        elevation: 0,
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: Colors.green.withValues(alpha: 0.14),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.verified_rounded, size: 72, color: Colors.green),
                ),
                const SizedBox(height: 24),
                Text(
                  "Verified Delivery Partner",
                  style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                Text(
                  "Your documents have been verified by the admin. You can now view and take up delivery requests.",
                  textAlign: TextAlign.center,
                  style: TextStyle(color: theme.textTheme.bodySmall?.color, fontSize: 14.5, height: 1.5),
                ),
                const SizedBox(height: 28),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton.icon(
                    onPressed: () => context.go('/deliveryFeed'),
                    icon: const Icon(Icons.two_wheeler_rounded),
                    label: const Text("View Delivery Requests", style: TextStyle(fontWeight: FontWeight.bold)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green[700],
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: OutlinedButton.icon(
                    onPressed: () => context.go('/deliveryDashboard'),
                    icon: const Icon(Icons.dashboard_customize_outlined),
                    label: const Text("Delivery Dashboard"),
                    style: OutlinedButton.styleFrom(
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildApplicationStatusScreen(BuildContext context, UserRoleController roleCtrl) {
    final theme = Theme.of(context);
    final status = roleCtrl.deliveryApplicationStatus.value.toLowerCase();
    final isRejected = status == 'rejected';
    final reason = roleCtrl.deliveryRejectionReason.value;

    return Scaffold(
      appBar: AppBar(
        title: const Text("Delivery Partner Application", style: TextStyle(fontWeight: FontWeight.w700)),
        centerTitle: true,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/');
            }
          },
        ),
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(28),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Card(
              elevation: 2,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(22),
                      decoration: BoxDecoration(
                        color: (isRejected ? Colors.red : Colors.orange).withValues(alpha: 0.14),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        isRejected ? Icons.cancel_outlined : Icons.hourglass_top_rounded,
                        size: 64,
                        color: isRejected ? Colors.red : Colors.orange,
                      ),
                    ),
                    const SizedBox(height: 22),
                    Text(
                      isRejected ? "Application Rejected" : "Already Applied",
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                      decoration: BoxDecoration(
                        color: (isRejected ? Colors.red : Colors.orange).withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        isRejected ? "Status: Rejected" : "Status: Pending Document Verification",
                        style: TextStyle(
                          color: isRejected ? Colors.red[700] : Colors.orange[800],
                          fontWeight: FontWeight.w700,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      isRejected
                          ? "Your delivery partner application was not approved by our verification team."
                          : "You have already applied to become a Delivery Partner. Your status is pending for document verification.\n\nOnce an admin verifies your partner documents, you can take up delivery requests.",
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: theme.textTheme.bodyMedium?.color?.withValues(alpha: 0.8),
                        fontSize: 14.5,
                        height: 1.55,
                      ),
                    ),
                    if (isRejected) ...[
                      const SizedBox(height: 20),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Colors.red.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.red.withValues(alpha: 0.25)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              "REASON FOR REJECTION",
                              style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: Colors.blueGrey),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              reason.isNotEmpty ? reason : "Please review your details and re-apply.",
                              style: TextStyle(fontSize: 14, color: Colors.red[700]),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: ElevatedButton.icon(
                          onPressed: () => _fillFormFromExistingProfile(roleCtrl),
                          icon: const Icon(Icons.refresh_rounded),
                          label: const Text("Update & Re-Apply", style: TextStyle(fontWeight: FontWeight.bold)),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.green[700],
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                      ),
                    ] else ...[
                      const SizedBox(height: 24),
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: ElevatedButton.icon(
                          onPressed: _isLoading
                              ? null
                              : () async {
                                  setState(() => _isLoading = true);
                                  await roleCtrl.refreshRoles();
                                  if (mounted) setState(() => _isLoading = false);
                                },
                          icon: const Icon(Icons.refresh_rounded),
                          label: const Text("Refresh Verification Status", style: TextStyle(fontWeight: FontWeight.bold)),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.green[700],
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        height: 46,
                        child: OutlinedButton.icon(
                          onPressed: () => context.go('/'),
                          icon: const Icon(Icons.home_outlined),
                          label: const Text("Back to Home"),
                          style: OutlinedButton.styleFrom(
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildUnauthenticatedPrompt(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text("Become a Delivery Partner", style: TextStyle(fontWeight: FontWeight.w700)),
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
                child: Icon(Icons.two_wheeler_rounded, size: 64, color: Colors.green.shade700),
              ),
              const SizedBox(height: 24),
              Text(
                "Sign In to Join Delivery Fleet",
                style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Text(
                  "You must be signed in to submit a delivery partner application, register your vehicle, or track your fleet onboarding status.",
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey.shade600, fontSize: 14.5, height: 1.5),
                ),
              ),
              const SizedBox(height: 32),
              ElevatedButton.icon(
                onPressed: () => context.go('/login', extra: '/becomeDeliveryPartner'),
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
}
