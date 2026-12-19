import 'package:flutter/material.dart';
import 'package:agri_sell/services/api/auth_api_service.dart';
import 'package:agri_sell/controllers/user_role_controller.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AgriSellSignUpScreen extends StatefulWidget {
  final String? returnPath;
  const AgriSellSignUpScreen({super.key, this.returnPath});

  @override
  State<AgriSellSignUpScreen> createState() => _AgriSellSignUpScreenState();
}

class _AgriSellSignUpScreenState extends State<AgriSellSignUpScreen> {
  final _formKey = GlobalKey<FormState>();

  // Controllers - Late initialization to ensure they are ready
  late TextEditingController _nameController;
  late TextEditingController _emailController;
  late TextEditingController _phoneController;
  late TextEditingController _passwordController;
  late TextEditingController _confirmPasswordController;

  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController();
    _emailController = TextEditingController();
    _phoneController = TextEditingController();
    _passwordController = TextEditingController();
    _confirmPasswordController = TextEditingController();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  void _handleSignUp() async {
    if (_formKey.currentState!.validate()) {
      setState(() => _isLoading = true);
      try {
        final String emailValue = _emailController.text.trim();
        final String phoneValue = _phoneController.text.trim();
        final String passwordValue = _passwordController.text.trim();
        final String nameValue = _nameController.text.trim();

        final user = await AuthApiService().register(
          email: emailValue,
          password: passwordValue,
          fullName: nameValue,
          phone: phoneValue,
        );

        if (user != null) {
          await UserRoleController.to.refreshRoles();

          if (mounted) {
            final prefs = await SharedPreferences.getInstance();
            final savedPath = prefs.getString('auth_redirect_path');
            await prefs.remove('auth_redirect_path');

            String target = '/';
            if (savedPath != null &&
                savedPath.startsWith('/') &&
                !savedPath.startsWith('//') &&
                !savedPath.contains('://') &&
                !savedPath.startsWith('/login') &&
                !savedPath.startsWith('/signup')) {
              target = savedPath;
            } else if (widget.returnPath != null &&
                widget.returnPath!.startsWith('/') &&
                !widget.returnPath!.startsWith('//') &&
                !widget.returnPath!.contains('://')) {
              target = widget.returnPath!;
            }
            if (target.startsWith('/admin') && !UserRoleController.to.isAdmin.value) {
              target = '/';
            }

            setState(() => _isLoading = false);
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text("Account created successfully!", style: TextStyle(color: Colors.white)),
                backgroundColor: Colors.green,
              ),
            );
            context.go(target); 
          }
        }
      } catch (e) {
        if (mounted) {
          setState(() => _isLoading = false);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(e.toString().replaceAll("Exception: ", ""), style: const TextStyle(color: Colors.white)),
              backgroundColor: Colors.red[700],
            ),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            bool isDesktop = constraints.maxWidth > 900;
            return Row(
              children: [
                if (isDesktop) _buildDesktopBranding(),
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
                      child: Container(
                        constraints: const BoxConstraints(maxWidth: 450),
                        child: _buildSignUpForm(),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildSignUpForm() {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text("Create Account",
              style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: Colors.green)),
          const Text("Join the Agri-Sell community today"),
          const SizedBox(height: 30),

          // Full Name
          TextFormField(
            controller: _nameController,
            decoration: const InputDecoration(
              labelText: "Full Name",
              border: OutlineInputBorder(),
              prefixIcon: Icon(Icons.person_outline),
            ),
            validator: (val) => (val == null || val.isEmpty) ? "Please enter your name" : null,
          ),
          const SizedBox(height: 16),

          // Email address
          TextFormField(
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(
              labelText: "Email Address",
              border: OutlineInputBorder(),
              prefixIcon: Icon(Icons.email_outlined),
            ),
            validator: (val) => (val != null && val.contains('@')) ? null : "Enter a valid email",
          ),
          const SizedBox(height: 16),

          // Mobile Number
          TextFormField(
            controller: _phoneController,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(
              labelText: "Mobile Number",
              border: OutlineInputBorder(),
              prefixIcon: Icon(Icons.phone_android),
            ),
            validator: (val) => (val != null && val.length == 10) ? null : "Enter 10-digit number",
          ),
          const SizedBox(height: 16),

          // Password
          TextFormField(
            controller: _passwordController,
            obscureText: true,
            decoration: const InputDecoration(
              labelText: "Password",
              border: OutlineInputBorder(),
              prefixIcon: Icon(Icons.lock_outline),
            ),
            validator: (val) => (val != null && val.length >= 6) ? null : "Min 6 characters",
          ),
          const SizedBox(height: 16),

          // Confirm Password
          TextFormField(
            controller: _confirmPasswordController,
            obscureText: true,
            decoration: const InputDecoration(
              labelText: "Confirm Password",
              border: OutlineInputBorder(),
              prefixIcon: Icon(Icons.lock_reset),
            ),
            validator: (val) {
              if (val != _passwordController.text) return "Passwords do not match";
              return null;
            },
          ),

          const SizedBox(height: 30),

          ElevatedButton(
            onPressed: _isLoading ? null : _handleSignUp,
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green[800],
              padding: const EdgeInsets.symmetric(vertical: 18),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: _isLoading
                ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                : const Text("Sign Up", style: TextStyle(color: Colors.white, fontSize: 16)),
          ),

          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text("Already have an account?"),
              TextButton(
                onPressed: () => context.go('/login', extra: widget.returnPath),
                child: const Text("Login", style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDesktopBranding() {
    return Expanded(
      child: Container(
        color: Colors.green[900],
        child: const Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.spa, size: 100, color: Colors.white),
              SizedBox(height: 20),
              Text("Agri-Sell", style: TextStyle(color: Colors.white, fontSize: 44, fontWeight: FontWeight.bold)),
              Text("Direct from Farm to Table", style: TextStyle(color: Colors.white70, fontSize: 18)),
            ],
          ),
        ),
      ),
    );
  }
}