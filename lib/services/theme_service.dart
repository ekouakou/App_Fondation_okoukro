import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../config/app_theme.dart';
import '../config/app_colors.dart';
import '../config/app_color_schemes.dart';

class ThemeService extends ChangeNotifier {
  static final ThemeService _instance = ThemeService._internal();
  factory ThemeService() => _instance;
  ThemeService._internal();

  bool _isDarkMode = false;
  bool get isDarkMode => _isDarkMode;

  AppColorSchemeData _colorScheme = AppColorSchemes.bleu;
  AppColorSchemeData get colorScheme => _colorScheme;

  static const String _themeKey = 'theme_mode';
  static const String _colorSchemeKey = 'color_scheme';

  Future<void> loadTheme() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _isDarkMode = prefs.getBool(_themeKey) ?? false;
      _colorScheme = AppColorSchemes.byId(prefs.getString(_colorSchemeKey));
      AppColors.applyScheme(_colorScheme);
      notifyListeners();
    } catch (e) {
      print('Erreur lors du chargement du thème: $e');
    }
  }

  /// Change le jeu de couleurs de marque (primaire/secondaire) utilisé par
  /// toute l'application, et le persiste.
  Future<void> setColorScheme(AppColorSchemeData scheme) async {
    try {
      _colorScheme = scheme;
      AppColors.applyScheme(scheme);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_colorSchemeKey, scheme.id);
      notifyListeners();
    } catch (e) {
      print('Erreur lors du changement de couleur: $e');
    }
  }

  Future<void> toggleTheme() async {
    try {
      _isDarkMode = !_isDarkMode;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_themeKey, _isDarkMode);
      notifyListeners();
    } catch (e) {
      print('Erreur lors du changement de thème: $e');
    }
  }

  Future<void> setTheme(bool isDark) async {
    try {
      _isDarkMode = isDark;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_themeKey, _isDarkMode);
      notifyListeners();
    } catch (e) {
      print('Erreur lors du changement de thème: $e');
    }
  }

  ThemeData get currentTheme =>
      _isDarkMode ? AppTheme.darkTheme : AppTheme.lightTheme;

  ThemeMode get themeMode => _isDarkMode ? ThemeMode.dark : ThemeMode.light;
}
