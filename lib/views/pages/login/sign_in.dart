import 'dart:async';
import 'package:agri_sell/services/auth/auth_service.dart';
import 'package:agri_sell/services/auth/remember_me_pref.dart';
import 'package:agri_sell/services/api/auth_api_service.dart';
import 'package:agri_sell/controllers/user_role_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SignInScreen extends StatefulWidget {
  final String? returnPath;
  const SignInScreen({super.key, this.returnPath});

  @override
  State<SignInScreen> createState() => _AgriSellAuthScreenState();
}

class _AgriSellAuthScreenState extends State<SignInScreen>
    with SingleTickerProviderStateMixin {
  bool _rememberMe = false;
  final _formKey = GlobalKey<FormState>();
  bool _isOtpSent = false;
  bool _isLoading = false;
  int _selectedTabIndex = 0; // 0: Password, 1: OTP

  late TextEditingController _phoneController;
  late TextEditingController _passwordController;
  late TextEditingController _otpController;

  int _resendCooldown = 0;
  Timer? _resendTimer;

  @override
  void initState() {
    super.initState();
    _phoneController = TextEditingController();
    _passwordController = TextEditingController();
    _otpController = TextEditingController();
    _loadSavedCredentials();
  }

  @override
  void dispose() {
    _resendTimer?.cancel();
    _phoneController.dispose();
    _passwordController.dispose();
    _otpController.dispose();
    super.dispose();
  }

  void _startResendCooldown(int seconds) {
    _resendTimer?.cancel();
    setState(() => _resendCooldown = seconds);
    if (seconds <= 0) return;
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_resendCooldown <= 1) {
        timer.cancel();
        setState(() => _resendCooldown = 0);
      } else {
        setState(() => _resendCooldown--);
      }
    });
  }

  void _loadSavedCredentials() async {
    final prefs = await RememberMePrefs.getPreferences();
    setState(() {
      _rememberMe = prefs['rememberMe'];
      if (_rememberMe) {
        _phoneController.text = prefs['phone'];
      }
    });
  }

  bool _isSafeInternalPath(String? path) {
    if (path == null || path.isEmpty) return false;
    if (!path.startsWith('/') || path.startsWith('//') || path.contains('://')) {
      return false;
    }
    return !path.startsWith('/login') &&
        !path.startsWith('/signup') &&
        !path.startsWith('/forgot-password');
  }

  // ─── NAVIGATE AFTER SUCCESSFUL LOGIN ───────────────────────────────────────
  Future<void> _navigateAfterLogin() async {
    final prefs = await SharedPreferences.getInstance();
    String? savedPath = prefs.getString('auth_redirect_path');
    await prefs.remove('auth_redirect_path');

    if (!_isSafeInternalPath(savedPath)) {
      savedPath = _isSafeInternalPath(widget.returnPath) ? widget.returnPath : '/';
    }

    if (savedPath!.startsWith('/admin') && !UserRoleController.to.isAdmin.value) {
      savedPath = '/';
    }

    if (mounted) {
      context.go(savedPath);
    }
  }

  // ─── SHOW ERROR ─────────────────────────────────────────────────────────────
  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: const TextStyle(color: Colors.white)),
        backgroundColor: Colors.red[700],
      ),
    );
  }

  Future<void> _completeBackendLogin(String identifier) async {
    await RememberMePrefs.savePreferences(_rememberMe, identifier);
    await UserRoleController.to.refreshRoles();
    await _navigateAfterLogin();
  }

  // ─── SEND OTP ───────────────────────────────────────────────────────────────
  Future<void> _sendOtp() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      final res = await AuthApiService().requestEmailOtp(_phoneController.text.trim());
      final cooldown = (res['cooldown_seconds'] as num?)?.toInt() ?? 60;
      if (!mounted) return;
      setState(() {
        _isOtpSent = true;
        _isLoading = false;
      });
      _startResendCooldown(cooldown);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Verification code sent! Check your email inbox.',
            style: TextStyle(color: Colors.white),
          ),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
      _showError(e.toString().replaceAll("Exception: ", ""));
    }
  }

  // ─── VERIFY OTP ─────────────────────────────────────────────────────────────
  Future<void> _verifyOtp() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      final email = _phoneController.text.trim();
      final otp = _otpController.text.trim();
      final user = await AuthApiService().verifyEmailOtp(email, otp);

      if (user != null) {
        await _completeBackendLogin(email);
      } else {
        _showError('OTP verification failed. Please try again.');
      }
    } catch (e) {
      _showError(e.toString().replaceAll("Exception: ", ""));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // ─── RESEND OTP ─────────────────────────────────────────────────────────────
  Future<void> _resendOtp() async {
    if (_resendCooldown > 0) return;
    _otpController.clear();
    await _sendOtp();
  }

  // ─── MAIN HANDLER ───────────────────────────────────────────────────────────
  void _handleLogin() async {
    if (!_formKey.currentState!.validate()) return;

    if (_selectedTabIndex == 1) {
      // Email OTP tab
      if (!_isOtpSent) {
        await _sendOtp();
      } else {
        await _verifyOtp();
      }
      return;
    }

    // ── Password tab ───────────────────────────────────────────────────────
    setState(() => _isLoading = true);

    try {
      String identifier = _phoneController.text.trim();
      final String password = _passwordController.text.trim();

      final user = await AuthApiService().login(identifier, password);

      if (user != null) {
        await _completeBackendLogin(identifier);
      } else {
        _showError('Login failed. Please check your credentials.');
      }
    } catch (e) {
      _showError(e.toString().replaceAll("Exception: ", ""));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // ─── BUILD ───────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final bool isDesktop = constraints.maxWidth > 900;
            return Row(
              children: [
                if (isDesktop) _buildDesktopBranding(),
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 32, vertical: 20),
                      child: Container(
                        constraints: const BoxConstraints(maxWidth: 450),
                        child: _buildAuthForm(),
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

  Widget _buildAuthForm() {
    return Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            "Agri-Sell Login",
            style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.bold,
                color: Colors.green),
          ),
          const SizedBox(height: 24),

          // ── Tab Row ──────────────────────────────────────────────────────
          Row(
            children: [
              _tabButton("Password", 0),
              _tabButton("Email OTP", 1),
            ],
          ),
          const SizedBox(height: 30),

          // ── Phone / Email field ──────────────────────────────────────────
          TextFormField(
            controller: _phoneController,
            keyboardType: TextInputType.emailAddress,
            readOnly: _selectedTabIndex == 1 && _isOtpSent,
            decoration: InputDecoration(
              labelText:
                  _selectedTabIndex == 0 ? "Email or Mobile" : "Email Address",
              border: const OutlineInputBorder(),
              prefixIcon: Icon(
                _selectedTabIndex == 0 ? Icons.person_outline : Icons.email_outlined,
              ),
              helperText: _selectedTabIndex == 1
                  ? (_isOtpSent
                      ? "Enter the 6-digit code sent to this email"
                      : "We'll send a 6-digit verification code")
                  : null,
            ),
            validator: (value) {
              final trimmed = value?.trim() ?? '';
              if (trimmed.isEmpty) return "This field is required";
              if (_selectedTabIndex == 1) {
                if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(trimmed)) {
                  return "Enter a valid email address";
                }
              } else {
                if (trimmed.length < 5) return "Enter a valid ID";
              }
              return null;
            },
          ),
          const SizedBox(height: 16),

          // ── Conditional fields ───────────────────────────────────────────
          if (_selectedTabIndex == 0) ...[
            // Password field
            TextFormField(
              controller: _passwordController,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: "Password",
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.lock_outline),
              ),
              validator: (value) => (value != null && value.length >= 6)
                  ? null
                  : "Password must be at least 6 characters",
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => context.push('/forgot-password'),
                child: Text(
                  "Forgot Password?",
                  style: TextStyle(color: Colors.green[800], fontSize: 13),
                ),
              ),
            ),
          ] else if (_isOtpSent) ...[
            // OTP field
            TextFormField(
              controller: _otpController,
              keyboardType: TextInputType.number,
              maxLength: 6,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: "Enter 6-digit OTP",
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.mark_email_read_outlined),
                counterText: '',
              ),
              validator: (value) => (value != null && value.length == 6)
                  ? null
                  : "Enter a valid 6-digit OTP",
            ),
            const SizedBox(height: 8),

            // Change email + Resend OTP buttons
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                TextButton(
                  onPressed: _isLoading
                      ? null
                      : () {
                          _resendTimer?.cancel();
                          setState(() {
                            _isOtpSent = false;
                            _resendCooldown = 0;
                            _otpController.clear();
                          });
                        },
                  child: const Text("Change email"),
                ),
                TextButton.icon(
                  onPressed: (_isLoading || _resendCooldown > 0) ? null : _resendOtp,
                  icon: const Icon(Icons.refresh, size: 16),
                  label: Text(
                    _resendCooldown > 0
                        ? "Resend in ${_resendCooldown}s"
                        : "Resend OTP",
                  ),
                  style: TextButton.styleFrom(foregroundColor: Colors.green[800]),
                ),
              ],
            ),
          ] else ...[
            // Status hint shown after Get OTP becomes tappable
            const SizedBox(height: 8),
          ],

          const SizedBox(height: 10),

          // ── Remember Me ─────────────────────────────────────────────────
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text("Remember Me", style: TextStyle(fontSize: 14)),
            value: _rememberMe,
            activeColor: Colors.green[800],
            onChanged: (val) => setState(() => _rememberMe = val!),
            controlAffinity: ListTileControlAffinity.leading,
          ),

          const SizedBox(height: 16),

          // ── Action Button ────────────────────────────────────────────────
          ElevatedButton(
            onPressed: _isLoading ? null : _handleLogin,
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green[800],
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
            ),
            child: _isLoading
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(
                        color: Colors.white, strokeWidth: 2))
                : Text(
                    (_selectedTabIndex == 1 && !_isOtpSent)
                        ? "Get OTP"
                        : "Login",
                    style: const TextStyle(color: Colors.white, fontSize: 16),
                  ),
          ),

          const SizedBox(height: 24),
          _buildGoogleButton(),
        ],
      ),
    );
  }

  Widget _tabButton(String title, int index) {
    final bool isSelected = _selectedTabIndex == index;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          _resendTimer?.cancel();
          setState(() {
            _selectedTabIndex = index;
            _isOtpSent = false;
            _resendCooldown = 0;
            _otpController.clear();
            _formKey.currentState?.reset();
          });
        },
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: isSelected ? Colors.green : Colors.grey[300]!,
                width: 2.5,
              ),
            ),
          ),
          child: Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
              color: isSelected ? Colors.green[800] : Colors.grey,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildGoogleButton() {
    return Column(
      children: [
        const Text("OR", style: TextStyle(color: Colors.grey)),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          onPressed: _isLoading
              ? null
              : () async {
                  setState(() => _isLoading = true);
                  try {
                    final tokens = await AuthService().getGoogleOAuthTokens();
                    if (tokens == null) {
                      if (mounted) setState(() => _isLoading = false);
                      return;
                    }
                    final user = await AuthApiService().signInWithGoogleTokens(
                      idToken: tokens['id_token'],
                      accessToken: tokens['access_token'],
                      firebaseIdToken: tokens['firebase_id_token'],
                    );
                    if (user != null) {
                      await _completeBackendLogin(
                        user['email']?.toString() ?? tokens['email'] ?? '',
                      );
                    } else {
                      _showError('Google Sign-In failed. Please try again.');
                    }
                  } catch (e) {
                    _showError(e.toString().replaceAll("Exception: ", ""));
                  } finally {
                    if (mounted) setState(() => _isLoading = false);
                  }
                },
          icon: _isLoading
              ? const SizedBox(
                  height: 20,
                  width: 20,
                  child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.g_mobiledata, size: 30),
          label: const Text("Continue with Google"),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(double.infinity, 50),
            side: const BorderSide(color: Colors.grey),
          ),
        ),
        const SizedBox(height: 16),
        TextButton(
          onPressed: () => context.push('/signup', extra: widget.returnPath),
          child: const Text("Don't have an account? Create one"),
        ),
      ],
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
              Icon(Icons.agriculture, size: 100, color: Colors.white),
              SizedBox(height: 20),
              Text(
                "Agri-Sell\nMarketplace",
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 44,
                    fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}