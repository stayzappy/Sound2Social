import 'package:flutter/material.dart';
import 'package:flutter_overlay_window/flutter_overlay_window.dart';
import 'record_overlay_widget.dart';
import 'package:external_app_launcher/external_app_launcher.dart';

class ExpandableOverlayWidget extends StatefulWidget {
  const ExpandableOverlayWidget({Key? key}) : super(key: key);

  @override
  _ExpandableOverlayWidgetState createState() =>
      _ExpandableOverlayWidgetState();
}

class _ExpandableOverlayWidgetState extends State<ExpandableOverlayWidget>
    with SingleTickerProviderStateMixin {
  bool _isExpanded = false;
  bool _showRecordView = false;
  bool _isDragging = false;
  double _leftEdgeLimit = 0;
  double _rightEdgeLimit = 0;
  final double _closeThreshold = 100.0; // Distance threshold to close

  @override
  void initState() {
    super.initState();
    _listenToMainApp();
  }

  void _listenToMainApp() {
    FlutterOverlayWindow.overlayListener.listen((event) {
      if (event == "minimize_overlay") {
        setState(() {
          _isExpanded = false;
          _showRecordView = false;
        });
        _resizeToSmall();
      }
    });
  }

  void _updateScreenLimits() {
    // Get screen width using MediaQuery
    final screenWidth = MediaQuery.of(context).size.width;
    _leftEdgeLimit = 0;
    _rightEdgeLimit = screenWidth;
  }

  void _toggleExpanded() {
    setState(() {
      _isExpanded = !_isExpanded;
      if (_isExpanded) {
        _resizeToExpanded();
      } else {
        _resizeToSmall();
      }
    });
  }

  void _resizeToSmall() {
    FlutterOverlayWindow.resizeOverlay(60, 60, true);
  }

  void _resizeToExpanded() {
    FlutterOverlayWindow.resizeOverlay(200, 200, true);
  }

  void _showRecordOverlay() {
    setState(() {
      _showRecordView = true;
      _isExpanded = false;
    });
    FlutterOverlayWindow.resizeOverlay(200, 240, true);
  }

  void _handleHomeButton() async {
    print('button clicked');
    try {
      // Use external_app_launcher to launch the main app
      try {
        final appPackageName = 'com.zappy.sound2social';
        if (appPackageName != null) {
          await LaunchApp.openApp(
            androidPackageName: appPackageName,
            openStore: false,
          );
          print('Launched app with package name: $appPackageName');
        }
      } catch (e) {
        print('Error in _handleHomeButton: $e');
      }
      
      setState(() {
        _isExpanded = false;
        _showRecordView = false;
      });
      _resizeToSmall();
    } catch (e) {
      print('Error in _handleHomeButton: $e');
    }
  }

  void _handleCancelButton() {
    _toggleExpanded();
  }

  void _closeOverlay() async {
    try {
      await FlutterOverlayWindow.closeOverlay();
    } catch (e) {
      print('Error closing overlay: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_showRecordView) {
      return RecordOverlayWidget(
        onClose: () {
          setState(() {
            _showRecordView = false;
          });
          _resizeToSmall();
        },
      );
    }

    return Material(
      color: Colors.transparent,
      child: _isExpanded ? _buildExpandedOverlay() : _buildCollapsedOverlay(),
    );
  }

  Widget _buildCollapsedOverlay() {
    return GestureDetector(
      onPanStart: (details) {
        setState(() {
          _isDragging = true;
        });
      },
      onPanUpdate: (details) {
        // Let the system handle actual dragging
      },
      onPanEnd: (details) {
        // Check if velocity is high enough to consider it a "fling" to close
        if (_isDragging && details.velocity.pixelsPerSecond.distance > _closeThreshold) {
          _closeOverlay();
        }
        setState(() {
          _isDragging = false;
        });
      },
      onTap: _isDragging ? null : _toggleExpanded,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // The bubble
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              color: const Color(0xFF1E3A8A),
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.2),
                  blurRadius: 5,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Icon(
              _isDragging ? Icons.close : Icons.touch_app,
              color: Colors.white,
              size: 30,
            ),
          ),
          
          // Visual hint when dragging
          if (_isDragging)
            Container(
              width: 70,
              height: 70,
              decoration: BoxDecoration(
                color: Colors.transparent,
                shape: BoxShape.circle,
                border: Border.all(
                  color: Colors.red,
                  width: 2,
                ),
              ),
            ),
        ],
      ),
    );
  }

    // Add this to the _buildExpandedOverlay method
Widget _buildExpandedOverlay() {
  return LayoutBuilder(
    builder: (context, constraints) {
      // Get the screen width
      final screenWidth = MediaQuery.of(context).size.width;
      
      // Get the current position of the widget
      final box = context.findRenderObject() as RenderBox?;
      final offset = box?.localToGlobal(Offset.zero) ?? Offset.zero;
      
      // Calculate how far off-screen we are (if at all)
      double leftOverflow = offset.dx < 0 ? -offset.dx : 0;
      double rightOverflow = (offset.dx + 200) > screenWidth ? 
          (offset.dx + 200) - screenWidth : 0;
      
      // Create appropriate padding to keep the widget on screen
      EdgeInsets edgeInsets = EdgeInsets.only(
        left: leftOverflow,
        right: rightOverflow
      );
      
      // Return the widget with padding to keep it on screen
      return Padding(
        padding: edgeInsets,
        child: Container(
          padding: const EdgeInsets.all(16),
          width: 200,
          height: 200,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.2),
                blurRadius: 10,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Expanded(
                child: _buildButton(
                  icon: Icons.fiber_manual_record,
                  color: const Color(0xFFEF4444),
                  label: 'Record',
                  onTap: _showRecordOverlay,
                ),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: _buildButton(
                  icon: Icons.home,
                  color: const Color(0xFF1E3A8A),
                  label: 'Home',
                  onTap: _handleHomeButton,
                ),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: _buildButton(
                  icon: Icons.cancel,
                  color: Colors.grey,
                  label: 'Cancel',
                  onTap: _handleCancelButton,
                ),
              ),
            ],
          ),
        ),
      );
    }
  );
}

  Widget _buildButton({
    required IconData icon,
    required Color color,
    required String label,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 160,
        height: 40,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Expanded(child: Icon(icon, color: Colors.white)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}