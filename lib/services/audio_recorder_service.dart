import 'dart:async';
import 'dart:isolate';
import 'dart:ui';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:flutter_overlay_window/flutter_overlay_window.dart';
import '../native_audio_recorder.dart';
import '../utility_classes_and_methods.dart';
import '../recording_event_listener.dart';
import 'package:record/record.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:io' show Platform;

class AudioRecorderService {
  static final AudioRecorderService instance = AudioRecorderService._internal();

  factory AudioRecorderService() => instance;

  AudioRecorderService._internal();

  final NativeAudioRecorder _recorder = NativeAudioRecorder();
  final _micRecorder = AudioRecorder();
  bool _isRecording = false;
  ReceivePort? _receivePort;
  String _recordingSource = 'internal'; // 'internal' or 'mic'

  Future<void> initOverlayCommunication() async {
    // Clean up any old port mapping
    IsolateNameServer.removePortNameMapping('overlay_to_main');

    _receivePort = ReceivePort();
    IsolateNameServer.registerPortWithName(_receivePort!.sendPort, 'overlay_to_main');

    _receivePort!.listen((message) async {
      print("Main App: received command from overlay -> $message");
      if (message is Map && message.containsKey('command') && message.containsKey('responsePort')) {
        final String command = message['command'];
        final SendPort responsePort = message['responsePort'];
        if (command == 'startRecording') {
          final result = await startRecording();
          if (result == null) {
            responsePort.send('recordingStarted');
          } else {
            responsePort.send('recordingFailed');
          }
        } else if (command == 'stopRecording') {
          await stopRecording();
        } else if (command == 'cancelRecording') {
          await cancelRecording();
        } else {
          print("Unknown command: $command");
        }
      } else {
        switch (message) {
          case 'startRecording':
            await startRecording();
            break;
          case 'stopRecording':
            await stopRecording();
            break;
          case 'cancelRecording':
            await cancelRecording();
            break;
          default:
            print("Unknown command: $message");
        }
      }
    });
  }

  Future<void> setRecordingSource(String source) async {
    _recordingSource = source;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('recording_source', source);
  }

  Future<String> getRecordingSource() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('recording_source') ?? 'internal';
  }

  Future<String?> startRecording() async {
    // Choose extension and encoder based on platform
    final isIOS = Platform.isIOS;
    final encoder = isIOS ? AudioEncoder.aacLc : AudioEncoder.opus;
    final extension = isIOS ? 'm4a' : 'opus';
    final baseDir = await FileManager.getDocumentPath();
    final timestamp = DateTime.now().toLocal().toIso8601String().replaceAll(':', '').replaceAll('-', '').replaceAll('.', '').substring(0, 15);
    final fileName = 'recording_' + timestamp + '.$extension';
    final outputPath = baseDir + '/$fileName';
    if (_isRecording) {
      print('Already recording. Ignoring start.');
      return null;
    }

    if (!await _requestPermissions()) {
      print('Microphone permission denied');
      return 'Permission denied';
    }

    try {
      final source = await getRecordingSource();
      print('Selected recording source: $source');
      if (source == 'internal') {
        print('Calling NativeAudioRecorder.startRecording()...');
        final result = await _recorder.startRecording(source: 'internal', outputPath: baseDir);
        print('Native start result: $result');
        if (result == null || result.toString().toLowerCase().contains('failed')) {
          return 'Failed to start recording: $result';
        }
      } else {
        // Use record package for microphone
        print('Starting microphone recording with record package...');
        await _micRecorder.start(
          RecordConfig(encoder: encoder),
          path: outputPath,
        );
      }
      _isRecording = true;
      return null;
    } catch (e) {
      _isRecording = false;
      print('Start recording error: $e');
      return 'Error: $e';
    }
  }

  Future<String?> stopRecording() async {
    if (!_isRecording) {
      print('stopRecording called but _isRecording is false');
      return null;
    }

    try {
      final source = await getRecordingSource();
      String? filePath;
      if (source == 'internal') {
        print('Calling NativeAudioRecorder.stopRecording()...');
        filePath = await _recorder.stopRecording();
        print('Recording stopped, file saved at: $filePath');
      } else {
        print('Stopping microphone recording with record package...');
        filePath = await _micRecorder.stop();
        print('Mic recording stopped, file saved at: $filePath');
      }
      _isRecording = false;
      recordingCompletedNotifier.value = !recordingCompletedNotifier.value;
      return filePath;
    } catch (e) {
      _isRecording = false;
      print('Error during stopRecording: $e');
      return null;
    }
  }

  Future<void> cancelRecording() async {
    if (!_isRecording) {
      print('cancelRecording called but _isRecording is false');
      return;
    }

    try {
      final source = await getRecordingSource();
      if (source == 'internal') {
        print('Calling NativeAudioRecorder.cancelRecording()...');
        await _recorder.cancelRecording();
        print('Recording cancelled.');
      } else {
        print('Cancelling microphone recording with record package...');
        await _micRecorder.cancel();
      }
    } catch (e) {
      print('Cancel recording error: $e');
    } finally {
      _isRecording = false;
    }
  }

  Future<bool> _requestPermissions() async {
    final status = await Permission.microphone.status;
    return status.isGranted || await Permission.microphone.request().isGranted;
  }

  void dispose() {
    _receivePort?.close();
    IsolateNameServer.removePortNameMapping('overlay_to_main');
    if (_isRecording) {
      _recorder.cancelRecording();
      _isRecording = false;
    }
  }
}
