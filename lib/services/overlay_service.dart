// services/overlay_service.dart
import 'package:flutter/material.dart';
import 'package:flutter_overlay_window/flutter_overlay_window.dart';
import 'package:shared_preferences/shared_preferences.dart';

class OverlayService {
  static const String PREF_OVERLAY_ENABLED = "overlay_enabled";
  
  /// Shows the overlay with a small floating button
  Future<void> showOverlay() async {
    // Check if overlay is already active
    final bool isActive = await FlutterOverlayWindow.isActive();
    if (isActive == true) {
      return;
    }
    
    // Check permissions
    if (!await FlutterOverlayWindow.isPermissionGranted()) {
      final bool permissionGranted = await FlutterOverlayWindow.requestPermission() as bool;
      if (!permissionGranted) {
        return;
      }
    }
    
    // Save preference that overlay is enabled
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(PREF_OVERLAY_ENABLED, true);
    
    // Show the overlay as a small button initially
    await FlutterOverlayWindow.showOverlay(
      height: 60,
      width: 60,
      enableDrag: true,
      alignment: OverlayAlignment.centerRight,
      positionGravity: PositionGravity.auto,
      flag: OverlayFlag.defaultFlag,
      overlayTitle: "Audio Capture",
      overlayContent: "Recording overlay active",
      visibility: NotificationVisibility.visibilitySecret,
    );
  }

  Future<void> closeOverlay() async {
    // Save preference that overlay is disabled
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(PREF_OVERLAY_ENABLED, false);
    
    await FlutterOverlayWindow.closeOverlay();
  }
  
  Future<bool> isOverlayEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(PREF_OVERLAY_ENABLED) ?? true; // Default to true
  }
  
  Future<void> minimizeOverlay() async {
    await FlutterOverlayWindow.shareData("minimize_overlay");
    await FlutterOverlayWindow.resizeOverlay(60, 60, true);
  }
  
  Future<void> expandOverlay() async {
    await FlutterOverlayWindow.resizeOverlay(200, 200, true);
  }
  
  Future<void> expandRecordOverlay() async {
    await FlutterOverlayWindow.resizeOverlay(200, 240, true);
  }
  
  Future<void> sendMessageToOverlay(String message) async {
    await FlutterOverlayWindow.shareData(message);
  }
}