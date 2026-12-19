import 'dart:io';
import 'package:flutter/foundation.dart'; // Required for kIsWeb
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:get/get.dart';
import 'package:agri_sell/controllers/user_role_controller.dart';
import 'package:agri_sell/services/api/auth_api_service.dart';
import 'package:agri_sell/services/auth/auth_service.dart';
import 'package:firebase_auth/firebase_auth.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  // Image picking variables
  XFile? _imageFile;
  final ImagePicker _picker = ImagePicker();

  // Profile editing variables
  bool _isEditing = false;
  bool _isSaving = false;
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _roleController = TextEditingController();
  final AuthApiService _authApi = AuthApiService();

  @override
  void initState() {
    super.initState();
    final user = UserRoleController.to.currentUser.value;
    final name = user?['full_name'] ?? user?['name'] ?? user?['displayName'] ?? "Agri User";
    final role = user?['role'] ?? "Agri-Sell Member";
    _nameController.text = name.toString();
    _roleController.text = role.toString();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _roleController.dispose();
    super.dispose();
  }

  Future<void> _saveProfile() async {
    setState(() => _isSaving = true);

    try {
      // In local state, update controllers
      setState(() {
        _isEditing = false;
        _isSaving = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Profile updated!"), backgroundColor: Colors.green),
      );
    } catch (e) {
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error: ${e.toString()}"), backgroundColor: Colors.red),
      );
    }
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final XFile? selected = await _picker.pickImage(
        source: source,
        imageQuality: 80,
      );

      if (selected != null) {
        setState(() {
          _imageFile = selected;
        });
      }
    } catch (e) {
      debugPrint("Error picking image: $e");
    }
  }

  void _showPickerOptions(BuildContext context) {
    final bool isWeb = kIsWeb;

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.computer_rounded),
              title: Text(isWeb ? 'Upload from Computer' : 'Photo Gallery'),
              onTap: () {
                _pickImage(ImageSource.gallery);
                Navigator.of(context).pop();
              },
            ),
            if (!isWeb)
              ListTile(
                leading: const Icon(Icons.camera_alt_rounded),
                title: const Text('Take a Photo'),
                onTap: () {
                  _pickImage(ImageSource.camera);
                  Navigator.of(context).pop();
                },
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bool isDesktop = MediaQuery.of(context).size.width >= 600;
    final roleCtrl = Get.find<UserRoleController>();

    return Obx(() {
      final userData = roleCtrl.currentUser.value;
      final fbUser = FirebaseAuth.instance.currentUser;
      if (userData == null && fbUser == null) {
        return Scaffold(
          backgroundColor: theme.scaffoldBackgroundColor,
          appBar: AppBar(
            title: const Text("My Profile"),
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
                    child: Icon(Icons.lock_person_outlined, size: 64, color: Colors.green.shade700),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    "Sign In to View Profile",
                    style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: Text(
                      "Please sign in to access your profile, manage account details, and check partner status.",
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.grey.shade600, fontSize: 14.5, height: 1.5),
                    ),
                  ),
                  const SizedBox(height: 32),
                  ElevatedButton.icon(
                    onPressed: () => context.go('/login', extra: '/profile'),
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

      final displayName = userData?['full_name'] ?? userData?['name'] ?? userData?['displayName'] ?? "Agri User";
      final roleDes = userData?['role'] ?? "Agri-Sell Member";

      if (!_isEditing) {
        _nameController.text = displayName.toString();
        _roleController.text = roleDes.toString();
      }

      return Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        appBar: AppBar(
          title: const Text("My Profile"),
          backgroundColor: theme.cardColor,
          elevation: 0,
          actions: [
            if (_isEditing)
              IconButton(
                icon: _isSaving
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.check_rounded, color: Colors.green),
                onPressed: _isSaving ? null : _saveProfile,
              )
            else
              IconButton(
                icon: const Icon(Icons.edit_outlined),
                onPressed: () => setState(() => _isEditing = true),
              ),
            if (_isEditing)
              IconButton(
                icon: const Icon(Icons.close_rounded, color: Colors.redAccent),
                onPressed: () => setState(() => _isEditing = false),
              ),
          ],
        ),
        body: SingleChildScrollView(
          child: Center(
            child: Container(
              constraints: BoxConstraints(maxWidth: isDesktop ? 600 : double.infinity),
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Column(
                children: [
                  _buildHeader(theme),
                  const SizedBox(height: 32),
                  _buildStatsRow(theme),
                  const SizedBox(height: 32),
                  _buildProfileMenu(context, theme, userData),
                  const SizedBox(height: 24),
                  TextButton(
                    onPressed: () async {
                      await _authApi.logout();
                      await AuthService().signOut();
                      await roleCtrl.refreshRoles();
                      if (context.mounted) {
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          if (context.mounted) context.go('/login');
                        });
                      }
                    },
                    child: const Text(
                      "Logout",
                      style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    });
  }

  Widget _buildHeader(ThemeData theme) {
    return Column(
      children: [
        Stack(
          children: [
            CircleAvatar(
              radius: 50,
              backgroundColor: theme.dividerColor,
              backgroundImage: _imageFile != null
                  ? (kIsWeb
                      ? NetworkImage(_imageFile!.path)
                      : FileImage(File(_imageFile!.path)) as ImageProvider)
                  : null,
              child: _imageFile == null
                  ? Icon(Icons.person, size: 50, color: theme.colorScheme.onSurface.withValues(alpha: 0.5))
                  : null,
            ),
            Positioned(
              bottom: 0,
              right: 0,
              child: GestureDetector(
                onTap: () => _showPickerOptions(context),
                child: CircleAvatar(
                  radius: 16,
                  backgroundColor: theme.primaryColor,
                  child: const Icon(Icons.camera_alt, size: 16, color: Colors.white),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (_isEditing)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 40),
            child: Column(
              children: [
                TextField(
                  controller: _nameController,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                  decoration: const InputDecoration(hintText: "Enter Name", border: InputBorder.none),
                ),
                TextField(
                  controller: _roleController,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: theme.textTheme.bodySmall?.color, fontSize: 14),
                  decoration: const InputDecoration(hintText: "Enter Role/Designation", border: InputBorder.none),
                ),
              ],
            ),
          )
        else
          Column(
            children: [
              Text(
                _nameController.text,
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              ),
              Text(
                _roleController.text,
                style: TextStyle(color: theme.textTheme.bodySmall?.color, fontSize: 14),
              ),
            ],
          ),
      ],
    );
  }

  Widget _buildStatsRow(ThemeData theme) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        _statItem("Fields", "12"),
        _statItem("Sensors", "48"),
        _statItem("Alerts", "03"),
      ],
    );
  }

  Widget _statItem(String label, String value) {
    return Column(
      children: [
        Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
        Text(label, style: const TextStyle(fontSize: 12, color: Colors.grey)),
      ],
    );
  }

  Widget _buildProfileMenu(BuildContext context, ThemeData theme, Map<String, dynamic>? userData) {
    final roleCtrl = Get.find<UserRoleController>();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Card(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        elevation: 0,
        child: Obx(() {
          final bool isVerifiedSeller = roleCtrl.isSeller.value;
          final bool isVerifiedPartner = roleCtrl.isDeliveryPartner.value;
          final bool hasAppliedSeller = roleCtrl.hasAppliedToBeSeller.value;
          final bool hasAppliedPartner = roleCtrl.hasAppliedToBeDeliveryPartner.value;
          final bool isAdminUser = roleCtrl.isAdmin.value;

          return Column(
            children: [
              _menuTile(Icons.dashboard_rounded, "Buyer Dashboard", () {
                roleCtrl.setActiveRole('buyer');
                context.push('/buyerDashboard');
              }),
              const Divider(height: 1, indent: 50),
              if (isAdminUser) ...[
                _menuTile(Icons.admin_panel_settings_outlined, "Admin Dashboard", () {
                  roleCtrl.setActiveRole('admin');
                  context.push('/admin');
                }),
                const Divider(height: 1, indent: 50),
              ],
              _menuTile(Icons.settings_outlined, "Settings", () => context.push('/settings')),
              const Divider(height: 1, indent: 50),
              _menuTile(Icons.notifications_none_rounded, "Notifications", () => context.push('/notifications')),
              const Divider(height: 1, indent: 50),
              _menuTile(Icons.help_outline_rounded, "Help & Support", () {}),
              const Divider(height: 1, indent: 50),
              _menuTile(Icons.info_outline_rounded, "About Agri-Tech", () {}),
              const Divider(height: 1, indent: 50),

              // SELLER OPTIONS
              if (isVerifiedSeller) ...[
                _menuTile(Icons.storefront_rounded, "Seller Dashboard", () {
                  roleCtrl.setActiveRole('seller');
                  context.push('/sellerDashboard');
                }),
                const Divider(height: 1, indent: 50),
                _menuTile(Icons.add_business_outlined, "Add Product", () => context.push('/addProduct')),
                const Divider(height: 1, indent: 50),
                _menuTile(Icons.inventory_2_outlined, "My Products", () => context.push('/sellerProducts')),
                const Divider(height: 1, indent: 50),
              ] else if (hasAppliedSeller) ...[
                _menuTile(Icons.hourglass_bottom_rounded, "Seller Application Status", () => context.push('/becomeSeller')),
                const Divider(height: 1, indent: 50),
              ] else ...[
                _menuTile(Icons.storefront_outlined, "Become a Seller", () => context.push('/becomeSeller')),
                const Divider(height: 1, indent: 50),
              ],

              // DELIVERY PARTNER OPTIONS
              if (isVerifiedPartner) ...[
                _menuTile(Icons.delivery_dining, "Active Deliveries", () => context.push('/activeDeliveries')),
                const Divider(height: 1, indent: 50),
                _menuTile(Icons.dashboard_customize_outlined, "Delivery Dashboard", () => context.push('/deliveryDashboard')),
              ] else if (hasAppliedPartner) ...[
                _menuTile(Icons.hourglass_bottom_rounded, "Delivery Application Status", () => context.push('/becomeDeliveryPartner')),
              ] else ...[
                _menuTile(Icons.two_wheeler_rounded, "Become a Delivery Partner", () => context.push('/becomeDeliveryPartner')),
              ],
            ],
          );
        }),
      ),
    );
  }

  Widget _menuTile(IconData icon, String title, VoidCallback onTap) {
    return Material(
      color: Colors.transparent,
      child: ListTile(
        leading: Icon(icon, size: 22),
        title: Text(title, style: const TextStyle(fontSize: 15)),
        trailing: const Icon(Icons.chevron_right, size: 20),
        onTap: onTap,
      ),
    );
  }
}