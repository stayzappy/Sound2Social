import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ThemeProvider extends ChangeNotifier {
  static const _themeColorKey = 'theme_color';

  // Define available theme colors
  static const Map<String, Color> themeColors = {
    'Purple': Color(0xFF7C3AED),
    'Red': Color(0xFFEF4444),
    'Black': Colors.black,
    'Navy Blue': Color(0xFF1E3A8A),
    'Brown': Color(0xFF8B5E3C),
  };

  String _selectedName = 'Purple';
  Color _selectedColor = themeColors['Purple']!;

  ThemeProvider() {
    _loadTheme();
  }

  Color get primaryColor => _selectedColor;
  String get selectedName => _selectedName;

  void setTheme(String name) async {
    if (themeColors.containsKey(name)) {
      _selectedName = name;
      _selectedColor = themeColors[name]!;
      notifyListeners();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_themeColorKey, name);
    }
  }

  Future<void> _loadTheme() async {
    final prefs = await SharedPreferences.getInstance();
    final name = prefs.getString(_themeColorKey);
    if (name != null && themeColors.containsKey(name)) {
      _selectedName = name;
      _selectedColor = themeColors[name]!;
      notifyListeners();
    }
  }
} 