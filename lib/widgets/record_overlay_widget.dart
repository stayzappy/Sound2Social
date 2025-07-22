import 'dart:async';
import 'dart:isolate';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_overlay_window/flutter_overlay_window.dart';

class RecordOverlayWidget extends StatefulWidget {
  final VoidCallback onClose;

  const RecordOverlayWidget({Key? key, required this.onClose})
    : super(key: key);

  @override
  _RecordOverlayWidgetState createState() => _RecordOverlayWidgetState();
}

class _RecordOverlayWidgetState extends State<RecordOverlayWidget> {
  SendPort? _mainAppPort;
  bool _isRecording = false;
  String _recordDuration = '00:00';
  Timer? _uiTimer;
  int _durationSeconds = 0;
  ReceivePort? _responsePort;

  @override
  void initState() {
    super.initState();
    _setupCommunication();
  }

  Future<void> _setupCommunication() async {
    // Wait a moment for the main app to register the port
    await Future.delayed(const Duration(milliseconds: 300));
    final port = IsolateNameServer.lookupPortByName('overlay_to_main');
    if (port == null) {
      print("Overlay: main app port not found");
    } else {
      print("Overlay: obtained main app SendPort");
    }
    setState(() {
      _mainAppPort = port;
    });
  }

  void _sendCommand(String command, {SendPort? responsePort}) {
    print("Overlay: sending command -> $command");
    if (responsePort != null) {
      _mainAppPort?.send({'command': command, 'responsePort': responsePort});
    } else {
      _mainAppPort?.send(command);
    }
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

  void _toggleRecording() async {
    if (_isRecording) {
      _sendCommand("stopRecording");
      _stopUiTimer();
      setState(() {
        _isRecording = false;
        _recordDuration = '00:00';
      });
    } else {
      // Two-way communication: create a ReceivePort for the response
      _responsePort = ReceivePort();
      _responsePort!.listen((message) {
        if (message == 'recordingStarted') {
          _startUiTimer();
          setState(() {
            _isRecording = true;
          });
        } else if (message == 'recordingFailed') {
          setState(() {
            _isRecording = false;
          });
          // Optionally show a message: Recording did not start
        }
        _responsePort?.close();
        _responsePort = null;
      });
      _sendCommand("startRecording", responsePort: _responsePort!.sendPort);
    }
  }

  void _cancelRecording() {
    _sendCommand("cancelRecording");
    _stopUiTimer();
    setState(() {
      _isRecording = false;
      _recordDuration = '00:00';
    });
  }

  @override
  void dispose() {
    _stopUiTimer();
    _responsePort?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: Center(
        child: Container(
          width: 200,
          constraints: const BoxConstraints(
            maxHeight: 300, // Limit the height to avoid overflow
          ),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          decoration: BoxDecoration(
            color: const Color(0xFF1E3A8A),
            borderRadius: BorderRadius.circular(12),
          ),
          child: SingleChildScrollView(
            // Prevents RenderFlex overflow
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      _isRecording ? 'Recording...' : 'Ready',
                      style: const TextStyle(color: Colors.white, fontSize: 16),
                    ),
                    IconButton(
                      icon: const Icon(
                        Icons.close,
                        color: Colors.white,
                        size: 20,
                      ),
                      onPressed: () {
                        if (_isRecording) _cancelRecording();
                        widget.onClose();
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 40),
                Text(
                  _recordDuration,
                  style: const TextStyle(color: Colors.white, fontSize: 22),
                ),
                const SizedBox(height: 40),
                GestureDetector(
                  onTap: _toggleRecording,
                  child: Container(
                    width: 60,
                    height: 60,
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color:
                              _isRecording
                                  ? Colors.white
                                  : const Color(0xFFEF4444),
                          shape:
                              _isRecording
                                  ? BoxShape.rectangle
                                  : BoxShape.circle,
                        ),
                        child:
                            _isRecording
                                ? const Icon(
                                  Icons.stop,
                                  color: Color(0xFFEF4444),
                                )
                                : null,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
