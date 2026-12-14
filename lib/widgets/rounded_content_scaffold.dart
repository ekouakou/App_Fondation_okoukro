import 'package:flutter/material.dart';
import '../config/app_colors.dart';

/// [Scaffold] dont la zone de contenu a les coins du haut arrondis, pour une
/// continuité visuelle avec un AppBar qui partage le même fond (ex. un
/// [CustomSliverAppBar] avec `useDynamicBackground: true`).
///
/// Centralise ce motif (couleur de "support" visible dans les encoches,
/// couleur du contenu, rayon) à un seul endroit : changer le rayon ou les
/// couleurs par défaut ici s'applique à tous les écrans qui l'utilisent.
class RoundedContentScaffold extends StatelessWidget {
  /// Interrupteur global : active ou désactive l'arrondi du haut de la zone
  /// de contenu sur toute l'application en un seul endroit. Passer à
  /// `false` ici revient à un `Scaffold` classique partout où ce widget est
  /// utilisé, sans avoir à toucher chaque écran.
  static const bool roundedContentEnabled = true;

  final Widget body;
  final PreferredSizeWidget? appBar;
  final Widget? floatingActionButton;
  final Widget? bottomNavigationBar;
  final Widget? drawer;
  final Key? scaffoldKey;

  /// Couleur visible dans les encoches des coins arrondis. Par défaut
  /// [AppColors.primaryDark] — qui est aussi la couleur du BAS du
  /// [AppColors.primaryGradient] utilisé par l'AppBar en fond dynamique :
  /// les deux doivent rester identiques pour que la jonction AppBar/contenu
  /// soit invisible (pas de changement de bleu visible à la couture).
  final Color? supportColor;

  /// Couleur de fond de la zone de contenu elle-même. Par défaut
  /// [AppColors.getPureBackground] selon le thème clair/sombre.
  final Color? contentColor;

  /// Rayon des coins arrondis du haut du contenu.
  final double radius;

  /// Si `false`, revient à un [Scaffold] classique sans arrondi ni fond de
  /// support. Si non renseigné, suit l'interrupteur global
  /// [roundedContentEnabled].
  final bool? rounded;

  const RoundedContentScaffold({
    super.key,
    required this.body,
    this.appBar,
    this.floatingActionButton,
    this.bottomNavigationBar,
    this.drawer,
    this.scaffoldKey,
    this.supportColor,
    this.contentColor,
    this.radius = 24,
    this.rounded,
  });

  @override
  Widget build(BuildContext context) {
    final isRounded = rounded ?? roundedContentEnabled;
    if (!isRounded) {
      return Scaffold(
        key: scaffoldKey,
        appBar: appBar,
        drawer: drawer,
        floatingActionButton: floatingActionButton,
        bottomNavigationBar: bottomNavigationBar,
        body: body,
      );
    }

    final isDarkMode = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      key: scaffoldKey,
      appBar: appBar,
      drawer: drawer,
      floatingActionButton: floatingActionButton,
      bottomNavigationBar: bottomNavigationBar,
      backgroundColor: supportColor ?? AppColors.primaryDark,
      body: Container(
        decoration: BoxDecoration(
          color: contentColor ?? AppColors.getPureBackground(isDarkMode),
          borderRadius: BorderRadius.vertical(top: Radius.circular(radius)),
        ),
        clipBehavior: Clip.antiAlias,
        child: body,
      ),
    );
  }
}
