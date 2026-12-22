import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/app_icon_service.dart';
import '../theme/glass_tokens.dart';

class ThemeProvider extends ChangeNotifier {
  static const String _prefKey = 'theme_mode_v1';
  static const String _stylePrefKey = 'theme_style_v1';

  ThemeMode _themeMode = ThemeMode.system;
  AppThemeStyle _themeStyle = AppThemeStyle.forestGlass;

  ThemeMode get themeMode => _themeMode;
  AppThemeStyle get themeStyle => _themeStyle;
  bool get isDark => _themeMode == ThemeMode.dark;

  Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedMode = prefs.getString(_prefKey);
      final savedStyle = prefs.getString(_stylePrefKey);
      var changed = false;

      if (savedMode != null) {
        _themeMode = ThemeMode.values.firstWhere(
          (m) => m.name == savedMode,
          orElse: () => ThemeMode.system,
        );
        changed = true;
      }

      if (savedStyle != null) {
        if (savedStyle == 'nordicMinimal') {
          _themeStyle = AppThemeStyle.monochrome;
        } else {
          _themeStyle = AppThemeStyle.values.firstWhere(
            (s) => s.name == savedStyle,
            orElse: () => AppThemeStyle.forestGlass,
          );
        }
        changed = true;
      }

      AppIconService.instance.queueForTheme(_themeStyle);

      if (changed) {
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> toggleTheme({Brightness? currentBrightness}) async {
    final currentlyDark = currentBrightness != null
        ? currentBrightness == Brightness.dark
        : _themeMode == ThemeMode.dark;
    await setThemeMode(
      currentlyDark ? ThemeMode.light : ThemeMode.dark,
    );
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    if (_themeMode == mode) return;
    _themeMode = mode;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefKey, mode.name);
    } catch (_) {}
  }

  Future<void> setThemeStyle(AppThemeStyle style) async {
    if (_themeStyle == style) return;
    _themeStyle = style;
    AppIconService.instance.queueForTheme(style);
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_stylePrefKey, style.name);
    } catch (_) {}
  }
}
