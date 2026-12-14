import 'package:flutter/material.dart';
import '../config/app_dimensions.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:provider/provider.dart' as provider;
import '../providers/cotisation_provider.dart';
import '../providers/adherent_provider.dart';
import '../providers/paiement_provider.dart';
import '../providers/search_provider.dart';
import '../models/cotisation.dart';
import '../models/adherent.dart';
import '../models/paiement.dart';
import '../utils/constants.dart';
import '../widgets/loading_widget.dart';
import '../widgets/empty_state_widget.dart';
import '../widgets/rounded_content_scaffold.dart';
import '../config/app_colors.dart';
import '../services/auth_service.dart';
import '../services/theme_service.dart';
import '../widgets/searchable_adherent_dropdown.dart';
import '../widgets/bottom_sheets/reusable_bottom_sheet.dart';
import '../widgets/components/custom_text_input.dart';
import '../widgets/components/custom_button.dart';
import '../widgets/components/year_selector_pill.dart';

enum _CotisationTabType { nonDebutes, partielles, soldees }

class CotisationsScreen extends ConsumerStatefulWidget {
  @override
  ConsumerState<CotisationsScreen> createState() => _CotisationsScreenState();
}

class _CotisationsScreenState extends ConsumerState<CotisationsScreen>
    with SingleTickerProviderStateMixin {
  int anneeSelectionnee = DateTime.now().year;
  String? _expandedCardKey;
  final ThemeService _themeService = ThemeService();
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cotisationsAsync = ref.watch(cotisationProvider);
    final adherentsAsync = ref.watch(adherentProvider);
    final orderedTabs = _getOrderedTabs(cotisationsAsync.value);
    final authService = provider.Provider.of<AuthService>(context);
    final canWrite = authService.canWrite;
    final isSuperAdmin = authService.isSuperAdmin;

    return RoundedContentScaffold(
      body: Column(
        children: [
          _buildHeader(),
          _buildCustomTabBar(orderedTabs),
          Expanded(
            child: cotisationsAsync.when(
              loading: () => LoadingWidget(),
              error: (error, stack) => Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.error_outline, size: 64, color: Colors.red),
                    SizedBox(height: 16),
                    Text('Erreur: $error'),
                    SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: () => ref
                          .read(cotisationProvider.notifier)
                          .loadCotisations(),
                      child: Text('Réessayer'),
                    ),
                  ],
                ),
              ),
              data: (cotisations) => adherentsAsync.when(
                loading: () => LoadingWidget(),
                error: (error, stack) => Center(child: Text('Erreur: $error')),
                data: (adherents) =>
                    _buildCotisationsList(cotisations, adherents, orderedTabs),
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: _buildFabs(
        canWrite: canWrite,
        isSuperAdmin: isSuperAdmin,
        cotisations: cotisationsAsync.value,
      ),
    );
  }

  Widget? _buildFabs({
    required bool canWrite,
    required bool isSuperAdmin,
    required List<Cotisation>? cotisations,
  }) {
    final cotisationsAnnee =
        cotisations?.where((c) => c.annee == anneeSelectionnee).toList() ?? [];

    final peutCreer =
        canWrite && cotisations != null && cotisationsAnnee.isEmpty;
    final peutAnnulerGlobalement =
        isSuperAdmin && cotisationsAnnee.any((c) => c.montantPaye == 0);

    final fabs = <Widget>[];

    if (peutCreer) {
      fabs.add(
        FloatingActionButton(
          heroTag: "btn1",
          onPressed: _showAddCotisationDialog,
          child: Icon(Icons.person_add),
          elevation: 0,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          tooltip: 'Ajouter une cotisation individuelle',
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
        ),
      );
      fabs.add(SizedBox(height: 16));
      fabs.add(
        FloatingActionButton(
          heroTag: "btn2",
          onPressed: _showAddGlobalCotisationDialog,
          child: Icon(Icons.group_add),
          elevation: 0,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          tooltip: 'Ajouter des cotisations globales',
          backgroundColor: Colors.green.shade600,
          foregroundColor: Colors.white,
        ),
      );
    }

    if (peutAnnulerGlobalement) {
      if (fabs.isNotEmpty) fabs.add(SizedBox(height: 16));
      fabs.add(
        FloatingActionButton(
          heroTag: "btn3",
          onPressed: () => _showGlobalCancelDialog(cotisationsAnnee),
          child: Icon(Icons.group_remove),
          elevation: 0,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          tooltip: 'Annulation globale des cotisations non payées',
          backgroundColor: Colors.red.shade600,
          foregroundColor: Colors.white,
        ),
      );
    }

    if (fabs.isEmpty) return null;
    return Column(mainAxisAlignment: MainAxisAlignment.end, children: fabs);
  }

  void _showGlobalCancelDialog(List<Cotisation> cotisationsAnnee) {
    final aAnnuler = cotisationsAnnee.where((c) => c.montantPaye == 0).length;
    final ignorees = cotisationsAnnee.length - aAnnuler;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            Icon(Icons.group_remove, color: Colors.red, size: 24),
            SizedBox(width: 12),
            Expanded(
              child: Text(
                'Annulation globale',
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '$aAnnuler cotisation(s) non payée(s) pour l\'année $anneeSelectionnee '
              'vont être annulées.',
              style: TextStyle(fontSize: 15),
            ),
            if (ignorees > 0) ...[
              SizedBox(height: 12),
              Container(
                padding: EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.orange.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.orange.withOpacity(0.3)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.info_outline, color: Colors.orange, size: 16),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '$ignorees cotisation(s) déjà payée(s), au moins partiellement, '
                        'ne seront pas touchée(s).',
                        style: TextStyle(
                            fontSize: 12, color: Colors.orange.shade700),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Retour'),
          ),
          ElevatedButton.icon(
            onPressed: () {
              Navigator.pop(context);
              _annulerCotisationsGlobales();
            },
            icon: Icon(Icons.group_remove, size: 16),
            label: Text('Tout annuler'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _annulerCotisationsGlobales() async {
    try {
      final resultat = await ref
          .read(cotisationProvider.notifier)
          .annulerCotisationsGlobales(anneeSelectionnee);
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              Icon(Icons.check_circle, color: Colors.white),
              SizedBox(width: 12),
              Expanded(
                child: Text(resultat.ignorees > 0
                    ? '${resultat.annulees} cotisation(s) annulée(s), '
                        '${resultat.ignorees} ignorée(s) (déjà payées).'
                    : '${resultat.annulees} cotisation(s) annulée(s) avec succès!'),
              ),
            ],
          ),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erreur: $e'),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
    }
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Exercice annuel',
                style: TextStyle(
                  color: AppColors.getTextColor(_themeService.isDarkMode,
                      type: TextType.secondary),
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Suivi des cotisations',
                style: TextStyle(
                  color: AppColors.getTextColor(_themeService.isDarkMode),
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          YearSelectorPill(
            selectedYear: anneeSelectionnee,
            onPrevious: () => setState(() {
              anneeSelectionnee--;
              _tabController.index = 0;
            }),
            onNext: () => setState(() {
              anneeSelectionnee++;
              _tabController.index = 0;
            }),
          ),
        ],
      ),
    );
  }

  List<_CotisationTabType> _getOrderedTabs(List<Cotisation>? cotisations) {
    const defaultOrder = [
      _CotisationTabType.nonDebutes,
      _CotisationTabType.partielles,
      _CotisationTabType.soldees,
    ];
    if (cotisations == null) return defaultOrder;

    final cotisationsAnnee =
        cotisations.where((c) => c.annee == anneeSelectionnee).toList();
    final hasNonDebutes =
        cotisationsAnnee.any((c) => !c.estSoldee && c.montantPaye == 0);
    final hasPartielles =
        cotisationsAnnee.any((c) => !c.estSoldee && c.montantPaye > 0);
    final hasSoldees = cotisationsAnnee.any((c) => c.estSoldee);

    final availability = {
      _CotisationTabType.nonDebutes: hasNonDebutes,
      _CotisationTabType.partielles: hasPartielles,
      _CotisationTabType.soldees: hasSoldees,
    };

    return [
      ...defaultOrder.where((tab) => availability[tab] == true),
      ...defaultOrder.where((tab) => availability[tab] != true),
    ];
  }

  Widget _buildCustomTabBar(List<_CotisationTabType> orderedTabs) {
    return AnimatedBuilder(
      animation: _tabController,
      builder: (context, child) {
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: List.generate(orderedTabs.length, (index) {
              final tab = orderedTabs[index];
              final IconData icon;
              final String label;
              switch (tab) {
                case _CotisationTabType.nonDebutes:
                  icon = Icons.cancel_outlined;
                  label = 'Non débutés';
                  break;
                case _CotisationTabType.partielles:
                  icon = Icons.hourglass_empty;
                  label = 'Partiels';
                  break;
                case _CotisationTabType.soldees:
                  icon = Icons.check_circle_outline;
                  label = 'Soldés';
                  break;
              }
              return Padding(
                padding: EdgeInsets.only(
                    right: index < orderedTabs.length - 1 ? 8 : 0),
                child: _buildTabChip(
                  index: index,
                  icon: icon,
                  label: label,
                ),
              );
            }),
          ),
        );
      },
    );
  }

  Widget _buildTabChip(
      {required int index, required IconData icon, required String label}) {
    final isSelected = _tabController.index == index;
    final isDark = _themeService.isDarkMode;

    return GestureDetector(
      onTap: () {
        _tabController.animateTo(index);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected
              ? AppColors.primary
              : AppColors.getSurfaceColor(isDark),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected
                ? AppColors.primary
                : AppColors.getBorderColor(isDark),
            width: 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 16,
              color: isSelected
                  ? Colors.white
                  : AppColors.getTextColor(isDark, type: TextType.secondary),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: isSelected
                    ? Colors.white
                    : AppColors.getTextColor(isDark, type: TextType.secondary),
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCotisationsList(
    List<Cotisation> cotisations,
    List<Adherent> adherents,
    List<_CotisationTabType> orderedTabs,
  ) {
    // Filtrer par année
    List<Cotisation> cotisationsAnnee =
        cotisations.where((c) => c.annee == anneeSelectionnee).toList();

    // Optimisation: Map pour une recherche O(1) au lieu de O(N) dans chaque itération
    final adherentMap = {for (var a in adherents) a.id: a};
    final defaultAdherent = Adherent(nom: 'Inconnu', prenom: '', telephone: '');

    // Filtrer par recherche
    final searchQuery = ref.watch(cotisationsSearchQueryProvider);
    if (searchQuery.isNotEmpty) {
      final lowerQuery = searchQuery.toLowerCase();
      cotisationsAnnee = cotisationsAnnee.where((cotisation) {
        final adherent = adherentMap[cotisation.adherentId] ?? defaultAdherent;
        return adherent.nom.toLowerCase().contains(lowerQuery) ||
            adherent.prenom.toLowerCase().contains(lowerQuery) ||
            cotisation.montantAnnuel.toString().contains(lowerQuery);
      }).toList();
    }

    final listSoldees = cotisationsAnnee.where((c) => c.estSoldee).toList();
    final listPartielles = cotisationsAnnee
        .where((c) => !c.estSoldee && c.montantPaye > 0)
        .toList();
    final listNonDebutees = cotisationsAnnee
        .where((c) => !c.estSoldee && c.montantPaye == 0)
        .toList();

    Widget buildList(List<Cotisation> list, String emptyTitle) {
      if (list.isEmpty) {
        return EmptyStateWidget(
          icon: Icons.money_off,
          title: 'Aucune cotisation',
          subtitle: searchQuery.isEmpty
              ? emptyTitle
              : 'Aucun résultat pour cette recherche',
        );
      }
      return RefreshIndicator(
        onRefresh: () =>
            ref.read(cotisationProvider.notifier).loadCotisations(),
        child: ListView.builder(
          itemCount: list.length,
          itemBuilder: (context, index) {
            final cotisation = list[index];
            final adherent =
                adherentMap[cotisation.adherentId] ?? defaultAdherent;
            return _buildCotisationCard(cotisation, adherent);
          },
        ),
      );
    }

    return TabBarView(
      controller: _tabController,
      children: orderedTabs.map((tab) {
        switch (tab) {
          case _CotisationTabType.nonDebutes:
            return buildList(listNonDebutees, 'Aucune cotisation non débutée');
          case _CotisationTabType.partielles:
            return buildList(
                listPartielles, 'Aucune cotisation partiellement soldée');
          case _CotisationTabType.soldees:
            return buildList(listSoldees,
                'Aucune cotisation soldée pour $anneeSelectionnee');
        }
      }).toList(),
    );
  }

  Widget _buildCotisationCard(Cotisation cotisation, Adherent adherent) {
    final cardKey = cotisation.id; // Utiliser l'ID unique de la cotisation
    final isExpanded = _expandedCardKey == cardKey;
    final canWrite = provider.Provider.of<AuthService>(context).canWrite;

    return AnimatedContainer(
      duration: Duration(milliseconds: 300),
      margin: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        color: AppColors.getSurfaceColor(_themeService.isDarkMode),
        boxShadow: AppDimensions.getBottomSheetShadow(context),
        border: Border.all(
          color: cotisation.estSoldee
              ? Colors.green.withOpacity(0.1)
              : cotisation.montantPaye > 0
                  ? Colors.orange.withOpacity(0.1)
                  : Colors.red.withOpacity(0.1),
          width: 1,
        ),
      ),
      child: GestureDetector(
        onTap: () => _toggleCardExpansion(cardKey),
        behavior: HitTestBehavior.opaque,
        child: Padding(
          padding: EdgeInsets.all(isExpanded ? 16 : 12),
          child: Column(
            children: [
              _buildCardHeader(cotisation, adherent, isExpanded),
              SizedBox(height: isExpanded ? 12 : 8),
              _buildCardProgress(cotisation, isExpanded),
              if (canWrite) ...[
                if (isExpanded) ...[
                  SizedBox(height: 16),
                  _buildCardActions(cotisation, adherent),
                ] else ...[
                  SizedBox(height: 6),
                  _buildCompactActions(cotisation, adherent),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }

  void _toggleCardExpansion(String cardKey) {
    setState(() {
      if (_expandedCardKey == cardKey) {
        _expandedCardKey = null; // Fermer la carte actuelle
      } else {
        _expandedCardKey =
            cardKey; // Ouvrir la nouvelle carte (fermer automatiquement l'ancienne)
      }
    });
  }

  Widget _buildCardHeader(
      Cotisation cotisation, Adherent adherent, bool isExpanded) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: EdgeInsets.all(12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    cotisation.estSoldee
                        ? Colors.green.withOpacity(0.15)
                        : cotisation.montantPaye > 0
                            ? Colors.orange.withOpacity(0.15)
                            : Colors.red.withOpacity(0.15),
                    cotisation.estSoldee
                        ? Colors.green.withOpacity(0.05)
                        : cotisation.montantPaye > 0
                            ? Colors.orange.withOpacity(0.05)
                            : Colors.red.withOpacity(0.05),
                  ],
                ),
              ),
              child: Icon(
                cotisation.estSoldee
                    ? Icons.check_circle
                    : cotisation.montantPaye > 0
                        ? Icons.pending
                        : Icons.money_off,
                color: cotisation.estSoldee
                    ? Colors.green.shade600
                    : cotisation.montantPaye > 0
                        ? Colors.orange.shade600
                        : Colors.red.shade600,
                size: 24,
              ),
            ),
            SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    adherent.nomComplet,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  SizedBox(height: 2),
                  // Badge de statut et année sur la même ligne
                  Row(
                    children: [
                      Container(
                        padding:
                            EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(6),
                          color: cotisation.estSoldee
                              ? Colors.green.withOpacity(0.06)
                              : cotisation.montantPaye > 0
                                  ? Colors.orange.withOpacity(0.06)
                                  : Colors.red.withOpacity(0.06),
                        ),
                        child: Text(
                          cotisation.statut,
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w400,
                            color: cotisation.estSoldee
                                ? Colors.green.shade600
                                : cotisation.montantPaye > 0
                                    ? Colors.orange.shade600
                                    : Colors.red.shade600,
                          ),
                        ),
                      ),
                      SizedBox(width: 6),
                      Text(
                        '• ${cotisation.annee}',
                        style: TextStyle(
                          fontSize: 9,
                          color: Colors.grey.shade500,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            AnimatedRotation(
              turns: isExpanded ? 0.5 : 0,
              duration: Duration(milliseconds: 300),
              child: Icon(
                Icons.keyboard_arrow_down,
                color: Colors.grey.shade600,
              ),
            ),
          ],
        ),
        // Afficher la progression uniquement quand le card est étendu
        if (isExpanded) ...[
          SizedBox(height: 8),
          Row(
            children: [
              SizedBox(width: 48), // Aligner avec l'icône
              Spacer(),
              if (cotisation.pourcentagePaye > 0) ...[
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    color: cotisation.estSoldee
                        ? Colors.green.withOpacity(0.1)
                        : cotisation.montantPaye > 0
                            ? Colors.orange.withOpacity(0.1)
                            : Colors.grey.withOpacity(0.1),
                  ),
                  child: Text(
                    '${cotisation.pourcentagePaye.toStringAsFixed(1)}% payé',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: cotisation.estSoldee
                          ? Colors.green.shade700
                          : cotisation.montantPaye > 0
                              ? Colors.orange.shade700
                              : Colors.grey.shade700,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildCardProgress(Cotisation cotisation, bool isExpanded) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Afficher les montants dans tous les cas
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Total',
                  style: TextStyle(
                    fontSize: isExpanded ? 11 : 10,
                    color: Colors.grey.shade500,
                  ),
                ),
                Text(
                  cotisation.montantFormate,
                  style: TextStyle(
                    fontSize: isExpanded ? 14 : 12,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
              ],
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Text(
                  'Payé',
                  style: TextStyle(
                    fontSize: isExpanded ? 11 : 10,
                    color: Colors.grey.shade500,
                  ),
                ),
                Text(
                  cotisation.montantPayeFormate,
                  style: TextStyle(
                    fontSize: isExpanded ? 14 : 12,
                    fontWeight: FontWeight.bold,
                    color: cotisation.montantPaye > 0
                        ? Colors.green.shade600
                        : Colors.grey.shade600,
                  ),
                ),
              ],
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  'Reste',
                  style: TextStyle(
                    fontSize: isExpanded ? 11 : 10,
                    color: Colors.grey.shade500,
                  ),
                ),
                Text(
                  cotisation.resteFormate,
                  style: TextStyle(
                    fontSize: isExpanded ? 14 : 12,
                    fontWeight: FontWeight.bold,
                    color: cotisation.resteAPayer > 0
                        ? Colors.red.shade600
                        : Colors.green.shade600,
                  ),
                ),
              ],
            ),
          ],
        ),

        // Afficher la progression complète uniquement quand le card est étendu
        if (isExpanded) ...[
          SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Progression du paiement',
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey.shade600,
                  fontWeight: FontWeight.w500,
                ),
              ),
              Text(
                '${cotisation.pourcentagePaye.toStringAsFixed(1)}%',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: cotisation.estSoldee
                      ? Colors.green.shade600
                      : cotisation.montantPaye > 0
                          ? Colors.orange.shade600
                          : Colors.red.shade600,
                ),
              ),
            ],
          ),
          SizedBox(height: 8),
          Container(
            height: 8,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(4),
              color: Colors.grey.shade200,
            ),
            child: FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: cotisation.pourcentagePaye / 100,
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(4),
                  gradient: LinearGradient(
                    colors: [
                      cotisation.estSoldee
                          ? Colors.green.shade400
                          : cotisation.montantPaye > 0
                              ? Colors.orange.shade400
                              : Colors.red.shade400,
                      cotisation.estSoldee
                          ? Colors.green.shade600
                          : cotisation.montantPaye > 0
                              ? Colors.orange.shade600
                              : Colors.red.shade600,
                    ],
                  ),
                ),
              ),
            ),
          ),
        ] else ...[
          // Version compacte de la barre de progression pour card fermé
          SizedBox(height: 6),
          Container(
            height: 3,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(1.5),
              color: Colors.grey.shade200,
            ),
            child: FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: cotisation.pourcentagePaye / 100,
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(1.5),
                  gradient: LinearGradient(
                    colors: [
                      cotisation.estSoldee
                          ? Colors.green.shade400
                          : cotisation.montantPaye > 0
                              ? Colors.orange.shade400
                              : Colors.red.shade400,
                      cotisation.estSoldee
                          ? Colors.green.shade600
                          : cotisation.montantPaye > 0
                              ? Colors.orange.shade600
                              : Colors.red.shade600,
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildCardActions(Cotisation cotisation, Adherent adherent) {
    final authService = provider.Provider.of<AuthService>(context);
    final canWrite = authService.canWrite;
    final isSuperAdmin = authService.isSuperAdmin;

    return Row(
      children: [
        if (canWrite && !cotisation.estSoldee)
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () => _showEditCotisationDialog(cotisation, adherent),
              icon: Icon(Icons.edit, size: 14),
              label: Text('Modifier'),
              style: OutlinedButton.styleFrom(
                padding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                side: BorderSide(color: AppColors.primary),
                foregroundColor: AppColors.primary,
                minimumSize: Size(0, 32),
                textStyle: TextStyle(fontSize: 12),
              ),
            ),
          ),
        if (canWrite && !cotisation.estSoldee) SizedBox(width: 6),
        if (canWrite && !cotisation.estSoldee)
          Expanded(
            child: ElevatedButton.icon(
              onPressed: () => _showPaymentDialog(cotisation, adherent),
              icon: Icon(Icons.payment, size: 14),
              label: Text('Payé'),
              style: ElevatedButton.styleFrom(
                backgroundColor:
                    Color(0xFF7B1FA2), // Violet-rougeâtre harmonieux
                foregroundColor: Colors.white,
                padding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                minimumSize: Size(0, 32),
                textStyle: TextStyle(fontSize: 12),
              ),
            ),
          ),
        // Visible pour le super admin quel que soit l'état du paiement :
        // la vérification "paiement existant" se fait à la confirmation,
        // pour que l'action reste visible et donne un message clair.
        if (isSuperAdmin) SizedBox(width: 6),
        if (isSuperAdmin)
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () => _showDeleteConfirmation(cotisation, adherent),
              icon: Icon(Icons.delete, size: 14),
              label: Text('Annuler'),
              style: OutlinedButton.styleFrom(
                padding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                side: BorderSide(color: Colors.red),
                foregroundColor: Colors.red,
                minimumSize: Size(0, 32),
                textStyle: TextStyle(fontSize: 12),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildCompactActions(Cotisation cotisation, Adherent adherent) {
    final authService = provider.Provider.of<AuthService>(context);
    final isSuperAdmin = authService.isSuperAdmin;

    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        if (isSuperAdmin)
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: InkWell(
              borderRadius: BorderRadius.circular(6),
              onTap: () => _showDeleteConfirmation(cotisation, adherent),
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: Icon(Icons.delete_outline, size: 18, color: Colors.red),
              ),
            ),
          ),
        if (!cotisation.estSoldee)
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(6),
              gradient: LinearGradient(
                colors: [Color(0xFF7B1FA2), Color(0xFF7B1FA2).withOpacity(0.8)],
              ),
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(6),
                onTap: () => _showPaymentDialog(cotisation, adherent),
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.payment,
                        size: 14,
                        color: Colors.white,
                      ),
                      SizedBox(width: 4),
                      Text(
                        'Payé',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  void _showDeleteConfirmation(Cotisation cotisation, Adherent adherent) {
    // Vérification systématique avant toute annulation : une cotisation
    // ayant déjà un paiement enregistré (même partiel) ne peut pas être
    // annulée, pour ne jamais perdre la trace d'un paiement réel.
    if (cotisation.montantPaye > 0) {
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: Row(
            children: [
              Icon(Icons.block, color: Colors.red, size: 24),
              SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Annulation impossible',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Cette cotisation de ${adherent.nomComplet} pour ${cotisation.annee} a déjà '
                '${cotisation.montantPayeFormate} de paiement enregistré.',
              ),
              SizedBox(height: 8),
              Text(
                'Une cotisation avec un paiement enregistré ne peut pas être annulée.',
                style: TextStyle(color: Colors.grey.shade700, fontSize: 13),
              ),
            ],
          ),
          actions: [
            ElevatedButton(
              onPressed: () => Navigator.pop(context),
              child: Text('Fermer'),
            ),
          ],
        ),
      );
      return;
    }

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            Icon(
              Icons.warning_amber,
              color: Colors.orange,
              size: 24,
            ),
            SizedBox(width: 12),
            Expanded(
              child: Text(
                'Confirmer l\'annulation',
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Êtes-vous sûr de vouloir annuler cette cotisation ?',
              style: TextStyle(fontSize: 16),
            ),
            SizedBox(height: 16),
            Container(
              padding: EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Détails de la cotisation :',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.grey.shade700,
                    ),
                  ),
                  SizedBox(height: 8),
                  Text('Adhérent: ${adherent.nomComplet}'),
                  Text('Année: ${cotisation.annee}'),
                  Text('Montant: ${cotisation.montantFormate}'),
                  Text('Statut: ${cotisation.statut}'),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Retour'),
          ),
          ElevatedButton.icon(
            onPressed: () {
              Navigator.pop(context);
              _deleteCotisation(cotisation);
            },
            icon: Icon(Icons.delete, size: 16),
            label: Text('Annuler la cotisation'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  void _deleteCotisation(Cotisation cotisation) {
    ref.read(cotisationProvider.notifier).deleteCotisation(cotisation.id);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(Icons.check_circle, color: Colors.white),
            SizedBox(width: 12),
            Text('Cotisation annulée avec succès!'),
          ],
        ),
        backgroundColor: Colors.red,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    );
  }

  void _showPaymentDialog(Cotisation cotisation, Adherent adherent) {
    showDialog(
      context: context,
      builder: (context) =>
          PaymentDialog(cotisation: cotisation, adherent: adherent),
    ).then((_) {
      // Forcer le rechargement de tous les providers concernés
      ref.read(cotisationProvider.notifier).loadCotisations();
      ref.read(paiementProvider.notifier).loadPaiements();
    });
  }

  void _showAddGlobalCotisationDialog() {
    showDialog(
      context: context,
      builder: (context) =>
          GlobalCotisationDialog(anneeActuelle: anneeSelectionnee),
    ).then((_) {
      ref.read(cotisationProvider.notifier).loadCotisations();
    });
  }

  void _showAddCotisationDialog() {
    ReusableBottomSheet.show(
      context: context,
      title: 'Nouvelle Cotisation',
      subtitle: 'Enregistrer une cotisation pour un adhérent',
      icon: Icons.post_add_rounded,
      iconColor: AppColors.primary,
      iconBackgroundColor: AppColors.primary.withOpacity(0.1),
      initialChildSize: 0.85,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      wrapWithScrollView: false,
      content: const CotisationFormScreen(),
    ).then((_) {
      ref.read(cotisationProvider.notifier).loadCotisations();
    });
  }

  void _showEditCotisationDialog(Cotisation cotisation, Adherent adherent) {
    ReusableBottomSheet.show(
      context: context,
      title: 'Modifier la Cotisation',
      subtitle: 'Pour ${adherent.nomComplet}',
      icon: Icons.edit_note_rounded,
      iconColor: AppColors.primary,
      iconBackgroundColor: AppColors.primary.withOpacity(0.1),
      initialChildSize: 0.85,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      wrapWithScrollView: false,
      content: CotisationFormScreen(
        cotisation: cotisation,
        adherent: adherent,
      ),
    ).then((_) {
      ref.read(cotisationProvider.notifier).loadCotisations();
    });
  }
}

class CotisationFormScreen extends ConsumerStatefulWidget {
  final Cotisation? cotisation;
  final Adherent? adherent;

  const CotisationFormScreen({Key? key, this.cotisation, this.adherent})
      : super(key: key);

  @override
  ConsumerState<CotisationFormScreen> createState() =>
      _CotisationFormScreenState();
}

class _CotisationFormScreenState extends ConsumerState<CotisationFormScreen>
    with TickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _anneeController = TextEditingController();
  final _motifController = TextEditingController();
  final _montantController = TextEditingController();

  Adherent? _selectedAdherent;
  List<Adherent> _adherents = [];
  int _montantAnnuel = 0;
  bool _isLoading = false;
  Cotisation? _cotisationExistante;

  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;
  final ThemeService _themeService = ThemeService();
  final Map<String, bool> _fieldFocused = {};

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeInOut),
    );

    _slideAnimation =
        Tween<Offset>(begin: Offset(0, 0.3), end: Offset.zero).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeOutCubic),
    );

    _animationController.forward();

    _loadAdherents();

    if (widget.cotisation != null) {
      _anneeController.text = widget.cotisation!.annee.toString();
      _motifController.text = widget.cotisation!.motifModification ?? '';
      _montantController.text = widget.cotisation!.montantAnnuel.toString();
      _montantAnnuel = widget.cotisation!.montantAnnuel;
      _selectedAdherent = widget.adherent;
    } else {
      _anneeController.text = DateTime.now().year.toString();
      _motifController.text =
          'Création de cotisation pour l\'année ${DateTime.now().year}';
      _selectedAdherent = widget.adherent;
      if (_selectedAdherent != null) {
        _montantAnnuel = _selectedAdherent!.montantAnnuelContribution;
        _montantController.text = _montantAnnuel.toString();
      }
    }
  }

  Future<void> _loadAdherents() async {
    final adherentsAsync = ref.read(adherentProvider);
    if (adherentsAsync.hasValue) {
      setState(() {
        // On ne propose que des adhérents actifs : pas de nouvelle
        // cotisation pour un compte désactivé (ou supprimé, donc absent
        // de cette liste à jour).
        _adherents = adherentsAsync.value!.where((a) => a.estActif).toList();
        if (_selectedAdherent == null && _adherents.isNotEmpty) {
          _selectedAdherent = _adherents.first;
          _montantAnnuel = _selectedAdherent!.montantAnnuelContribution;
          _montantController.text = _montantAnnuel.toString();
        }
      });
      // Vérifier la cotisation existante après le chargement
      await _verifierCotisationExistante();
    }
  }

  Future<void> _verifierCotisationExistante() async {
    if (_selectedAdherent != null && _anneeController.text.isNotEmpty) {
      try {
        final annee = int.tryParse(_anneeController.text);
        if (annee != null) {
          final cotisation = await ref
              .read(cotisationProvider.notifier)
              .getCotisationByAdherentAnnee(_selectedAdherent!.id, annee);
          if (!mounted) return;
          setState(() {
            _cotisationExistante = cotisation;
          });
        }
      } catch (e) {
        if (!mounted) return;
        setState(() {
          _cotisationExistante = null;
        });
      }
    } else {
      setState(() {
        _cotisationExistante = null;
      });
    }
  }

  @override
  void dispose() {
    _anneeController.dispose();
    _motifController.dispose();
    _montantController.dispose();
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = _themeService.isDarkMode;

    return Column(
      children: [
        Expanded(
          child: _buildFormContent(isDarkMode),
        ),
        _buildActions(isDarkMode),
      ],
    );
  }

  Widget _buildFormContent(bool isDarkMode) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Form(
        key: _formKey,
        child: Column(
          children: [
            if (widget.adherent == null) ...[
              SearchableAdherentDropdown(
                label: 'Adhérent',
                selectedAdherent: _selectedAdherent,
                adherents: _adherents,
                isRequired: true,
                onChanged: (Adherent? value) {
                  setState(() {
                    _selectedAdherent = value;
                    if (value != null) {
                      _montantAnnuel = value.montantAnnuelContribution;
                      _montantController.text = _montantAnnuel.toString();
                    }
                  });
                  // Vérifier la cotisation existante après le changement d'adhérent
                  _verifierCotisationExistante();
                },
                validator: (value) =>
                    value == null ? 'Veuillez sélectionner un adhérent' : null,
              ),
              const SizedBox(height: 12),
            ] else ...[
              _buildAdherentInfo(isDarkMode),
              const SizedBox(height: 12),
            ],

            CustomTextInput(
              controller: _anneeController,
              label: 'Année',
              hint: 'Entrez l\'année',
              icon: Icons.calendar_today,
              required: true,
              keyboardType: TextInputType.number,
              validator: (value) {
                if (value?.isEmpty == true) return 'Champ obligatoire';
                final annee = int.tryParse(value!);
                if (annee == null) return 'Année invalide';
                if (annee < 2000 || annee > DateTime.now().year + 1) {
                  return 'Année non valide';
                }
                return null;
              },
              onChanged: (value) {
                // Vérifier la cotisation existante après le changement d'année
                _verifierCotisationExistante();

                // Mettre à jour le motif par défaut si l'utilisateur ne l'a pas modifié
                if (widget.cotisation == null &&
                    (_motifController.text.isEmpty ||
                        _motifController.text.contains(
                            'Création de cotisation pour l\'année'))) {
                  final annee = int.tryParse(value);
                  if (annee != null) {
                    _motifController.text =
                        'Création de cotisation pour l\'année $annee';
                  }
                }
              },
            ),
            const SizedBox(height: 16),

            CustomTextInput(
              controller: _montantController,
              label: 'Montant annuel (FCFA)',
              hint: 'Entrez le montant',
              icon: Icons.money,
              required: true,
              keyboardType: TextInputType.number,
              validator: (value) {
                if (value?.isEmpty == true) return 'Champ obligatoire';
                final montant = int.tryParse(value!);
                if (montant == null) return 'Montant invalide';
                if (montant <= 0) return 'Le montant doit être positif';
                return null;
              },
              onChanged: (value) {
                final montant = int.tryParse(value);
                if (montant != null && montant > 0) {
                  setState(() {
                    _montantAnnuel = montant;
                  });
                }
              },
            ),
            const SizedBox(height: 12),

            // Alert si une cotisation existe déjà
            if (_cotisationExistante != null) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.orange.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.orange.shade200),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.warning_amber,
                      color: Colors.orange.shade600,
                      size: 20,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Cotisation existante',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: Colors.orange.shade700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Une cotisation de ${_cotisationExistante!.montantFormate} existe déjà pour ${_selectedAdherent?.nomComplet ?? 'cet adhérent'} en ${_cotisationExistante!.annee}.',
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.orange.shade600,
                            ),
                          ),
                          if (_cotisationExistante!.montantPaye > 0) ...[
                            const SizedBox(height: 2),
                            Text(
                              'Montant déjà payé: ${_cotisationExistante!.montantPayeFormate}',
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.orange.shade600,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],

            CustomTextInput(
              controller: _motifController,
              label: widget.cotisation == null
                  ? 'Motif de création'
                  : 'Motif de modification',
              hint: 'Saisissez le motif',
              icon: Icons.edit_note,
              required: widget.cotisation == null,
              maxLines: 3,
              validator: (value) {
                if (widget.cotisation == null &&
                    (value?.isEmpty == true || value?.trim() == '')) {
                  return 'Le motif est obligatoire pour la création';
                }
                return null;
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAdherentInfo(bool isDarkMode) {
    if (widget.adherent == null) return const SizedBox();

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDarkMode ? const Color(0xFF1E1E1E) : AppColors.screenSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDarkMode ? const Color(0xFF333333) : AppColors.screenDivider,
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.primary.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.person,
              color: AppColors.primary,
              size: 24,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.adherent!.nomComplet,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color:
                        isDarkMode ? Colors.white : AppColors.screenTextPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  widget.adherent!.telephone,
                  style: TextStyle(
                    fontSize: 12,
                    color: isDarkMode
                        ? Colors.white70
                        : AppColors.screenTextSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActions(bool isDarkMode) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(
          top: BorderSide(
            color: Colors.grey.shade200,
            width: 1,
          ),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: CustomButton(
              text: AppStrings.annuler,
              onPressed: () => Navigator.pop(context),
              color: Colors.grey.shade300,
              isLight: true,
              borderColor: Colors.grey.shade300,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 2,
            child: CustomButton(
              text: _cotisationExistante != null && widget.cotisation == null
                  ? 'Cotisation existante'
                  : (widget.cotisation == null ? 'Enregistrer' : 'Modifier'),
              onPressed: (_isLoading ||
                      (_cotisationExistante != null &&
                          widget.cotisation == null))
                  ? null
                  : _saveCotisation,
              color: _cotisationExistante != null && widget.cotisation == null
                  ? Colors.grey.shade400
                  : AppColors.primary,
              isLoading: _isLoading,
            ),
          ),
        ],
      ),
    );
  }

  void _saveCotisation() async {
    if (_formKey.currentState?.validate() == true &&
        _selectedAdherent != null) {
      setState(() => _isLoading = true);

      final adherentId = _selectedAdherent!.id;
      final annee = int.parse(_anneeController.text);
      final montantAnnuel = int.parse(_montantController.text);
      final motif = _motifController.text.trim();

      try {
        if (widget.cotisation == null) {
          // On ne crée pas de cotisation pour un adhérent désactivé (le
          // dropdown ne liste que des actifs, mais widget.adherent peut
          // avoir été présélectionné avant une désactivation entre-temps).
          if (!_selectedAdherent!.estActif) {
            throw Exception(
                'Impossible de créer une cotisation : ${_selectedAdherent!.nomComplet} est désactivé(e).');
          }

          // Vérifier si une cotisation existe déjà pour cet adhérent et cette année
          final cotisationExistante = await ref
              .read(cotisationProvider.notifier)
              .getCotisationByAdherentAnnee(adherentId, annee);
          if (!mounted) return;

          if (cotisationExistante != null) {
            throw Exception(
                'Une cotisation existe déjà pour cet adhérent pour l\'année $annee');
          }

          // Nouvelle cotisation
          final cotisation = Cotisation(
            adherentId: adherentId,
            montantAnnuel: montantAnnuel,
            montantPaye: 0, // Initialement rien n'est payé
            annee: annee,
            motifModification: motif.isEmpty ? 'Création de cotisation' : motif,
          );

          ref.read(cotisationProvider.notifier).addCotisation(cotisation);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Row(
                children: [
                  Icon(Icons.check_circle, color: Colors.white),
                  SizedBox(width: 12),
                  Text('Cotisation créée avec succès!'),
                ],
              ),
              backgroundColor: AppColors.success,
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          );
        } else {
          // Modification de cotisation
          final cotisation = widget.cotisation!.copyWith(
            montantAnnuel: montantAnnuel,
            annee: annee,
            dateModification: DateTime.now(),
            motifModification:
                motif.isEmpty ? 'Modification de cotisation' : motif,
          );

          ref.read(cotisationProvider.notifier).updateCotisation(cotisation);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Row(
                children: [
                  Icon(Icons.check_circle, color: Colors.white),
                  SizedBox(width: 12),
                  Text('Cotisation modifiée avec succès!'),
                ],
              ),
              backgroundColor: AppColors.info,
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          );
        }

        Navigator.pop(context);
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                Icon(Icons.error, color: Colors.white),
                SizedBox(width: 12),
                Text('Erreur: ${e.toString()}'),
              ],
            ),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        );
      } finally {
        if (mounted) setState(() => _isLoading = false);
      }
    }
  }
}

class PaymentDialog extends ConsumerStatefulWidget {
  final Cotisation cotisation;
  final Adherent adherent;

  const PaymentDialog(
      {Key? key, required this.cotisation, required this.adherent})
      : super(key: key);

  @override
  ConsumerState<PaymentDialog> createState() => _PaymentDialogState();
}

class _PaymentDialogState extends ConsumerState<PaymentDialog> {
  final _formKey = GlobalKey<FormState>();
  final _montantController = TextEditingController();
  final _notesController = TextEditingController();
  String _methodePaiement = 'Espèce';

  @override
  void dispose() {
    _montantController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Effectuer un paiement'),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Adhérent: ${widget.adherent.nomComplet}'),
                Text('Année: ${widget.cotisation.annee}'),
                Text('Contribution: ${widget.cotisation.montantFormate}'),
                Text('Déjà payé: ${widget.cotisation.montantPayeFormate}'),
                Text(
                  'Reste à payer: ${widget.cotisation.resteFormate}',
                  style: TextStyle(
                    color: Colors.red,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(height: 20),
                DropdownButtonFormField<String>(
                  value: _methodePaiement,
                  decoration: InputDecoration(
                    labelText: 'Méthode de paiement',
                    prefixIcon: Icon(Icons.payment),
                  ),
                  items: [
                    DropdownMenuItem(value: 'Espèce', child: Text('Espèce')),
                    DropdownMenuItem(
                        value: 'Mobile Money', child: Text('Mobile Money')),
                    DropdownMenuItem(
                        value: 'Virement', child: Text('Virement')),
                    DropdownMenuItem(value: 'Chèque', child: Text('Chèque')),
                  ],
                  onChanged: (value) {
                    setState(() {
                      _methodePaiement = value!;
                    });
                  },
                ),
                SizedBox(height: 16),
                TextFormField(
                  controller: _montantController,
                  decoration: InputDecoration(
                    labelText: 'Montant à payer (FCFA) *',
                    prefixIcon: Icon(Icons.money),
                    hintText: 'Maximum: ${widget.cotisation.resteFormate}',
                  ),
                  keyboardType: TextInputType.number,
                  validator: (value) {
                    if (value?.isEmpty == true) return 'Champ obligatoire';
                    final montant = int.tryParse(value!);
                    if (montant == null) return 'Montant invalide';
                    if (montant <= 0) return 'Le montant doit être positif';
                    if (montant > widget.cotisation.resteAPayer) {
                      return 'Le montant ne peut pas dépasser le reste à payer';
                    }
                    return null;
                  },
                ),
                SizedBox(height: 16),
                TextFormField(
                  controller: _notesController,
                  decoration: InputDecoration(
                    labelText: 'Notes (optionnel)',
                    prefixIcon: Icon(Icons.note),
                  ),
                  maxLines: 3,
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text('Annuler'),
        ),
        ElevatedButton(
          onPressed: _processPayment,
          child: Text('Payer'),
        ),
      ],
    );
  }

  void _processPayment() {
    if (_formKey.currentState?.validate() == true) {
      final montant = int.parse(_montantController.text);
      final nouveauMontantPaye = widget.cotisation.montantPaye + montant;

      // 1. Créer l'enregistrement de paiement
      final paiement = Paiement(
        adherentId: widget.adherent.id,
        annee: widget.cotisation.annee,
        montantVerse: montant,
        datePaiement: DateTime.now(),
        statut: StatutPaiement.complete,
        methode: _convertMethodePaiement(_methodePaiement),
        notes: _notesController.text.isNotEmpty ? _notesController.text : null,
      );

      // 2. Ajouter le paiement (notifie paiementProvider)
      ref.read(paiementProvider.notifier).addPaiement(paiement);

      // 3. Mettre à jour la cotisation (notifie cotisationProvider)
      final cotisationMaj = widget.cotisation.copyWith(
        montantPaye: nouveauMontantPaye,
        dateModification: DateTime.now(),
        motifModification:
            'Paiement de $montant FCFA par $_methodePaiement${_notesController.text.isNotEmpty ? ' - ${_notesController.text}' : ''}',
      );

      ref.read(cotisationProvider.notifier).updateCotisation(cotisationMaj);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Paiement de $montant FCFA enregistré avec succès!'),
          backgroundColor: Colors.green,
        ),
      );

      Navigator.pop(context);
    }
  }

  MethodePaiement _convertMethodePaiement(String methode) {
    switch (methode) {
      case 'Espèce':
        return MethodePaiement.espece;
      case 'Mobile Money':
        return MethodePaiement.mobileMoney;
      case 'Virement':
        return MethodePaiement.virement;
      case 'Chèque':
        return MethodePaiement.cheque;
      default:
        return MethodePaiement.espece;
    }
  }
}

class GlobalCotisationDialog extends ConsumerStatefulWidget {
  final int anneeActuelle;

  const GlobalCotisationDialog({Key? key, required this.anneeActuelle})
      : super(key: key);

  @override
  ConsumerState<GlobalCotisationDialog> createState() =>
      _GlobalCotisationDialogState();
}

class _GlobalCotisationDialogState
    extends ConsumerState<GlobalCotisationDialog> {
  final _formKey = GlobalKey<FormState>();
  final _anneeController = TextEditingController();
  final _montantController = TextEditingController();
  bool _useCustomAmount = false;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _anneeController.text = widget.anneeActuelle.toString();
  }

  @override
  void dispose() {
    _anneeController.dispose();
    _montantController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Row(
        children: [
          Icon(Icons.group_add, color: AppColors.primary),
          SizedBox(width: 12),
          Expanded(
            child: Text(
              'Ajout Global de Cotisations',
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Cette fonctionnalité va créer une cotisation pour tous les adhérents qui n\'en ont pas encore pour l\'année spécifiée.',
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey.shade600,
              ),
            ),
            SizedBox(height: 16),
            TextFormField(
              controller: _anneeController,
              decoration: InputDecoration(
                labelText: 'Année',
                prefixIcon: Icon(Icons.calendar_today),
              ),
              keyboardType: TextInputType.number,
              validator: (value) {
                if (value?.isEmpty == true) return 'Champ obligatoire';
                final annee = int.tryParse(value!);
                if (annee == null) return 'Année invalide';
                if (annee < 2000 || annee > 2100)
                  return 'Année hors plage valide';
                return null;
              },
            ),
            SizedBox(height: 16),
            CheckboxListTile(
              title: Text('Utiliser un montant personnalisé'),
              subtitle: Text(
                  'Sinon, le montant par défaut de chaque adhérent sera utilisé'),
              value: _useCustomAmount,
              onChanged: (value) {
                setState(() {
                  _useCustomAmount = value!;
                  if (!value) {
                    _montantController.clear();
                  }
                });
              },
              controlAffinity: ListTileControlAffinity.leading,
            ),
            if (_useCustomAmount) ...[
              SizedBox(height: 8),
              TextFormField(
                controller: _montantController,
                decoration: InputDecoration(
                  labelText: 'Montant personnalisé (FCFA)',
                  prefixIcon: Icon(Icons.money),
                ),
                keyboardType: TextInputType.number,
                validator: (value) {
                  if (_useCustomAmount && (value?.isEmpty == true)) {
                    return 'Champ obligatoire';
                  }
                  if (value?.isNotEmpty == true) {
                    final montant = int.tryParse(value!);
                    if (montant == null) return 'Montant invalide';
                    if (montant <= 0) return 'Le montant doit être positif';
                  }
                  return null;
                },
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isLoading ? null : () => Navigator.pop(context),
          child: Text('Annuler'),
        ),
        ElevatedButton(
          onPressed: _isLoading ? null : _createGlobalCotisations,
          child: _isLoading
              ? SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text('Créer les cotisations'),
        ),
      ],
    );
  }

  void _createGlobalCotisations() async {
    if (_formKey.currentState?.validate() == true) {
      setState(() => _isLoading = true);

      try {
        final annee = int.parse(_anneeController.text);
        final montantPersonnalise =
            _useCustomAmount && _montantController.text.isNotEmpty
                ? int.parse(_montantController.text)
                : null;

        await ref.read(cotisationProvider.notifier).ajouterCotisationGlobale(
              annee,
              montantPersonnalise: montantPersonnalise,
            );
        if (!mounted) return;

        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                Icon(Icons.check_circle, color: Colors.white),
                SizedBox(width: 12),
                Text('Cotisations globales créées avec succès!'),
              ],
            ),
            backgroundColor: Colors.green,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        );
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                Icon(Icons.error, color: Colors.white),
                SizedBox(width: 12),
                Text('Erreur: ${e.toString()}'),
              ],
            ),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        );
      } finally {
        if (mounted) setState(() => _isLoading = false);
      }
    }
  }
}
