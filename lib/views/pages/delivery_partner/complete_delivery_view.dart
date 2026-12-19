import 'dart:math' as math;
import 'dart:typed_data';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:agri_sell/services/api/delivery_api_service.dart';
import 'package:agri_sell/views/widgets/app_network_image.dart';

class CompleteDeliveryView extends StatefulWidget {
  final Map<String, dynamic> orderData;

  const CompleteDeliveryView({super.key, required this.orderData});

  @override
  State<CompleteDeliveryView> createState() => _CompleteDeliveryViewState();
}

class _CompleteDeliveryViewState extends State<CompleteDeliveryView> {
  bool _isSaving = false;
  late String _currentStatus;
  final TextEditingController _otpController = TextEditingController();
  final AudioPlayer _soundPlayer = AudioPlayer();

  Map<String, dynamic> get _order {
    final nested = widget.orderData['orderData'];
    if (nested is Map) {
      return Map<String, dynamic>.from(nested);
    }
    return widget.orderData;
  }

  String? get _orderId {
    final id = widget.orderData['orderId'] ?? _order['orderId'] ?? _order['id'];
    return id?.toString();
  }

  @override
  void initState() {
    super.initState();
    _currentStatus = (_order['status'] ?? widget.orderData['status'] ?? 'Accepted by Delivery Partner').toString();
  }

  @override
  void dispose() {
    _otpController.dispose();
    _soundPlayer.dispose();
    super.dispose();
  }

  Uint8List _buildSuccessChimeWav() {
    const int sampleRate = 44100;
    const double durationSec = 0.55;
    final int numSamples = (sampleRate * durationSec).round();
    final int dataSize = numSamples * 2;
    final byteData = ByteData(44 + dataSize);

    void writeAscii(int offset, String s) {
      for (int i = 0; i < s.length; i++) {
        byteData.setUint8(offset + i, s.codeUnitAt(i));
      }
    }

    writeAscii(0, 'RIFF');
    byteData.setUint32(4, 36 + dataSize, Endian.little);
    writeAscii(8, 'WAVE');
    writeAscii(12, 'fmt ');
    byteData.setUint32(16, 16, Endian.little);
    byteData.setUint16(20, 1, Endian.little);
    byteData.setUint16(22, 1, Endian.little);
    byteData.setUint32(24, sampleRate, Endian.little);
    byteData.setUint32(28, sampleRate * 2, Endian.little);
    byteData.setUint16(32, 2, Endian.little);
    byteData.setUint16(34, 16, Endian.little);
    writeAscii(36, 'data');
    byteData.setUint32(40, dataSize, Endian.little);

    for (int i = 0; i < numSamples; i++) {
      final double t = i / sampleRate;
      double signal = 0.0;
      if (t < 0.18) {
        final double env = (t < 0.008 ? t / 0.008 : math.exp(-14.0 * (t - 0.008)));
        signal += 0.45 * env * (math.sin(2 * math.pi * 1046.50 * t) + 0.25 * math.sin(2 * math.pi * 2093.0 * t));
      }
      if (t >= 0.11) {
        final double dt = t - 0.11;
        final double env = (dt < 0.008 ? dt / 0.008 : math.exp(-7.5 * (dt - 0.008)));
        signal += 0.55 * env * (math.sin(2 * math.pi * 1567.98 * dt) + 0.20 * math.sin(2 * math.pi * 3135.96 * dt));
      }
      final int pcm = (signal.clamp(-1.0, 1.0) * 32767).round();
      byteData.setInt16(44 + i * 2, pcm, Endian.little);
    }

    return byteData.buffer.asUint8List();
  }

  Future<void> _playSuccessBeep() async {
    try {
      await HapticFeedback.mediumImpact();
      await _soundPlayer.setReleaseMode(ReleaseMode.release);
      await _soundPlayer.setVolume(1.0);
      await _soundPlayer.play(BytesSource(_buildSuccessChimeWav(), mimeType: 'audio/wav'));
    } catch (e) {
      debugPrint('Success beep playback skipped: $e');
    }
  }

  String _formatAddress(dynamic addressVal) {
    if (addressVal == null) return "Address not provided";
    if (addressVal is String) return addressVal;
    if (addressVal is Map) {
      final map = Map<String, dynamic>.from(addressVal);
      final list = [
        map['fullName'],
        map['phone'],
        map['street'],
        map['city'],
        map['state'],
        map['pinCode'],
      ].where((s) => s != null && s.toString().trim().isNotEmpty).toList();
      return list.join("\n");
    }
    return "Invalid Address";
  }

  double _calculatePay() {
    final dist = (_order['distanceKm'] ?? _order['distance_km'] ?? 5.0) as num;
    return (dist * 10.0); // Driver gets the base pay only
  }

  Future<void> _markOutForDelivery() async {
    final orderId = _orderId;
    if (orderId == null || orderId.isEmpty) return;

    setState(() => _isSaving = true);

    try {
      final success = await DeliveryApiService().markOutForDelivery(orderId);
      if (mounted) {
        setState(() {
          _isSaving = false;
          if (success) _currentStatus = 'Out for delivery';
        });
        if (!success) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("Failed to mark out for delivery."), backgroundColor: Colors.red),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSaving = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $e")));
      }
    }
  }

  Future<void> _completeDelivery() async {
    final orderId = _orderId;
    if (orderId == null) return;

    final userOTP = _otpController.text.trim();
    if (userOTP.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please enter customer OTP PIN."), backgroundColor: Colors.red),
      );
      return;
    }

    setState(() => _isSaving = true);

    try {
      final success = await DeliveryApiService().completeDelivery(orderId, userOTP);
      if (!success) {
        throw Exception("Invalid OTP PIN or delivery completion rejected by server.");
      }

      if (mounted) {
        setState(() {
          _isSaving = false;
          _currentStatus = 'Delivered';
        });
        _playSuccessBeep();
        final payout = _calculatePay();
        final shortId = orderId.length > 8 ? orderId.substring(0, 8).toUpperCase() : orderId.toUpperCase();
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (ctx) => _JobCompletedSuccessDialog(
            orderShortId: shortId,
            payoutAmount: payout,
            onDone: () {
              Navigator.pop(ctx);
              context.pop();
            },
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSaving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Failed to mark delivered: $e"), backgroundColor: Colors.red),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final orderId = _orderId ?? 'UNKNOWN';
    final statusLower = _currentStatus.toLowerCase();
    final isOutForDelivery = statusLower.contains('out');
    final isDelivered = statusLower.contains('delivered');
    
    final items = _order['items'] is List ? (_order['items'] as List) : [];
    final addressString = _formatAddress(_order['shippingAddress'] ?? _order['shipping_address']);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text("Complete Drop-off", style: TextStyle(fontWeight: FontWeight.w700)),
        centerTitle: true,
        elevation: 0,
        backgroundColor: theme.cardColor,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.pop(),
        ),
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: theme.scaffoldBackgroundColor,
          boxShadow: [
            BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, -4)),
          ],
        ),
        child: SizedBox(
          height: 60,
          child: (!isOutForDelivery && !isDelivered)
            ? ElevatedButton(
                onPressed: _isSaving ? null : _markOutForDelivery,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.orange.shade700,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  elevation: 0,
                ),
                child: _isSaving
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.directions_bike, size: 24),
                          SizedBox(width: 12),
                          Text("MARK OUT FOR DELIVERY", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, letterSpacing: 1.2)),
                        ],
                      ),
              )
            : ElevatedButton(
                onPressed: _isSaving ? null : _completeDelivery,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blue.shade700,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  elevation: 0,
                ),
                child: _isSaving
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.check_circle_outline, size: 24),
                          SizedBox(width: 12),
                          Text("COMPLETE DROP-OFF", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, letterSpacing: 1.2)),
                        ],
                      ),
              ),
        ),
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Handover / Pickup OTP Card for Partner to show Seller
            if (!isOutForDelivery && !isDelivered) ...[
              Builder(builder: (context) {
                final pickupOtp = (_order['pickup_otp'] ??
                        _order['pickupOtp'] ??
                        _order['delivery_otp'] ??
                        _order['deliveryOtp'])
                    ?.toString() ?? '';
                if (pickupOtp.isEmpty) return const SizedBox.shrink();

                return Container(
                  width: double.infinity,
                  margin: const EdgeInsets.all(16),
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.amber.shade50,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.amber.shade700, width: 2),
                  ),
                  child: Column(
                    children: [
                      const Icon(Icons.handshake_rounded, color: Colors.amber, size: 36),
                      const SizedBox(height: 8),
                      const Text(
                        "Handover OTP for Seller",
                        style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        "Give this 6-digit OTP to the Seller to verify you before handing over the packaged product:",
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.grey.shade800, fontSize: 13, height: 1.3),
                      ),
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.amber.shade800, width: 1.5),
                        ),
                        child: Text(
                          pickupOtp,
                          style: TextStyle(
                            fontSize: 32,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 8,
                            color: Colors.amber.shade900,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        "Seller enters this OTP on their phone to release package",
                        style: TextStyle(fontSize: 11, fontStyle: FontStyle.italic, color: Colors.amber.shade900),
                      ),
                    ],
                  ),
                );
              }),
            ],

            // OTP Entry Zone
            if (isOutForDelivery)
              Container(
                 width: double.infinity,
                 padding: const EdgeInsets.all(30),
                 decoration: BoxDecoration(
                   color: theme.brightness == Brightness.dark ? Colors.blue.withOpacity(0.1) : Colors.blue.shade50,
                   borderRadius: const BorderRadius.vertical(bottom: Radius.circular(30)),
                 ),
                 child: Column(
                   children: [
                      const Icon(Icons.lock_outline, size: 40, color: Colors.blue),
                      const SizedBox(height: 12),
                      const Text("Verify Customer OTP", style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 8),
                      Text("Ask the customer for the 4-digit PIN associated with order ending in ${orderId.substring(orderId.length > 4 ? orderId.length - 4 : 0).toUpperCase()}", 
                        textAlign: TextAlign.center,
                        style: TextStyle(color: theme.textTheme.bodySmall?.color, fontSize: 13, height: 1.4)),
                      const SizedBox(height: 24),
                      SizedBox(
                        width: 200,
                        child: TextField(
                          controller: _otpController,
                          keyboardType: TextInputType.number,
                          maxLength: 4,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 32, letterSpacing: 8, fontWeight: FontWeight.w900),
                          decoration: InputDecoration(
                            hintText: "----",
                            counterText: "",
                            filled: true,
                            fillColor: theme.cardColor,
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                            contentPadding: const EdgeInsets.symmetric(vertical: 20),
                          ),
                        ),
                      ),
                   ],
                 ),
              )
            else
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(30),
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: [Colors.orange.shade800, Colors.orange.shade500]),
                  borderRadius: const BorderRadius.vertical(bottom: Radius.circular(30)),
                ),
                child: const Column(
                  children: [
                     Icon(Icons.storefront_outlined, size: 40, color: Colors.white),
                     SizedBox(height: 12),
                     Text("Route Assigned", style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Colors.white)),
                     SizedBox(height: 8),
                     Text("Review the pickup locations and mark as out for delivery when en route to drop-off.", 
                       textAlign: TextAlign.center,
                       style: TextStyle(color: Colors.white70, fontSize: 13, height: 1.4)),
                  ],
                ),
              ),
            
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 24),
                  const Text("Earnings Summary", style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.green.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.green.withOpacity(0.3)),
                    ),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text("Delivery Pay (Gross)", style: TextStyle(color: theme.textTheme.bodyMedium?.color)),
                            Text("₹${((((_order['distanceKm'] ?? _order['distance_km'] ?? 5.0) as num) * 10) + ((_order['platformCharge'] ?? _order['platform_charge'] ?? 10) as num)).toStringAsFixed(2)}"),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text("Platform Fee (Deduction)", style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
                            Text("- ₹${((_order['platformCharge'] ?? _order['platform_charge'] ?? 10) as num).toStringAsFixed(2)}", style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
                          ],
                        ),
                        const Divider(height: 24),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text("Final Net Payout", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                            Text("₹${_calculatePay().toStringAsFixed(2)}", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.green)),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),
                  const Text("Delivery Location", style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 16),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: theme.cardColor,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: theme.dividerColor.withValues(alpha: 0.5)),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.location_on, color: Colors.blue),
                        const SizedBox(width: 16),
                        Expanded(child: Text(addressString, style: TextStyle(fontSize: 14, height: 1.5, color: theme.textTheme.bodyMedium?.color))),
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text("Packages to Hand Over", style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                      Text("${items.length} Items", style: TextStyle(color: Colors.grey.shade600, fontWeight: FontWeight.w600)),
                    ],
                  ),
                  const SizedBox(height: 16),

                  Container(
                    decoration: BoxDecoration(
                      color: theme.cardColor,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: theme.dividerColor.withValues(alpha: 0.5)),
                    ),
                    child: ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: items.length,
                      separatorBuilder: (_, __) => Divider(height: 1, color: theme.dividerColor.withOpacity(0.5)),
                      itemBuilder: (context, index) {
                        final itemData = items[index] is Map ? Map<String, dynamic>.from(items[index]) : {};
                        final images = itemData['images'] as List?;
                        final imageUrl = images != null && images.isNotEmpty ? images.first.toString() : (itemData['imageUrl'] ?? itemData['image_url'])?.toString();
                        
                        return Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          child: Row(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: Container(
                                  width: 40, height: 40,
                                  color: Colors.grey.shade100,
                                  child: imageUrl != null
                                      ? AppNetworkImage(imageUrl: imageUrl, width: 40, height: 40, fit: BoxFit.cover, errorWidget: const Icon(Icons.broken_image))
                                      : const Icon(Icons.inventory_2, color: Colors.grey),
                                ),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(itemData['name']?.toString() ?? 'Item', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                                    const SizedBox(height: 4),
                                    Text("Qty: ${itemData['quantity'] ?? 1}", style: TextStyle(color: Colors.grey.shade600, fontSize: 12)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 24),
                  Center(
                    child: TextButton.icon(
                      onPressed: () {
                         // Logic to upload door photo would go here if required later
                         ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Photo capture interface mapped dynamically!")));
                      },
                      icon: const Icon(Icons.camera_alt_outlined, color: Colors.blue),
                      label: const Text("Take Doorstep Photo (Optional)", style: TextStyle(color: Colors.blue, fontWeight: FontWeight.bold)),
                    ),
                  ),
                  const SizedBox(height: 40),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _JobCompletedSuccessDialog extends StatefulWidget {
  final String orderShortId;
  final double payoutAmount;
  final VoidCallback onDone;

  const _JobCompletedSuccessDialog({
    required this.orderShortId,
    required this.payoutAmount,
    required this.onDone,
  });

  @override
  State<_JobCompletedSuccessDialog> createState() => _JobCompletedSuccessDialogState();
}

class _JobCompletedSuccessDialogState extends State<_JobCompletedSuccessDialog>
    with TickerProviderStateMixin {
  late final AnimationController _tickController;
  late final AnimationController _rippleController;
  late final Animation<double> _circleScale;
  late final Animation<double> _checkProgress;

  @override
  void initState() {
    super.initState();
    _tickController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 850),
    );
    _circleScale = CurvedAnimation(
      parent: _tickController,
      curve: const Interval(0.0, 0.48, curve: Curves.easeOutBack),
    );
    _checkProgress = CurvedAnimation(
      parent: _tickController,
      curve: const Interval(0.35, 1.0, curve: Curves.easeInOutCubic),
    );

    _rippleController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat();

    _tickController.forward();
  }

  @override
  void dispose() {
    _tickController.dispose();
    _rippleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      backgroundColor: theme.cardColor,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 124,
                height: 124,
                child: AnimatedBuilder(
                  animation: Listenable.merge([_tickController, _rippleController]),
                  builder: (context, _) {
                    return CustomPaint(
                      painter: _AnimatedTickPainter(
                        circleScale: _circleScale.value,
                        checkProgress: _checkProgress.value,
                        rippleProgress: _rippleController.value,
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                "Job Completed!",
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.green.withValues(alpha: isDark ? 0.2 : 0.12),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.green.withValues(alpha: 0.35)),
                ),
                child: Text(
                  "+₹${widget.payoutAmount.toStringAsFixed(2)} Payout Credited",
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                    color: isDark ? Colors.green.shade300 : Colors.green.shade800,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                "Order #${widget.orderShortId} has been verified via Customer OTP and marked as Delivered.",
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.45,
                  color: theme.textTheme.bodyMedium?.color?.withValues(alpha: 0.78),
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: widget.onDone,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF16A34A),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    elevation: 0,
                  ),
                  child: const Text(
                    "Done",
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AnimatedTickPainter extends CustomPainter {
  final double circleScale;
  final double checkProgress;
  final double rippleProgress;

  _AnimatedTickPainter({
    required this.circleScale,
    required this.checkProgress,
    required this.rippleProgress,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final baseRadius = size.width * 0.35;

    // Expanding GPay/PhonePe-style pulse ripple ring
    if (circleScale > 0.7) {
      final rippleRadius = baseRadius + (size.width * 0.15 * rippleProgress);
      final rippleAlpha = (1.0 - rippleProgress).clamp(0.0, 1.0) * 0.32;
      final ripplePaint = Paint()
        ..color = const Color(0xFF16A34A).withValues(alpha: rippleAlpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.0;
      canvas.drawCircle(center, rippleRadius, ripplePaint);
    }

    // Main emerald green circle
    final currentRadius = (baseRadius * circleScale).clamp(0.0, size.width / 2);
    if (currentRadius <= 0) return;

    final shadowPaint = Paint()
      ..color = const Color(0xFF16A34A).withValues(alpha: 0.25)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10);
    canvas.drawCircle(center.translate(0, 3), currentRadius, shadowPaint);

    final circlePaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF22C55E), Color(0xFF15803D)],
      ).createShader(Rect.fromCircle(center: center, radius: currentRadius));
    canvas.drawCircle(center, currentRadius, circlePaint);

    // Animated white checkmark stroke
    if (checkProgress > 0) {
      final checkPath = Path()
        ..moveTo(center.dx - baseRadius * 0.42, center.dy + baseRadius * 0.03)
        ..lineTo(center.dx - baseRadius * 0.10, center.dy + baseRadius * 0.34)
        ..lineTo(center.dx + baseRadius * 0.46, center.dy - baseRadius * 0.28);

      final checkPaint = Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6.5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;

      for (final metric in checkPath.computeMetrics()) {
        final extract = metric.extractPath(0, metric.length * checkProgress);
        canvas.drawPath(extract, checkPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _AnimatedTickPainter oldDelegate) {
    return oldDelegate.circleScale != circleScale ||
        oldDelegate.checkProgress != checkProgress ||
        oldDelegate.rippleProgress != rippleProgress;
  }
}
