import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import '../config/app_dimensions.dart';
import '../config/app_colors.dart';
import '../services/text_size_service.dart';

/// Widget SliverAppBar réutilisable avec personnalisation des actions
class CustomSliverAppBar extends StatelessWidget
    implements PreferredSizeWidget {
  final String title;
  final Widget? titleWidget;
  final bool isDark;
  final List<Widget>? actions;
  final VoidCallback? onBackTap;
  final Widget? leading;
  final bool automaticallyImplyLeading;
  final Color? backgroundColor;
  final Color? surfaceTintColor;
  final double? expandedHeight;
  final bool floating;
  final bool pinned;
  final double? elevation;
  final TextStyle? titleTextStyle;
  final Widget? flexibleSpace;
  final bool stretch;
  final bool isSliver; // Permet de choisir entre SliverAppBar et AppBar normal
  final Color textColor;
  final Color? actionButtonBackgroundColor;

  /// Active un fond dynamique (dégradé) sur l'AppBar, au lieu du fond uni
  /// habituel. `false` par défaut : aucun changement pour les écrans
  /// existants tant qu'ils ne l'activent pas explicitement.
  final bool useDynamicBackground;

  /// Dégradé utilisé quand [useDynamicBackground] vaut `true`. `null` (défaut)
  /// retombe sur [AppColors.primaryGradient].
  final Gradient? backgroundGradient;

  /// Flou "verre dépoli" sous le dégradé (utile quand du contenu défile
  /// sous l'AppBar). Ignoré si [useDynamicBackground] vaut `false`.
  final bool blurBackground;

  const CustomSliverAppBar({
    super.key,
    required this.title,
    this.titleWidget,
    this.isDark = false,
    this.actions,
    this.onBackTap,
    this.leading,
    this.automaticallyImplyLeading = true,
    this.backgroundColor,
    this.surfaceTintColor,
    this.expandedHeight = 0,
    this.floating = false,
    this.pinned = true,
    this.elevation = 0,
    this.titleTextStyle,
    this.flexibleSpace,
    this.stretch = false,
    this.isSliver = true, // Par défaut, se comporte comme un SliverAppBar
    this.textColor = Colors.black,
    this.actionButtonBackgroundColor,
    this.useDynamicBackground = false,
    this.backgroundGradient,
    this.blurBackground = true,
  });

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    final textSizeService = TextSizeService();

    // Fond dynamique : dégradé à la place du fond uni habituel. `null` tant
    // que useDynamicBackground vaut false (comportement inchangé).
    final resolvedGradient = useDynamicBackground
        ? (backgroundGradient ?? AppColors.primaryGradient)
        : null;
    final hasCustomBackground =
        backgroundColor != null || resolvedGradient != null;
    // Si l'appelant n'a pas personnalisé textColor (toujours à sa valeur par
    // défaut noire) et qu'un dégradé est actif, on bascule en blanc pour
    // rester lisible sur un fond coloré.
    final resolvedTextColor =
        (resolvedGradient != null && textColor == Colors.black)
            ? Colors.white
            : textColor;

    final resolvedTitleWidget = titleWidget ??
        (title.isEmpty
            ? null
            : Text(
                title,
                style: titleTextStyle ??
                    TextStyle(
                      fontSize: textSizeService.getScaledFontSize(18),
                      fontWeight: FontWeight.w700,
                      color: hasCustomBackground
                          ? resolvedTextColor
                          : AppColors.screenTextPrimaryThemed(context),
                      letterSpacing: -0.5,
                    ),
              ));

    final bool canPop = ModalRoute.of(context)?.canPop ?? false;
    final resolvedLeading = leading ??
        (automaticallyImplyLeading && canPop
            ? _buildDefaultLeading(
                context, hasCustomBackground, resolvedTextColor)
            : null);
    final resolvedBgColor = resolvedGradient != null
        ? Colors.transparent
        : (backgroundColor ?? AppColors.screenSurfaceThemed(context));
    final resolvedSurfaceColor = surfaceTintColor ?? Colors.transparent;
    final resolvedFlexibleSpace = flexibleSpace ??
        (resolvedGradient == null
            ? null
            : (blurBackground
                ? ClipRect(
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                      child: Container(
                          decoration:
                              BoxDecoration(gradient: resolvedGradient)),
                    ),
                  )
                : Container(
                    decoration: BoxDecoration(gradient: resolvedGradient))));

    final List<Widget>? resolvedActions = actions != null && actions!.isNotEmpty
        ? [
            ...actions!,
            const SizedBox(
              width: 8,
            ), // Évite que les boutons collent trop au bord droit de l'écran
          ]
        : actions;

    if (!isSliver) {
      return AppBar(
        elevation: elevation ?? 0,
        surfaceTintColor: resolvedSurfaceColor,
        backgroundColor: resolvedBgColor,
        leading: resolvedLeading,
        title: resolvedTitleWidget,
        actions: resolvedActions,
        flexibleSpace: resolvedFlexibleSpace,
        centerTitle: false,
      );
    }

    return SliverAppBar(
      expandedHeight: expandedHeight,
      floating: floating,
      pinned: pinned,
      stretch: stretch,
      elevation: elevation ?? 0,
      surfaceTintColor: resolvedSurfaceColor,
      backgroundColor: resolvedBgColor,
      leading: resolvedLeading,
      title: resolvedTitleWidget,
      actions: resolvedActions,
      flexibleSpace: resolvedFlexibleSpace,
    );
  }

  /// Bouton de retour par défaut
  Widget _buildDefaultLeading(
      BuildContext context, bool hasCustomBackground, Color resolvedTextColor) {
    final themeIsDark = Theme.of(context).brightness == Brightness.dark;
    final useDarkStyle = isDark || themeIsDark;
    final hasCustomBg = hasCustomBackground;

    return GestureDetector(
      onTap: onBackTap ?? () => _handleBackNavigation(context),
      child: Container(
        margin: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: actionButtonBackgroundColor != null
              ? actionButtonBackgroundColor!.withOpacity(0.25)
              : (hasCustomBg
                  ? resolvedTextColor.withOpacity(0.15)
                  : (useDarkStyle
                      ? const Color(0xFF262626)
                      : AppColors.screenCardThemed(context))),
          borderRadius: BorderRadius.circular(
            AppDimensions.getButtonBorderRadius(context),
          ),
          boxShadow: (useDarkStyle ||
                  hasCustomBg ||
                  actionButtonBackgroundColor != null)
              ? null
              : AppDimensions.getSettingsCardShadow(context),
        ),
        child: Icon(
          Icons.arrow_back_ios_new,
          size: 16,
          color: hasCustomBg
              ? resolvedTextColor
              : (useDarkStyle
                  ? Colors.white
                  : AppColors.screenTextPrimaryThemed(context)),
        ),
      ),
    );
  }

  /// Gestion de la navigation de retour
  void _handleBackNavigation(BuildContext context) {
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }
}

/// Widget pour les boutons d'action dans l'AppBar
class AppBarIconButton extends StatelessWidget {
  final IconData icon;
  final bool isDark;
  final VoidCallback onTap;
  final Color? iconColor;
  final bool hasCustomBg;
  final Color? backgroundColor;

  const AppBarIconButton({
    super.key,
    required this.icon,
    this.isDark = false,
    required this.onTap,
    this.iconColor,
    this.hasCustomBg = false,
    this.backgroundColor,
  });

  @override
  Widget build(BuildContext context) {
    final themeIsDark = Theme.of(context).brightness == Brightness.dark;
    final useDarkStyle = isDark || themeIsDark;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 40,
        height: 40,
        margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        decoration: BoxDecoration(
          color: backgroundColor != null
              ? backgroundColor!.withOpacity(0.15)
              : (hasCustomBg
                  ? (iconColor ?? Colors.black).withOpacity(0.15)
                  : (useDarkStyle
                      ? const Color(0xFF262626)
                      : AppColors.screenCardThemed(context))),
          borderRadius: BorderRadius.circular(
            AppDimensions.getButtonBorderRadius(context),
          ),
          boxShadow: (useDarkStyle || hasCustomBg || backgroundColor != null)
              ? null
              : AppDimensions.getSettingsCardShadow(context),
        ),
        child: Icon(
          icon,
          size: 18,
          color: iconColor ??
              (useDarkStyle
                  ? Colors.white
                  : AppColors.screenTextPrimaryThemed(context)),
        ),
      ),
    );
  }
}

/// Classe d'aide pour créer des actions personnalisées
class AppBarAction {
  final IconData icon;
  final VoidCallback onTap;
  final String? tooltip;

  AppBarAction({required this.icon, required this.onTap, this.tooltip});

  Widget buildWidget(bool isDark) {
    Widget button = AppBarIconButton(icon: icon, isDark: isDark, onTap: onTap);

    if (tooltip != null) {
      button = Tooltip(message: tooltip!, child: button);
    }

    return button;
  }
}

/// Champ de recherche compact destiné à être affiché dans l'AppBar
class AppBarSearchField extends StatelessWidget {
  final TextEditingController controller;
  final String hintText;
  final ValueChanged<String> onChanged;

  const AppBarSearchField({
    super.key,
    required this.controller,
    required this.hintText,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = AppColors.screenTextPrimaryThemed(context);

    return TextField(
      controller: controller,
      autofocus: true,
      textInputAction: TextInputAction.search,
      style: TextStyle(
        color: textColor,
        fontSize: 16,
      ),
      cursorColor: AppColors.primary,
      decoration: InputDecoration(
        hintText: hintText,
        hintStyle: TextStyle(
          color: AppColors.getTextColor(isDark, type: TextType.tertiary),
          fontSize: 15,
        ),
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: InputBorder.none,
        filled: false,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(vertical: 8),
      ),
      onChanged: onChanged,
    );
  }
}
