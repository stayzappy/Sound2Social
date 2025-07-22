import 'package:flutter/foundation.dart';

/// Used to notify UI (like LibraryScreen) when a new file is saved.
final ValueNotifier<bool> recordingCompletedNotifier = ValueNotifier(false);
