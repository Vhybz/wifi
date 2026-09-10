import 'package:flutter/material.dart';

class ThemeProvider extends ChangeNotifier {
  final dynamic _hive;
  ThemeMode _themeMode = ThemeMode.light;
  Color _primaryColor;

  ThemeProvider(this._hive) : _primaryColor = Color(_hive.getThemeColor());

  ThemeMode get themeMode => _themeMode;
  Color get primaryColor => _primaryColor;

  bool get isDarkMode => _themeMode == ThemeMode.dark;

  void toggleTheme() {
    _themeMode = isDarkMode ? ThemeMode.light : ThemeMode.dark;
    notifyListeners();
  }

  void setPrimaryColor(Color color) {
    _primaryColor = color;
    _hive.setThemeColor(color.toARGB32());
    notifyListeners();
  }
}
