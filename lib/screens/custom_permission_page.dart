import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:flutter_overlay_window/flutter_overlay_window.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../main.dart';
import 'dart:io';

class CustomPermissionPage extends StatefulWidget {
  CustomPermissionPage({Key? key}) : super(key: key);

  @override
  State<CustomPermissionPage> createState() => _CustomPermissionPageState();
}

class _CustomPermissionPageState extends State<CustomPermissionPage> {
  bool _requesting = false;
  bool _overlayRequested = false;

  Future<void> _requestPermissions() async {
    setState(() => _requesting = true);
    // Request storage and microphone
    final storageStatus = await Permission.storage.request();
    final micStatus = await Permission.microphone.request();
    if (!storageStatus.isGranted || !micStatus.isGranted) {
      await showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Permissions Required'),
          content: const Text('Storage and Microphone permissions are required to use this app. The app will now exit.'),
          actions: [
            TextButton(
              onPressed: () => exit(0),
              child: const Text('Exit'),
            ),
          ],
        ),
      );
      return;
    }
    // Mark onboarding complete and navigate immediately
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('permissions_accepted', true);
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => AudioCaptureApp(isOverlay: false)),
    );
    // Request overlay permission after navigation (non-blocking, only once)
    if (!_overlayRequested) {
      _overlayRequested = true;
      _requestOverlayPermission();
    }
  }

  Future<void> _requestOverlayPermission() async {
    if (!mounted) return;
    try {
      bool overlayGranted = await FlutterOverlayWindow.isPermissionGranted();
      if (!overlayGranted) {
        overlayGranted = await FlutterOverlayWindow.requestPermission() == true;
      }
      if (!overlayGranted) {
        // Show dialog in the main app context if needed
        // This will be handled by the settings button instead
      }
    } catch (_) {
      // Ignore overlay permission errors
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Icon(Icons.verified_user, size: 80, color: theme.primaryColor),
              const SizedBox(height: 32),
              Text(
                'Permissions Required',
                style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              Text(
                'To use all features, the app needs the following permissions:',
                style: theme.textTheme.titleMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 32),
              _PermissionTile(
                icon: Icons.sd_storage,
                title: 'Storage',
                description: 'Save and access your audio files.',
              ),
              _PermissionTile(
                icon: Icons.mic,
                title: 'Microphone',
                description: 'Record audio and voice notes.',
              ),
              _PermissionTile(
                icon: Icons.layers,
                title: 'Appear on Top',
                description: 'Show the recording overlay on top of other apps.',
              ),
              const SizedBox(height: 40),
              ElevatedButton(
                onPressed: _requesting ? null : _requestPermissions,
                child: _requesting
                    ? const SizedBox(height: 24, width: 24, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Text('Next'),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PermissionTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String description;
  const _PermissionTile({required this.icon, required this.title, required this.description});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: theme.primaryColor, size: 32),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                Text(description, style: theme.textTheme.bodyMedium),
              ],
            ),
          ),
        ],
      ),
    );
  }
} 