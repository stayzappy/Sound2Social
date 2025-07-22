import 'dart:async';
import 'package:flutter/services.dart';
import 'utility_classes_and_methods.dart';

class NativeAudioRecorder {
  static const MethodChannel _channel = MethodChannel('com.example.audio/recorder');
  
  /// Starts recording audio.
  /// [source] can be 'mic' or 'internal'
  Future<String> startRecording({String source = 'mic', required String outputPath}) async {
    print('I HAVE BEEN CALLED(START RECORDING)');
    try {
      final result = await _channel.invokeMethod('startRecording', {
        'source': source,
        'outputPath': outputPath
      });
      return result;
    } on PlatformException catch (e) {
      throw 'Failed to start recording: ${e.message}';
    }
  }

  /// Stops the current recording.
  Future<String?> stopRecording() async {
    try {
      print('I HAVE BEEN CALLED(STOP RECORDING)');
      final result = await _channel.invokeMethod('stopRecording');
      return result;
    } on PlatformException catch (e) {
      throw 'Failed to stop recording: ${e.message}';
    }
  }

  /// Cancels the current recording.
  Future<void> cancelRecording() async {
    try {
      await _channel.invokeMethod('stopRecording');
    } on PlatformException catch (e) {
      throw 'Failed to cancel recording: ${e.message}';
    }
  }
}
