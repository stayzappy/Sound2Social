// main.dart
import 'package:flutter/material.dart';
import 'package:flutter_overlay_window/flutter_overlay_window.dart';
import 'package:realtime_whatsapp_voicenote_maker/services/audio_recorder_service.dart';
import 'screens/library_screen.dart';
import 'screens/settings_screen.dart';
import 'widgets/expandable_overlay_widget.dart';
import 'package:flutter/services.dart';
import 'package:external_app_launcher/external_app_launcher.dart';
import 'package:permission_handler/permission_handler.dart';
import 'utility_classes_and_methods.dart';
import 'package:provider/provider.dart';
import 'services/audio_player_manager.dart';
import 'dart:async'; // Added for Timer
import 'package:shared_preferences/shared_preferences.dart';
import 'screens/custom_permission_page.dart';
import 'screens/splash_screen.dart';
import 'dart:io';
import 'package:just_audio/just_audio.dart';
import 'models/audio_file.dart';
import 'services/theme_provider.dart';
import 'package:intl/intl.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AudioRecorderService.instance.initOverlayCommunication();
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
        ChangeNotifierProvider(create: (_) => AudioPlayerManager()),
      ],
      child: MyApp(),
    ),
  );
}

class MyApp extends StatefulWidget {
  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  bool? isPermissionAccepted;
  bool _splashDone = false;
  List<AudioFile> _initialAudioFiles = [];

  String _formatDate(DateTime dateTime) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final fileDate = DateTime(dateTime.year, dateTime.month, dateTime.day);
    final timeFormat = DateFormat.jm();
    final formattedTime = timeFormat.format(dateTime);
    final diff = today.difference(fileDate).inDays;
    if (diff == 0) return 'Today at $formattedTime';
    if (diff == 1) return 'Yesterday at $formattedTime';
    return DateFormat("MMMM d 'at' h:mm a").format(dateTime);
  }

  Future<List<AudioFile>> _appInitialization() async {
    final dirPath = await FileManager.getDocumentPath();
    final directory = Directory(dirPath);
    final List<FileSystemEntity> files = directory.listSync();

    Future<String> _getDuration(String filePath) async {
      try {
        final player = AudioPlayer();
        final duration = await player.setFilePath(filePath);
        await player.dispose();
        if (duration == null) return '00:00';
        final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
        final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
        return '$minutes:$seconds';
      } catch (e) {
        return '00:00';
      }
    }

    final fileList = files.whereType<File>().toList();
    final durations = await Future.wait(fileList.map((file) => _getDuration(file.path)));

    final loadedAudioFiles = <AudioFile>[];
    for (int i = 0; i < fileList.length; i++) {
      final file = fileList[i];
      final stat = file.statSync();
      final title = file.uri.pathSegments.last.split('.').first;
      final date = _formatDate(stat.modified);
      final duration = durations[i];
      loadedAudioFiles.add(AudioFile(
        id: file.path,
        title: title,
        date: date,
        duration: duration,
      ));
    }
    // Sort newest to oldest
    loadedAudioFiles.sort((a, b) {
      final aFile = File(a.id);
      final bFile = File(b.id);
      final aDate = aFile.statSync().modified;
      final bDate = bFile.statSync().modified;
      return bDate.compareTo(aDate);
    });
    return loadedAudioFiles;
  }

  @override
  void initState() {
    super.initState();
    _checkPermissionAccepted();
  }

  Future<void> _checkPermissionAccepted() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      isPermissionAccepted = prefs.getBool('permissions_accepted') ?? false;
    });
  }

  void _onPermissionsGranted() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('permissions_accepted', true);
    setState(() {
      isPermissionAccepted = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final themeProvider = Provider.of<ThemeProvider>(context);
    if (!_splashDone) {
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        home: SplashScreen(
          initializationFuture: _appInitialization().then((files) {
            _initialAudioFiles = files;
          }),
          onFinish: () => setState(() => _splashDone = true),
        ),
      );
    }
    if (isPermissionAccepted == null) {
      return MaterialApp(home: Scaffold(body: Center(child: CircularProgressIndicator())));
    }
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        fontFamily: 'NimbusSans',
        primaryColor: themeProvider.primaryColor,
        colorScheme: ColorScheme.light(
          primary: themeProvider.primaryColor,
          secondary: const Color(0xFFEF4444),
          onPrimary: Colors.white,
          onSecondary: Colors.white,
        ),
        appBarTheme: AppBarTheme(
          backgroundColor: themeProvider.primaryColor,
          foregroundColor: Colors.white,
          titleTextStyle: const TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 20,
            color: Colors.white,
          ),
        ),
        scaffoldBackgroundColor: Colors.white,
        textTheme: const TextTheme(
          displayLarge: TextStyle(fontWeight: FontWeight.bold),
          displayMedium: TextStyle(fontWeight: FontWeight.bold),
          displaySmall: TextStyle(fontWeight: FontWeight.bold),
          headlineLarge: TextStyle(fontWeight: FontWeight.bold),
          headlineMedium: TextStyle(fontWeight: FontWeight.bold),
          headlineSmall: TextStyle(fontWeight: FontWeight.bold),
          titleLarge: TextStyle(fontWeight: FontWeight.bold),
          titleMedium: TextStyle(fontWeight: FontWeight.bold),
          titleSmall: TextStyle(fontWeight: FontWeight.bold),
          bodyLarge: TextStyle(fontWeight: FontWeight.bold),
          bodyMedium: TextStyle(fontWeight: FontWeight.bold),
          bodySmall: TextStyle(fontWeight: FontWeight.bold),
          labelLarge: TextStyle(fontWeight: FontWeight.bold),
          labelMedium: TextStyle(fontWeight: FontWeight.bold),
          labelSmall: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      home: isPermissionAccepted!
          ? AudioCaptureApp(isOverlay: false, initialAudioFiles: _initialAudioFiles)
          : CustomPermissionPage(),
    );
  }
}

// This is the separate entry point for the overlay
@pragma("vm:entry-point")
void overlayMain() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: ExpandableOverlayWidget(),
    ),
  );
}

class AudioCaptureApp extends StatelessWidget {
  final bool isOverlay;
  final List<AudioFile> initialAudioFiles;

  AudioCaptureApp({Key? key, required this.isOverlay, this.initialAudioFiles = const []}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return MainScreen(initialAudioFiles: initialAudioFiles);
  }
}

class MainScreen extends StatefulWidget {
  final List<AudioFile> initialAudioFiles;
  MainScreen({Key? key, this.initialAudioFiles = const []}) : super(key: key);
  @override
  _MainScreenState createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> with WidgetsBindingObserver {
  int _currentIndex = 0;
  late final List<Widget> _screens;
  bool _isOverlayActive = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _screens = [
      LibraryScreen(initialAudioFiles: widget.initialAudioFiles),
      Container(), // Placeholder for record screen
      SettingsScreen(),
    ];
    FlutterOverlayWindow.overlayListener.listen((event) {
      if (event == "overlay_closed") {
        setState(() {
          _isOverlayActive = false;
        });
      }
    });
    _ensureOverlay(); // Only show overlay if not already active
  }
  
  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
  
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.resumed) {
      _ensureOverlay();
    }
  }

  Future<void> _startOverlayAutomatically() async {
    // Check if overlay is already active
    await _checkOverlayStatus();
    // Always show overlay on resume or launch
    await _showOverlay();
  }

  // void _setupOverlayListener() {
  //   FlutterOverlayWindow.overlayListener.listen((event) {
  //     if (event == "overlay_closed") {
  //       setState(() {
  //         _isOverlayActive = false;
  //       });
  //       print('Overlay closed');
  //     }
  //   });
  // }

  Future<void> _bringAppToForeground() async {
    try {
      // Use external_app_launcher to bring app to foreground
      final appPackageName = 'com.zappy.sound2social';
      if (appPackageName != null) {
        await LaunchApp.openApp(
          androidPackageName: appPackageName,
          openStore: false,
        );
        print('Launched app with package name: $appPackageName');
      }
    } catch (e) {
      print('Error bringing app to foreground: $e');
    }
  }

  Future<void> _checkOverlayStatus() async {
    final isActive = await FlutterOverlayWindow.isActive();
    setState(() {
      _isOverlayActive = isActive;
    });
  }

  // New function to just show the overlay (without toggling)
  Future<void> _showOverlay() async {
    // Request permission if not granted
    final bool hasPermission =
        await FlutterOverlayWindow.isPermissionGranted();
    if (!hasPermission) {
      final bool permissionGranted =
          await FlutterOverlayWindow.requestPermission() as bool;
      if (!permissionGranted) {
        // Permission denied, show message
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text('Overlay permission required to record audio')));
        }
        return;
      }
    }

    // Show overlay using the separate entry point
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

    setState(() {
      _isOverlayActive = true;
    });
  }

  Future<void> _toggleOverlay() async {
    if (_isOverlayActive) {
      // Close overlay
      await FlutterOverlayWindow.closeOverlay();
      setState(() {
        _isOverlayActive = false;
      });
    } else {
      await _showOverlay();
    }
  }

  Future<void> _ensureOverlay() async {
    final isActive = await FlutterOverlayWindow.isActive();
    if (!isActive) {
      await _showOverlay();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _screens[_currentIndex],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (index) {
          if (index == 1) {
            showModalBottomSheet(
              context: context,
              isScrollControlled: true,
              backgroundColor: Colors.transparent,
              builder: (context) => InAppRecordBottomSheet(),
            );
          } else {
            setState(() => _currentIndex = index);
          }
        },
        backgroundColor: Theme.of(context).colorScheme.primary,
        selectedItemColor: Colors.white,
        unselectedItemColor: Colors.white.withOpacity(0.6),
        selectedLabelStyle: const TextStyle(fontWeight: FontWeight.bold),
        unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.bold),
        items: [
          const BottomNavigationBarItem(
            icon: Icon(Icons.library_music),
            label: 'Library',
          ),
          BottomNavigationBarItem(
            icon: Container(
              height: 40,
              width: 40,
              decoration: BoxDecoration(
                color: const Color(0xFFEF4444),
                shape: BoxShape.circle,
              ),
              child: Center(
                child: Container(
                  height: 20,
                  width: 20,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ),
            label: 'Record',
          ),
          const BottomNavigationBarItem(
            icon: Icon(Icons.settings),
            label: 'Settings',
          ),
        ],
      ),
    );
  }
}

class InAppRecordBottomSheet extends StatefulWidget {
  @override
  State<InAppRecordBottomSheet> createState() => _InAppRecordBottomSheetState();
}

class _InAppRecordBottomSheetState extends State<InAppRecordBottomSheet> with WidgetsBindingObserver {
  bool _isRecording = false;
  String _recordDuration = '00:00';
  Timer? _uiTimer;
  int _durationSeconds = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    _stopUiTimer();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _startUiTimer() {
    _uiTimer?.cancel();
    _durationSeconds = 0;
    _uiTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      setState(() {
        final minutes = (_durationSeconds ~/ 60).toString().padLeft(2, '0');
        final seconds = (_durationSeconds % 60).toString().padLeft(2, '0');
        _recordDuration = '$minutes:$seconds';
        _durationSeconds++;
      });
    });
  }

  void _stopUiTimer() {
    _uiTimer?.cancel();
    _uiTimer = null;
  }

  Future<void> _toggleRecording() async {
    if (_isRecording) {
      await AudioRecorderService.instance.stopRecording();
      _stopUiTimer();
      setState(() {
        _isRecording = false;
        _recordDuration = '00:00';
      });
    } else {
      await AudioRecorderService.instance.startRecording();
      _startUiTimer();
      setState(() {
        _isRecording = true;
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused && _isRecording) {
      // Optionally: show a notification or keep recording in background
    }
    if (state == AppLifecycleState.resumed && _isRecording) {
      // Optionally: update UI or timer
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: const EdgeInsets.fromLTRB(24, 32, 24, 32 + 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                _isRecording ? 'Recording...' : 'Record Audio',
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              IconButton(
                icon: Icon(Icons.close),
                onPressed: () async {
                  if (_isRecording) await AudioRecorderService.instance.stopRecording();
                  Navigator.pop(context);
                },
              ),
            ],
          ),
          const SizedBox(height: 24),
          Text(
            _recordDuration,
            style: const TextStyle(fontSize: 48, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 40),
          GestureDetector(
            onTap: _toggleRecording,
            child: Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: _isRecording ? Colors.red : Theme.of(context).colorScheme.primary,
                shape: BoxShape.circle,
              ),
              child: Icon(
                _isRecording ? Icons.stop : Icons.mic,
                color: Colors.white,
                size: 40,
              ),
            ),
          ),
          const SizedBox(height: 24),
          if (_isRecording)
            Text(
              'Recording... Minimize to record app audio (Android 10+ only)',
              style: TextStyle(color: Colors.grey[700]),
              textAlign: TextAlign.center,
            ),
        ],
      ),
    );
  }
}