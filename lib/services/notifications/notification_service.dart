import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:agri_sell/controllers/user_role_controller.dart';

class AppNotificationService {
  static final AppNotificationService _instance = AppNotificationService._internal();
  factory AppNotificationService() => _instance;
  AppNotificationService._internal();

  final AudioPlayer _audioPlayer = AudioPlayer();
  Timer? _ringTimer;
  bool _isInitialized = false;
  final ValueNotifier<bool> isMuted = ValueNotifier<bool>(true); // Start muted to avoid autoplay blocks
  int _lastCount = 0;

  void init() {
    if (_isInitialized) return;
    _isInitialized = true;
    
    // Stop ringing immediately if the user mutes
    isMuted.addListener(() {
      if (isMuted.value) {
        stopRinging();
      }
    });

    // ─── STABILITY FIX ───
    // Instead of creating our own Firestore listeners (which crashes Web), 
    // we "watch" the central UserRoleController which is already listening safely.
    _setupControllerBinding();
  }

  void _setupControllerBinding() {
    final UserRoleController roleCtrl = Get.find<UserRoleController>();
    
    // Reactive worker: fires whenever the count changes in the controller
    ever(roleCtrl.pendingOrderCount, (int currentCount) {
      if (!roleCtrl.isDeliveryPartner.value) return; 

      Get.log("DIAGNOSTIC: NotificationService observed count change: $_lastCount -> $currentCount");

      if (currentCount > _lastCount) {
        // New order added!
        _startRingingLoop();
        _showVisualNotification();
      } else if (currentCount < _lastCount || currentCount == 0) {
        // Orders reduced or cleared - silence!
        stopRinging();
      }
      _lastCount = currentCount;
    });
  }

  // MANUAL UNLOCK - MUST BE CALLED FROM A USER BUTTON CLICK
  Future<void> enableAudio() async {
    isMuted.value = false;
    
    // Play a single test ping immediately so the user knows it works
    try {
      await _audioPlayer.setVolume(1.0);
      await _audioPlayer.setReleaseMode(ReleaseMode.release);
      await _audioPlayer.play(UrlSource('https://actions.google.com/sounds/v1/alarms/alarm_clock.ogg', mimeType: 'audio/ogg'));
    } catch(e) {}
    
    debugPrint("DIAGNOSTIC: Audio alerts enabled by user interaction. Test sound played.");
  }

  void _showVisualNotification() {
    final context = Get.context;
    if (context != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Row(
            children: [
              Icon(Icons.delivery_dining, color: Colors.white),
              SizedBox(width: 12),
              Text("NEW DELIVERY ORDER AVAILABLE!", style: TextStyle(fontWeight: FontWeight.bold)),
            ],
          ),
          backgroundColor: Colors.orange.shade800,
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 10),
          action: SnackBarAction(
            label: "VIEW",
            textColor: Colors.white,
            onPressed: () {
              stopRinging();
              Get.toNamed('/deliveryFeed');
            },
          ),
        ),
      );
    }
  }

  Future<void> _startRingingLoop() async {
    if (isMuted.value) return; 

    try {
      debugPrint("DIAGNOSTIC: Starting notification chime alert...");
      await _audioPlayer.setVolume(1.0); 
      await _audioPlayer.setReleaseMode(ReleaseMode.release); 
      
      const alertUrl = 'https://actions.google.com/sounds/v1/alarms/alarm_clock.ogg';
      
      // Play immediately for the first tick
      await _audioPlayer.setVolume(1.0);
      await _audioPlayer.play(UrlSource(alertUrl, mimeType: 'audio/ogg'));

      _ringTimer?.cancel();
      
      int ticks = 0;
      // Ring twice max (5 seconds), then automatically stop
      _ringTimer = Timer.periodic(const Duration(milliseconds: 2500), (timer) async {
        ticks++;
        if (ticks >= 2 || isMuted.value) {
          stopRinging();
        } else {
          try {
            await _audioPlayer.setVolume(1.0);
            await _audioPlayer.play(UrlSource(alertUrl, mimeType: 'audio/ogg'));
          } catch (e) {}
        }
      });

    } catch (e) {}
  }

  Future<void> stopRinging() async {
    _ringTimer?.cancel();
    _ringTimer = null;
    try {
      await _audioPlayer.stop();
    } catch (e) {}
  }
}
