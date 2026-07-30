import 'package:flutter/material.dart';
import 'app_colors.dart';
import '../services/theme_service.dart';

class AppDimensions {
  // Private constructor pour empêcher l'instanciation
  AppDimensions._();

  // Breakpoints basés sur les résolutions d'écrans réelles
  static double get mobileMaxWidth => androidTabletSmall.width;        // 600
  static double get smallTabletMaxWidth => ipadMini.width;             // 768
  static double get tabletMaxWidth => ipadPro11.width;                 // 834
  static double get largeTabletMaxWidth => ipadPro12_9.width;          // 1024
  static double get desktopMinWidth => 1200.0;                         // Desktop

  // Breakpoints legacy
  static const double mobileBreakpoint = 600.0;
  static const double smallTabletBreakpoint = 700.0;
  static const double tabletBreakpoint = 768.0;
  static const double largeTabletBreakpoint = 1024.0;
  static const double desktopBreakpoint = 1200.0;

  // Apple (iOS / iPadOS)
  static const Size iphoneSmall = Size(320, 568);
  static const Size iphoneStandard = Size(375, 667);
  static const Size iphoneXFamily = Size(375, 812);
  static const Size iphone12Family = Size(390, 844);
  static const Size iphone14ProFamily = Size(393, 852);
  static const Size iphoneMaxOld = Size(414, 896);
  static const Size iphoneMaxNew = Size(428, 926);
  static const Size iphone14ProMaxFamily = Size(430, 932);

  static const Size ipadMini = Size(768, 1024);
  static const Size ipadPro11 = Size(834, 1194);
  static const Size ipadPro12_9 = Size(1024, 1366);

  // Android
  static const Size androidSmall = Size(360, 640);
  static const Size androidStandard = Size(360, 800);
  static const Size androidModern = Size(393, 851);
  static const Size androidLarge = Size(412, 915);
  static const Size androidTabletSmall = Size(600, 960);
  static const Size androidTabletLarge = Size(800, 1280);

  // Dimensions générales
  static const double defaultPadding = 24.0;
  static const double defaultMargin = 16.0;
  static const double defaultBorderRadius = 16.0;
  static const double smallBorderRadius = 8.0;
  static const double largeBorderRadius = 24.0;

  // Dimensions pour les cartes
  static const double cardElevation = 4.0;
  static const double cardPadding = 16.0;
  static const double cardMargin = 8.0;
  static const double cardBorderRadius = 12.0;

  // Dimensions pour les boutons
  static const double buttonHeight = 48.0;
  static const double buttonHeightSmall = 36.0;
  static const double buttonHeightLarge = 56.0;
  static const double buttonBorderRadiusXS = 8.0;
  static const double buttonBorderRadius = 16.0;
  static const double buttonBorderRadiusL = 32.0;
  static const double buttonPadding = 16.0;
  static const double buttonPaddingHorizontal = 24.0;
  static const double buttonPaddingVertical = 12.0;

  // Dimensions pour les champs de texte
  static const double textFieldHeight = 56.0;
  static const double textFieldBorderRadius = 8.0;
  static const double textFieldPadding = 16.0;
  static const double inputFocusedBorderWidth = 0.5;

  // Dimensions pour les espacements
  static const double spacingXS = 4.0;
  static const double spacingS = 8.0;
  static const double spacingM = 16.0;
  static const double spacingL = 24.0;
  static const double spacingXL = 32.0;
  static const double spacingXXL = 48.0;

  static double getScaleFactor(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final double baseWidth = iphone12Family.width;
    if (screenWidth >= mobileMaxWidth) {
      return (iphone14ProMaxFamily.width / baseWidth) * 1.1;
    }
    return screenWidth / baseWidth;
  }

  static double getScaledSize(BuildContext context, double baseSize) {
    return baseSize * getScaleFactor(context);
  }

  // Ombre légère réutilisée pour les cartes/items dans toute l'app
  // (également utilisée historiquement pour les bottom sheets, d'où son nom).
  static const double bottomSheetShadowBlur = 8.0;
  static const Offset bottomSheetShadowOffset = Offset(0, 2);

  static List<BoxShadow> getBottomSheetShadow(
    BuildContext context, {
    bool enabled = true,
  }) {
    if (!enabled) return [];

    // Détection basique du mode sombre pour adapter l'ombre sans déclencher de rebuild avec Theme.of(context)
    final isDark = ThemeService().isDarkMode;

    return [
      BoxShadow(
        color: isDark
            ? Colors.black.withOpacity(0.18)
            : Colors.black.withOpacity(0.04),
        blurRadius: bottomSheetShadowBlur,
        offset: bottomSheetShadowOffset,
      ),
    ];
  }

  static double getButtonBorderRadius(BuildContext context) {
    return getScaledSize(context, buttonBorderRadius);
  }

  static List<BoxShadow> getSettingsCardShadow(
    BuildContext context, {
    bool enabled = true,
  }) {
    if (!enabled) return [];
    final isDark = ThemeService().isDarkMode;
    return [
      BoxShadow(
        color: isDark ? Colors.black.withOpacity(0.3) : Colors.black.withOpacity(0.05),
        blurRadius: 12.0,
        offset: const Offset(0, 4),
      ),
    ];
  }
}
