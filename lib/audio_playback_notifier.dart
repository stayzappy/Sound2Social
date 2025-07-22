import 'package:flutter/foundation.dart';

/// Notifies which audio file is currently playing (by ID/path).
final ValueNotifier<String?> currentlyPlayingAudioId = ValueNotifier<String?>(null); 