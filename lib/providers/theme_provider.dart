import 'package:material_ui/material_ui.dart';

import '../services/local_preferences_service.dart';

/// Manages Obsidian Sage (dark, default) and Mist Forest (light) theme state.
class ThemeProvider extends ChangeNotifier {
  ThemeProvider({LocalPreferencesService? preferencesService})
    : _preferencesService = preferencesService ?? LocalPreferencesService();

  final LocalPreferencesService _preferencesService;
  ThemeMode _themeMode = ThemeMode.dark;
  bool _disposed = false;

  ThemeMode get themeMode => _themeMode;
  bool get isDark => _themeMode == ThemeMode.dark;

  Future<void> initialize() async {
    final loaded = await _preferencesService.loadThemeMode();
    if (_disposed || loaded == _themeMode) return;
    _themeMode = loaded;
    notifyListeners();
  }

  Future<void> toggleTheme() async {
    _themeMode = isDark ? ThemeMode.light : ThemeMode.dark;
    notifyListeners();
    try {
      await _preferencesService.saveThemeMode(_themeMode);
    } on Object {
      // Keep the in-memory toggle responsive even if local disk write fails.
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
