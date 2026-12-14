import 'package:flutter/material.dart';

/// Un jeu de couleurs de marque (primaire/secondaire) sélectionnable par
/// l'utilisateur dans Paramètres. Les couleurs fonctionnelles (succès,
/// erreur, texte, fonds...) restent fixes et ne dépendent pas du thème.
class AppColorSchemeData {
  final String id;
  final String label;
  final Color primary;
  final Color primaryLight;
  final Color primaryDark;
  final Color primarySurface;
  final Color secondary;
  final Color secondaryLight;
  final Color secondaryDark;

  const AppColorSchemeData({
    required this.id,
    required this.label,
    required this.primary,
    required this.primaryLight,
    required this.primaryDark,
    required this.primarySurface,
    required this.secondary,
    required this.secondaryLight,
    required this.secondaryDark,
  });
}

class AppColorSchemes {
  AppColorSchemes._();

  static const bleu = AppColorSchemeData(
    id: 'bleu',
    label: 'Bleu',
    primary: Color(0xFF1976D2),
    primaryLight: Color(0xFF42A5F5),
    primaryDark: Color(0xFF1565C0),
    primarySurface: Color(0xFFE3F2FD),
    secondary: Color(0xFF2196F3),
    secondaryLight: Color(0xFF64B5F6),
    secondaryDark: Color(0xFF1976D2),
  );

  static const vert = AppColorSchemeData(
    id: 'vert',
    label: 'Vert',
    primary: Color(0xFF2E7D32),
    primaryLight: Color(0xFF66BB6A),
    primaryDark: Color(0xFF1B5E20),
    primarySurface: Color(0xFFE8F5E9),
    secondary: Color(0xFF43A047),
    secondaryLight: Color(0xFF81C784),
    secondaryDark: Color(0xFF2E7D32),
  );

  static const violet = AppColorSchemeData(
    id: 'violet',
    label: 'Violet',
    primary: Color(0xFF6A1B9A),
    primaryLight: Color(0xFFAB47BC),
    primaryDark: Color(0xFF4A148C),
    primarySurface: Color(0xFFF3E5F5),
    secondary: Color(0xFF8E24AA),
    secondaryLight: Color(0xFFBA68C8),
    secondaryDark: Color(0xFF6A1B9A),
  );

  static const orange = AppColorSchemeData(
    id: 'orange',
    label: 'Orange',
    primary: Color(0xFFE65100),
    primaryLight: Color(0xFFFFA726),
    primaryDark: Color(0xFFBF360C),
    primarySurface: Color(0xFFFFF3E0),
    secondary: Color(0xFFF57C00),
    secondaryLight: Color(0xFFFFB74D),
    secondaryDark: Color(0xFFE65100),
  );

  static const rouge = AppColorSchemeData(
    id: 'rouge',
    label: 'Rouge',
    primary: Color(0xFFC62828),
    primaryLight: Color(0xFFEF5350),
    primaryDark: Color(0xFFB71C1C),
    primarySurface: Color(0xFFFFEBEE),
    secondary: Color(0xFFD32F2F),
    secondaryLight: Color(0xFFE57373),
    secondaryDark: Color(0xFFC62828),
  );

  static const turquoise = AppColorSchemeData(
    id: 'turquoise',
    label: 'Turquoise',
    primary: Color(0xFF00695C),
    primaryLight: Color(0xFF26A69A),
    primaryDark: Color(0xFF004D40),
    primarySurface: Color(0xFFE0F2F1),
    secondary: Color(0xFF00897B),
    secondaryLight: Color(0xFF4DB6AC),
    secondaryDark: Color(0xFF00695C),
  );

  static const List<AppColorSchemeData> all = [
    bleu,
    vert,
    violet,
    orange,
    rouge,
    turquoise,
  ];

  static AppColorSchemeData byId(String? id) {
    if (id == null) return bleu;
    return all.firstWhere((s) => s.id == id, orElse: () => bleu);
  }
}
