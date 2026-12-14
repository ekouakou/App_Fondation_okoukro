---
name: flutter-rounded-content-scaffold
description: Applique un design d'écran Flutter où la zone de contenu a les coins du haut arrondis, en continuité visuelle avec une AppBar de même couleur (effet "feuille" posée sur un fond coloré, comme un header de type carte bancaire/app bancaire). Centralise ce motif dans un widget réutilisable `RoundedContentScaffold`. À utiliser quand l'utilisateur demande d'arrondir le haut du contenu sous l'AppBar, une continuité de fond AppBar/contenu, ou de généraliser ce rendu à tous les écrans d'une app Flutter.
---

# Rounded content scaffold (Flutter)

Design : l'AppBar et le `Scaffold.backgroundColor` partagent une couleur
"support" (souvent la couleur primaire de l'app). Le contenu, lui, est dans un
`Container` blanc (ou sombre selon le thème) dont seuls les **coins du haut**
sont arrondis. Comme le fond du `Scaffold` est visible dans les petites
encoches transparentes que ces coins arrondis laissent passer, on obtient une
continuité visuelle entre l'AppBar et le haut du contenu, sans double trait ni
ombre.

Piège le plus courant : si `Scaffold.backgroundColor` a la **même couleur**
que le contenu (ex. les deux en blanc), les coins arrondis ne se voient pas du
tout puisqu'il n'y a aucun contraste dans les encoches. Il faut que
`backgroundColor` soit la couleur "colorée" (primaire), pas la couleur du
contenu.

Dans ce projet, le widget existe déjà : [lib/widgets/rounded_content_scaffold.dart](../../../lib/widgets/rounded_content_scaffold.dart).
Il est déjà utilisé par `main.dart` et tous les écrans d'onglet
(`dashboard_screen.dart`, `adherents_screen.dart`, `cotisations_screen.dart`,
`benefices_screen.dart`, `rapports_screen.dart`, `settings_screen.dart`,
`users_management_screen.dart`, `audit_log_screen.dart`). Pour un nouvel
écran, reprendre directement ce widget (étape 2 ci-dessous) ; l'étape 1
(créer le widget) ne sert que si on applique ce skill à un AUTRE projet qui
ne l'a pas encore.

## 1. Créer le widget réutilisable (si absent du projet)

Créer `lib/widgets/rounded_content_scaffold.dart` (adapter l'import
`app_colors.dart` au système de couleurs du projet cible) :

```dart
import 'package:flutter/material.dart';
import '../config/app_colors.dart';

/// [Scaffold] dont la zone de contenu a les coins du haut arrondis, pour une
/// continuité visuelle avec un AppBar qui partage le même fond.
///
/// Centralise ce motif (couleur de "support" visible dans les encoches,
/// couleur du contenu, rayon) à un seul endroit : changer le rayon ou les
/// couleurs par défaut ici s'applique à tous les écrans qui l'utilisent.
class RoundedContentScaffold extends StatelessWidget {
  final Widget body;
  final PreferredSizeWidget? appBar;
  final Widget? floatingActionButton;
  final Widget? bottomNavigationBar;
  final Widget? drawer;
  final Key? scaffoldKey;

  /// Couleur visible dans les encoches des coins arrondis. Par défaut
  /// [AppColors.primary].
  final Color? supportColor;

  /// Couleur de fond de la zone de contenu elle-même. Par défaut
  /// [AppColors.getPureBackground] selon le thème clair/sombre.
  final Color? contentColor;

  /// Rayon des coins arrondis du haut du contenu.
  final double radius;

  /// Interrupteur global : active ou désactive l'arrondi du haut de la zone
  /// de contenu sur toute l'application en un seul endroit. Passer à
  /// `false` ici revient à un `Scaffold` classique partout où ce widget est
  /// utilisé, sans avoir à toucher chaque écran.
  static const bool roundedContentEnabled = true;

  /// Si `false`, revient à un [Scaffold] classique sans arrondi ni fond de
  /// support pour CET écran précis. Si non renseigné, suit l'interrupteur
  /// global [roundedContentEnabled].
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
      backgroundColor: supportColor ?? AppColors.primary,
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
```

Si le projet cible n'a pas de `AppColors.getPureBackground(bool isDark)`,
remplacer par une couleur fixe (ex. `Colors.white` / un gris sombre `#0F1115`)
ou par l'équivalent du projet.

## 2. Convertir les écrans existants

Pour chaque écran qui a son propre `return Scaffold(...)` (pas seulement les
écrans qui héritent d'un Scaffold partagé dans un shell/`IndexedStack`) :

1. Remplacer `Scaffold(` par `RoundedContentScaffold(`.
2. Supprimer `backgroundColor: ...` (c'est maintenant géré par
   `supportColor`, qui vaut déjà `AppColors.primary` par défaut — ne le
   passer explicitement que si une autre couleur est voulue).
3. Supprimer le `Container(decoration: BoxDecoration(... borderRadius ...),
   clipBehavior: Clip.antiAlias, child: <BODY>)` qui enveloppait `body:` —
   remettre simplement `body: <BODY>` (le widget s'occupe de l'enveloppe).
4. Attention aux parenthèses : en retirant le `Container` on retire **un
   niveau d'imbrication**, donc il faut aussi retirer la parenthèse fermante
   correspondante plus bas dans le fichier (juste avant
   `floatingActionButton:` ou la fermeture du widget). Compiler après
   chaque écran (`flutter analyze <fichier>`) pour repérer immédiatement un
   déséquilibre de parenthèses.
5. Ajouter `import '.../widgets/rounded_content_scaffold.dart';`.
6. Ne PAS passer `rounded:` sauf cas particulier — par défaut chaque écran
   suit l'interrupteur global `RoundedContentScaffold.roundedContentEnabled`
   (un seul booléen, dans le fichier du widget, contrôle l'arrondi sur toute
   l'application). Ne passer `rounded: true/false` explicitement que pour un
   écran qui doit se comporter différemment des autres (ex. un shell d'app
   qui a par ailleurs son propre bouléen de bascule pour un autre réglage —
   dans ce cas ne PAS réutiliser ce bouléen pour `rounded:`, le découpler de
   l'interrupteur global changerait le comportement pour cet écran seul sans
   le vouloir).

Pour un shell/coquille d'app (ex. `MainScreen` avec un `IndexedStack` de tabs
dans un `Scaffold` + `Drawer`), convertir ce Scaffold-là aussi : chaque écran
de tab qui a lui-même un Scaffold propre doit **aussi** être converti,
puisque le Scaffold d'un tab écrase visuellement le fond du Scaffold parent
(son `backgroundColor` opaque couvre tout). Le rendu n'est visible sur un
onglet que si l'écran de CET onglet est lui-même enveloppé.

## 3. Vérifier

Après conversion de tous les écrans :

```bash
flutter analyze    # 0 erreur attendu (warnings/infos pré-existants OK)
dart format <fichiers touchés>
```

Lancer l'app et vérifier visuellement que chaque écran a bien le même rendu
(coins arrondis visibles, pas de double arrondi, pas de zone blanche/colorée
incohérente) — en particulier les écrans dont le contenu est court (vérifier
qu'il n'y a pas de bande de couleur "support" qui dépasse en bas si le
contenu ne remplit pas l'écran, ce qui est normalement non visible car le
`Container` du widget remplit tout l'espace du `body`).
