import 'package:just_audio/just_audio.dart';
import 'package:flutter/foundation.dart';

class AudioPlayerManager extends ChangeNotifier {
  static final AudioPlayerManager _instance = AudioPlayerManager._internal();
  factory AudioPlayerManager() => _instance;
  AudioPlayerManager._internal() {
    _audioPlayer.playerStateStream.listen((state) {
      _isPlaying = state.playing && state.processingState != ProcessingState.completed;
      if (state.processingState == ProcessingState.completed) {
        stop();
      }
      notifyListeners();
    });
    // Notify listeners on every position update for real-time UI
    _audioPlayer.positionStream.listen((position) {
      notifyListeners();
    });
  }

  final AudioPlayer _audioPlayer = AudioPlayer();
  String? _currentAudioId;
  bool _isPlaying = false;

  String? get currentAudioId => _currentAudioId;
  bool get isPlaying => _isPlaying;
  Duration get position => _audioPlayer.position;
  Duration? get duration => _audioPlayer.duration;
  AudioPlayer get audioPlayer => _audioPlayer;

  Future<void> play(String audioId, String filePath) async {
    try {
      if (_currentAudioId != audioId) {
        await _audioPlayer.stop();
        await _audioPlayer.setFilePath(filePath);
        _currentAudioId = audioId;
      }
      await _audioPlayer.play();
      _isPlaying = true;
      notifyListeners();
    } on PlayerInterruptedException {
      // Loading was interrupted, ignore or log
      debugPrint('Audio loading was interrupted.');
    } catch (e) {
      debugPrint('Audio playback error: $e');
    }
  }

  Future<void> pause() async {
    await _audioPlayer.pause();
    _isPlaying = false;
    notifyListeners();
  }

  Future<void> stop() async {
    await _audioPlayer.stop();
    _isPlaying = false;
    _currentAudioId = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _audioPlayer.dispose();
    super.dispose();
  }
} 