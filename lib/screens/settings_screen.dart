// screens/settings_screen.dart
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/audio_recorder_service.dart';
import 'dart:io';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter_overlay_window/flutter_overlay_window.dart';
import 'package:provider/provider.dart';
import '../services/theme_provider.dart';
import 'package:url_launcher/url_launcher.dart' as url_launcher;
import 'package:flutter/gestures.dart';

class SettingsScreen extends StatefulWidget {
  @override
  _SettingsScreenState createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  // Sample settings
  bool _highQualityRecording = true;
  bool _noiseReduction = true;
  String _fileFormat = 'MP3';
  String _saveLocation = 'Internal Storage';
  String _recordingSource = 'mic';
  int? _androidSdkInt;
  String _selectedFormat = 'opus'; // Add this to your SettingsScreen state

  @override
  void initState() {
    super.initState();
    _loadRecordingSource();
    _loadAndroidVersion();
    _fetchAndroidSdkInt();
  }

  Future<void> _loadAndroidVersion() async {
    if (Platform.isAndroid) {
      final info = await DeviceInfoPlugin().androidInfo;
      setState(() {
        _androidSdkInt = info.version.sdkInt;
      });
    }
  }

  Future<void> _loadRecordingSource() async {
    final prefs = await SharedPreferences.getInstance();
    String? saved = prefs.getString('recording_source');
    if (saved != null) {
      setState(() {
        _recordingSource = saved;
      });
    } else {
      // Set default: internal for Android 10+, mic otherwise
      if (Platform.isAndroid && _androidSdkInt != null && _androidSdkInt! >= 29) {
        setState(() {
          _recordingSource = 'internal';
        });
        await prefs.setString('recording_source', 'internal');
      } else {
        setState(() {
          _recordingSource = 'mic';
        });
        await prefs.setString('recording_source', 'mic');
      }
    }
  }

  Future<void> _saveRecordingSource(String value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('recording_source', value);
    setState(() {
      _recordingSource = value;
    });
  }

  Future<void> _fetchAndroidSdkInt() async {
    if (Platform.isAndroid) {
      final deviceInfo = DeviceInfoPlugin();
      final androidInfo = await deviceInfo.androidInfo;
      setState(() {
        _androidSdkInt = androidInfo.version.sdkInt;
      });
    }
  }

  int getAndroidSdkInt() {
    if (!Platform.isAndroid) return 0;
    final match = RegExp(r'SDK (\d+)').firstMatch(Platform.version);
    if (match != null) {
      return int.tryParse(match.group(1)!) ?? 0;
    }
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Settings'),
      ),
      body: ListView(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16.0, horizontal: 16.0),
            child: Text(
              'Recording',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Recording Format Option
              ListTile(
                title: const Text('Recording Format'),
                subtitle: Text(_selectedFormat == 'opus' ? 'Opus' : 'Mp3'),
                trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                onTap: () async {
                  final result = await showModalBottomSheet<String>(
                    context: context,
                    builder: (context) => Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ListTile(
                          leading: Radio<String>(
                            value: 'opus',
                            groupValue: _selectedFormat,
                            onChanged: (val) {
                              Navigator.pop(context, val);
                            },
                          ),
                          title: const Text('Opus'),
                          subtitle: const Text('High quality, small size'),
                          onTap: () => Navigator.pop(context, 'opus'),
                        ),
                        ListTile(
                          leading: Radio<String>(
                            value: 'mp3',
                            groupValue: _selectedFormat,
                            onChanged: null,
                          ),
                          title: Row(
                            children: [
                              const Text('Mp3', style: TextStyle(color: Colors.grey)),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: Colors.orange,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Text('PRO', style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)),
                              ),
                            ],
                          ),
                          subtitle: const Text('Universal, larger size', style: TextStyle(color: Colors.grey)),
                          enabled: false,
                          trailing: null,
                        ),
                      ],
                    ),
                  );
                  if (result != null && result != _selectedFormat) {
                    setState(() {
                      _selectedFormat = result;
                    });
                  }
                },
              ),
              ListTile(
                title: const Text('Recording Source'),
                subtitle: Text(_recordingSource == 'internal' ? 'Internal (App Audio)' : 'Microphone'),
                trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                onTap: () async {
                  final isAndroid10Plus = Platform.isAndroid && _androidSdkInt != null && _androidSdkInt! >= 29;
                  final isIOS = Platform.isIOS;
                  final result = await showModalBottomSheet<String>(
                    context: context,
                    builder: (context) => Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ListTile(
                          leading: Radio<String>(
                            value: 'internal',
                            groupValue: _recordingSource,
                            onChanged: (isAndroid10Plus ? (val) => Navigator.pop(context, val) : null),
                          ),
                          title: const Text('Internal (App Audio)'),
                          subtitle: const Text('Record audio from other apps (Android 10+ only)'),
                          enabled: isAndroid10Plus,
                          onTap: isAndroid10Plus ? () => Navigator.pop(context, 'internal') : null,
                        ),
                        ListTile(
                          leading: Radio<String>(
                            value: 'mic',
                            groupValue: _recordingSource,
                            onChanged: (val) => Navigator.pop(context, val),
                          ),
                          title: const Text('Microphone'),
                          subtitle: const Text('Record using device microphone'),
                          onTap: () => Navigator.pop(context, 'mic'),
                        ),
                      ],
                    ),
                  );
                  if (result != null && result != _recordingSource) {
                    await _saveRecordingSource(result);
                  }
                },
              ),
              SwitchListTile(
                title: Text('High Quality Recording'),
                subtitle: Text('Record audio in high quality (uses more storage)'),
                value: _highQualityRecording,
                onChanged: (value) {
                  setState(() {
                    _highQualityRecording = value;
                  });
                },
                activeColor: Theme.of(context).colorScheme.primary,
              ),
              SwitchListTile(
                title: Text('Noise Reduction'),
                subtitle: Text('Apply noise reduction to recordings'),
                value: _noiseReduction,
                onChanged: (value) {
                  setState(() {
                    _noiseReduction = value;
                  });
                },
                activeColor: Theme.of(context).colorScheme.primary,
              ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16.0, horizontal: 16.0),
                child: Text(
                  'App',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
              ),
              ListTile(
                title: const Text('App Theme'),
                subtitle: Text(Provider.of<ThemeProvider>(context).selectedName),
                trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                onTap: () async {
                  final themeProvider = Provider.of<ThemeProvider>(context, listen: false);
                  final result = await showModalBottomSheet<String>(
                    context: context,
                    builder: (context) => Column(
                      mainAxisSize: MainAxisSize.min,
                      children: ThemeProvider.themeColors.entries.map((entry) {
                        return ListTile(
                          leading: CircleAvatar(backgroundColor: entry.value),
                          title: Text(entry.key),
                          trailing: themeProvider.selectedName == entry.key
                              ? const Icon(Icons.check, color: Colors.green)
                              : null,
                          onTap: () => Navigator.pop(context, entry.key),
                        );
                      }).toList(),
                    ),
                  );
                  if (result != null && result != themeProvider.selectedName) {
                    themeProvider.setTheme(result);
                  }
                },
              ),
              ListTile(
                title: const Text('About'),
                trailing: const Icon(Icons.info_outline),
                onTap: () async {
                  showModalBottomSheet(
                    context: context,
                    isScrollControlled: true,
                    shape: const RoundedRectangleBorder(
                      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                    ),
                    builder: (context) => DraggableScrollableSheet(
                      expand: false,
                      initialChildSize: 0.6,
                      minChildSize: 0.4,
                      maxChildSize: 0.95,
                      builder: (context, scrollController) => SingleChildScrollView(
                        controller: scrollController,
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Center(
                              child: Container(
                                width: 60,
                                height: 6,
                                margin: const EdgeInsets.only(bottom: 24),
                                decoration: BoxDecoration(
                                  color: Colors.grey[300],
                                  borderRadius: BorderRadius.circular(3),
                                ),
                              ),
                            ),
                            Center(
                              child: Text(
                                'About This App',
                                style: Theme.of(context).textTheme.titleLarge?.copyWith(fontSize: 22),
                              ),
                            ),
                            const SizedBox(height: 24),
                            Text(
                              'Sound2Social lets you capture any sound from your device or microphone and share it instantly. Record internal audio (Android 10+), voice notes, and more. Organize, rename, and share your recordings to WhatsApp and other platforms.',
                              style: Theme.of(context).textTheme.bodyLarge,
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'How to Use:',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              '1. Tap the record button to start capturing audio.\n'
                              '2. Choose your recording source (internal or microphone) in settings.\n'
                              '3. View, rename, or delete your recordings in the library.\n'
                              '4. Share recordings directly to WhatsApp or other apps.\n'
                              '5. Use the overlay for quick access while using other apps.',
                              style: Theme.of(context).textTheme.bodyLarge,
                            ),
                            const SizedBox(height: 24),
                            Text(
                              'Version: 1.0.0', // You can update this dynamically if needed
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                            const SizedBox(height: 24),
                            Text(
                              'Note:',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Some apps (like YouTube) restrict internal/direct audio capture. This is not a bug in Sound2Social, but a policy from those apps. Internal audio capture on such apps will not be possible. For these apps, microphone recording still works.',
                              style: Theme.of(context).textTheme.bodyLarge,
                            ),
                            const SizedBox(height: 24),
                            RichText(
                              text: TextSpan(
                                style: Theme.of(context).textTheme.bodyMedium,
                                children: [
                                  const TextSpan(
                                    text: 'Built by: ZappyTheDev, Check out more of my works ',
                                  ),
                                  TextSpan(
                                    text: 'here',
                                    style: TextStyle(
                                      color: Theme.of(context).primaryColor,
                                      decoration: TextDecoration.underline,
                                    ),
                                    recognizer: TapGestureRecognizer()
                                      ..onTap = () async {
                                        final url = Uri.parse('https://apkpure.com/developer?id=37359732');
                                        if (await url_launcher.canLaunchUrl(url)) {
                                          await url_launcher.launchUrl(url);
                                        }
                                      },
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
              if (Platform.isAndroid)
                ElevatedButton(
                  onPressed: () async {
                    bool overlayGranted = await FlutterOverlayWindow.isPermissionGranted();
                    if (!overlayGranted) {
                      overlayGranted = await FlutterOverlayWindow.requestPermission() == true;
                    }
                    if (!overlayGranted && context.mounted) {
                      showDialog(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: const Text('Appear on Top Permission'),
                          content: const Text('To enable the overlay, please toggle the switch for this app in your device settings. If you need help, follow the on-screen instructions.'),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.of(ctx).pop(),
                              child: const Text('OK'),
                            ),
                          ],
                        ),
                      );
                    } else if (overlayGranted && context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Appear on Top permission is already granted!'),
                          duration: Duration(seconds: 2),
                        ),
                      );
                    }
                  },
                  child: const Text('Request Appear on Top Permission'),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
      child: Text(
        title,
        style: TextStyle(
          color: const Color(0xFF1E3A8A),
          fontWeight: FontWeight.bold,
          fontSize: 16,
        ),
      ),
    );
  }

  void _showFormatOptions() {
    showDialog(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text('Choose File Format'),
        children: ['MP3', 'WAV', 'AAC', 'FLAC'].map((format) {
          return SimpleDialogOption(
            onPressed: () {
              setState(() {
                _fileFormat = format;
              });
              Navigator.pop(context);
            },
            child: Text(format),
          );
        }).toList(),
      ),
    );
  }

  void _showLocationOptions() {
    showDialog(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text('Save Location'),
        children: ['Internal Storage', 'SD Card', 'Cloud Storage'].map((location) {
          return SimpleDialogOption(
            onPressed: () {
              setState(() {
                _saveLocation = location;
              });
              Navigator.pop(context);
            },
            child: Text(location),
          );
        }).toList(),
      ),
    );
  }

  // Add this method to show the source selection dialog
  void _showSourceOptions() {
    final isAndroid = Platform.isAndroid;
    final isIOS = Platform.isIOS;
    final internalSupported = isAndroid && (_androidSdkInt ?? 0) >= 29;
    showDialog(
      context: context,
      builder: (context) {
        String tempSource = _recordingSource;
        return StatefulBuilder(
          builder: (context, setState) => SimpleDialog(
            title: Text('Select Recording Source'),
            contentPadding: const EdgeInsets.symmetric(vertical: 8, horizontal: 0),
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8.0),
                child: RadioListTile<String>(
                  value: 'internal',
                  groupValue: tempSource,
                  title: Text('Internal Audio'),
                  subtitle: Text(
                    internalSupported
                      ? 'Best/direct audio quality, app audio only'
                      : (isIOS
                          ? 'Not supported on iPhone/iOS'
                          : 'Not supported on Android versions below 10'),
                  ),
                  onChanged: internalSupported
                      ? (value) {
                          setState(() => tempSource = value!);
                          _saveRecordingSource(value!);
                          Navigator.pop(context);
                        }
                      : null,
                  dense: true,
                  visualDensity: VisualDensity.compact,
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8.0),
                child: RadioListTile<String>(
                  value: 'mic',
                  groupValue: tempSource,
                  title: Text('Microphone (Legacy)'),
                  subtitle: Text('Good for voice, may capture background noise'),
                  onChanged: (value) {
                    setState(() => tempSource = value!);
                    _saveRecordingSource(value!);
                    Navigator.pop(context);
                  },
                  dense: true,
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}