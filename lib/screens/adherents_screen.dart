import 'package:flutter/material.dart';
import '../config/app_dimensions.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart' as provider;
import '../models/adherent.dart';
import '../models/cotisation.dart';
import '../models/paiement.dart';
import '../providers/adherent_provider.dart';
import '../providers/paiement_provider.dart';
import '../providers/cotisation_provider.dart';
import '../providers/benefice_provider.dart';
import '../providers/rapport_provider.dart';
import '../providers/search_provider.dart';
import '../services/auth_service.dart';
import '../services/audit_service.dart';
import '../services/theme_service.dart';
import '../config/app_colors.dart';
import 'dart:math' as math;
import '../utils/constants.dart';
import '../widgets/loading_widget.dart';
import '../widgets/empty_state_widget.dart';
import '../widgets/rounded_content_scaffold.dart';
import '../widgets/custom_tab_bar.dart';
import 'cotisations_screen.dart';
import '../widgets/bottom_sheets/reusable_bottom_sheet.dart';
import '../widgets/custom_sliver_app_bar.dart';
import '../widgets/components/custom_text_input.dart';
import '../widgets/components/custom_date_input.dart';
import '../widgets/components/custom_button.dart';

class AdherentsScreen extends ConsumerStatefulWidget {
  @override
  ConsumerState<AdherentsScreen> createState() => _AdherentsScreenState();
}

class _AdherentsScreenState extends ConsumerState<AdherentsScreen>
    with TickerProviderStateMixin {
  // Tab controller
  late TabController _tabController;

  // Animation controllers
  late AnimationController _fabAnimationController;
  late AnimationController _listAnimationController;
  late Animation<double> _fabScaleAnimation;
  late Animation<Offset> _fabSlideAnimation;

  @override
  void initState() {
    super.initState();

    // Initialiser le TabController
    _tabController = TabController(length: 3, vsync: this);

    // Animation pour le FloatingActionButton
    _fabAnimationController = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    );

    _fabScaleAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _fabAnimationController,
      curve: Curves.elasticOut,
    ));

    _fabSlideAnimation = Tween<Offset>(
      begin: const Offset(0, 1.5),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _fabAnimationController,
      curve: Curves.easeOutBack,
    ));

    // Animation pour la liste
    _listAnimationController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );

    // Démarrer les animations
    _fabAnimationController.forward();
    _listAnimationController.forward();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _fabAnimationController.dispose();
    _listAnimationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final adherentsAsync = ref.watch(adherentProvider);
    final canWrite = provider.Provider.of<AuthService>(context).canWrite;

    return RoundedContentScaffold(
      body: SafeArea(
        child: Column(
          children: [
            _buildHeaderSection(),
            const SizedBox(height: 8),
            // Menu tab global et centralisé
            _buildTabSection(),
            Expanded(
              child: adherentsAsync.when(
                loading: () => const LoadingWidget(),
                error: (error, stack) => Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(24),
                          decoration: BoxDecoration(
                            color: AppColors.error.toSurface(),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: AppColors.error.withOpacity(0.2),
                            ),
                          ),
                          child: Icon(
                            Icons.error_outline,
                            size: 48,
                            color: AppColors.error,
                          ),
                        ),
                        const SizedBox(height: 24),
                        Text(
                          'Erreur de chargement',
                          style: Theme.of(context)
                              .textTheme
                              .headlineSmall
                              ?.copyWith(
                                fontWeight: FontWeight.w600,
                                color: AppColors.getTextColor(
                                    ThemeService().isDarkMode),
                              ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          error.toString(),
                          textAlign: TextAlign.center,
                          style:
                              Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    color: AppColors.getTextColor(
                                        ThemeService().isDarkMode,
                                        type: TextType.secondary),
                                  ),
                        ),
                        const SizedBox(height: 24),
                        ElevatedButton.icon(
                          onPressed: () => ref
                              .read(adherentProvider.notifier)
                              .loadAdherents(),
                          icon: const Icon(Icons.refresh),
                          label: const Text('Réessayer'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: AppColors.white,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 24, vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                data: (adherents) => _buildTabContent(adherents),
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: (canWrite && _tabController.index != 2)
          ? Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                boxShadow: AppDimensions.getBottomSheetShadow(context),
              ),
              child: FloatingActionButton.extended(
                heroTag: 'adherents_fab',
                onPressed: _showAddAdherentDialog,
                icon: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.add,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
                label: const Text(
                  'Ajouter',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
                backgroundColor: AppColors.primary,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            )
          : null,
    );
  }

  Widget _buildHeaderSection() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Column(
        children: [
          // Header avec titre et compteur
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Adhérents',
                      style:
                          Theme.of(context).textTheme.headlineMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: AppColors.getTextColor(
                                    ThemeService().isDarkMode),
                              ),
                    ),
                    const SizedBox(height: 4),
                    Consumer(
                      builder: (context, ref, child) {
                        final adherentsAsync = ref.watch(adherentProvider);
                        return adherentsAsync.when(
                          data: (adherents) => Text(
                            '${adherents.length} adhérent(s)',
                            style: Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.copyWith(
                                  color: AppColors.getTextColor(
                                      ThemeService().isDarkMode,
                                      type: TextType.secondary),
                                ),
                          ),
                          loading: () => const SizedBox(),
                          error: (_, __) => const SizedBox(),
                        );
                      },
                    ),
                  ],
                ),
              ),
              // Bouton filtre
              Container(
                decoration: BoxDecoration(
                  color: AppColors.getSurfaceColor(ThemeService().isDarkMode),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppColors.getBorderColor(ThemeService().isDarkMode),
                  ),
                ),
                child: PopupMenuButton<String>(
                  icon: Icon(
                    Icons.more_vert,
                    color: AppColors.getTextColor(ThemeService().isDarkMode),
                  ),
                  onSelected: (value) {
                    if (value == 'import') {
                      _showImportDialog();
                    } else if (value == 'clear_all') {
                      _showClearAllDialog();
                    } else if (value == 'filter') {
                      _showFilterDialog();
                    }
                  },
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  itemBuilder: (context) {
                    final isSuperAdmin = provider.Provider.of<AuthService>(
                            context,
                            listen: false)
                        .isSuperAdmin;
                    return [
                      if (isSuperAdmin)
                        PopupMenuItem(
                          value: 'import',
                          child: Row(
                            children: [
                              Icon(
                                Icons.upload_file,
                                color: AppColors.primary,
                                size: 20,
                              ),
                              const SizedBox(width: 12),
                              Text(
                                'Importer liste',
                                style: TextStyle(
                                  color: AppColors.getTextColor(
                                      ThemeService().isDarkMode),
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      if (isSuperAdmin)
                        PopupMenuItem(
                          value: 'clear_all',
                          child: Row(
                            children: [
                              Icon(
                                Icons.delete_sweep,
                                color: AppColors.error,
                                size: 20,
                              ),
                              const SizedBox(width: 12),
                              Text(
                                'Tout vider',
                                style: TextStyle(
                                  color: AppColors.error,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      PopupMenuItem(
                        value: 'filter',
                        child: Row(
                          children: [
                            Icon(
                              Icons.tune,
                              color: AppColors.getTextColor(
                                  ThemeService().isDarkMode),
                              size: 20,
                            ),
                            const SizedBox(width: 12),
                            Text(
                              'Filtrer',
                              style: TextStyle(
                                color: AppColors.getTextColor(
                                    ThemeService().isDarkMode),
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ];
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTabSection() {
    return Column(
      children: [
        // TabBar personnalisé unifié - hauteur réduite
        CustomTabBar(
          height: 32, // Réduit de 40 à 32
          controller: _tabController,
          tabs: [
            TabItem(
              title: 'Tous',
              icon: Icons.people_outline,
            ),
            TabItem(
              title: 'Actifs',
              icon: Icons.check_circle_outline,
            ),
            TabItem(
              title: 'Inactifs',
              icon: Icons.block_outlined,
            ),
          ],
        ),
        SizedBox(height: 8), // Réduit de 16 à 8
      ],
    );
  }

  Widget _buildTabContent(List<Adherent> adherents) {
    return TabBarView(
      controller: _tabController,
      children: [
        // Onglet 1: Tous les adhérents
        _buildAdherentsList(adherents),
        // Onglet 2: Adhérents actifs uniquement
        _buildAdherentsList(
            adherents.where((a) => a.estActif == true).toList()),
        // Onglet 3: Adhérents inactifs uniquement
        _buildAdherentsList(
            adherents.where((a) => a.estActif == false).toList()),
      ],
    );
  }

  Widget _buildAdherentsList(List<Adherent> adherents) {
    final searchQuery = ref.watch(adherentsSearchQueryProvider);
    List<Adherent> filteredAdherents = searchQuery.isEmpty
        ? adherents
        : ref.read(adherentProvider.notifier).searchAdherents(searchQuery);

    final canWrite = provider.Provider.of<AuthService>(context).canWrite;
    if (filteredAdherents.isEmpty) {
      return EmptyStateWidget(
        icon: Icons.people_outline,
        title: searchQuery.isEmpty ? 'Aucun adhérent' : 'Aucun résultat',
        subtitle: searchQuery.isEmpty
            ? (canWrite
                ? 'Ajoutez votre premier adhérent'
                : 'Aucun adhérent enregistré')
            : 'Essayez une autre recherche',
        action: canWrite && searchQuery.isEmpty && _tabController.index != 2
            ? FloatingActionButton(
                heroTag: 'adherents_empty_fab',
                onPressed: _showAddAdherentDialog,
                elevation: 0,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16)),
                child: Icon(Icons.add),
              )
            : null,
      );
    }

    return RefreshIndicator(
      onRefresh: () async {
        await ref.read(adherentProvider.notifier).loadAdherents();
        // Réinitialiser l'animation de la liste
        _listAnimationController.reset();
        _listAnimationController.forward();
      },
      child: ListView.builder(
        itemCount: filteredAdherents.length,
        itemBuilder: (context, index) {
          final adherent = filteredAdherents[index];
          return AnimatedBuilder(
            animation: _listAnimationController,
            builder: (context, child) {
              final animationDelay = (index * 100).clamp(0, 800);
              final animationValue =
                  (_listAnimationController.value * 1000 - animationDelay) /
                      1000;

              return SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0.3, 0),
                  end: Offset.zero,
                ).animate(CurvedAnimation(
                  parent: _listAnimationController,
                  curve: Interval(
                    animationDelay / 1000,
                    math.min(1.0, (animationDelay + 300) / 1000),
                    curve: Curves.easeOutCubic,
                  ),
                )),
                child: FadeTransition(
                  opacity: Tween<double>(
                    begin: 0.0,
                    end: 1.0,
                  ).animate(CurvedAnimation(
                    parent: _listAnimationController,
                    curve: Interval(
                      animationDelay / 1000,
                      math.min(1.0, (animationDelay + 300) / 1000),
                      curve: Curves.easeOut,
                    ),
                  )),
                  child: _buildAdherentCard(adherent),
                ),
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildAdherentCard(Adherent adherent) {
    final isDarkMode = ThemeService().isDarkMode;
    final isActive = adherent.estActif;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.getSurfaceColor(isDarkMode),
        borderRadius: BorderRadius.circular(10),
        boxShadow: AppDimensions.getBottomSheetShadow(context),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => _viewAdherentDetails(adherent),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                // Avatar light et rond
                Hero(
                  tag: 'avatar_${adherent.id}',
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: isActive
                          ? AppColors.primary.withOpacity(0.08)
                          : AppColors.grey400.withOpacity(0.05),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: isActive
                            ? AppColors.primary.withOpacity(0.2)
                            : AppColors.grey400.withOpacity(0.1),
                        width: 1,
                      ),
                    ),
                    child: adherent.photoUrl.isNotEmpty
                        ? ClipRRect(
                            borderRadius: BorderRadius.circular(20),
                            child: Image.network(
                              adherent.photoUrl,
                              width: 40,
                              height: 40,
                              fit: BoxFit.cover,
                              errorBuilder: (context, error, stackTrace) {
                                return Icon(
                                  Icons.person,
                                  color: isActive
                                      ? AppColors.primary.withOpacity(0.6)
                                      : AppColors.grey400.withOpacity(0.6),
                                  size: 20,
                                );
                              },
                            ),
                          )
                        : Icon(
                            Icons.person,
                            color: isActive
                                ? AppColors.primary.withOpacity(0.6)
                                : AppColors.grey400.withOpacity(0.6),
                            size: 20,
                          ),
                  ),
                ),
                const SizedBox(width: 12),
                // Informations principales compactes
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Nom avec badge de statut compact
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              adherent.nomComplet,
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 14,
                                color: AppColors.getTextColor(isDarkMode),
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 6),
                          // Badge de statut compact
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: isActive
                                  ? AppColors.success.withOpacity(0.08)
                                  : AppColors.error.withOpacity(0.08),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: isActive
                                    ? AppColors.success.withOpacity(0.2)
                                    : AppColors.error.withOpacity(0.2),
                                width: 0.5,
                              ),
                            ),
                            child: Text(
                              isActive ? 'Actif' : 'Inactif',
                              style: TextStyle(
                                color: isActive
                                    ? AppColors.success
                                    : AppColors.error,
                                fontSize: 8,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      // Informations secondaires compactes
                      Row(
                        children: [
                          Icon(
                            Icons.phone_outlined,
                            size: 12,
                            color: AppColors.getTextColor(isDarkMode,
                                type: TextType.secondary),
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              adherent.telephone,
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.getTextColor(isDarkMode,
                                    type: TextType.secondary),
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Icon(
                            Icons.calendar_today_outlined,
                            size: 12,
                            color: AppColors.getTextColor(isDarkMode,
                                type: TextType.tertiary),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            DateFormat('dd MMM yyyy')
                                .format(adherent.dateAdhesion),
                            style: TextStyle(
                              fontSize: 11,
                              color: AppColors.getTextColor(isDarkMode,
                                  type: TextType.tertiary),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                // Menu actions compact
                PopupMenuButton<String>(
                  onSelected: (value) => _handleMenuAction(value, adherent),
                  icon: Icon(
                    Icons.more_vert,
                    size: 18,
                    color: AppColors.getTextColor(isDarkMode,
                        type: TextType.secondary),
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  elevation: 4,
                  itemBuilder: (context) {
                    final authService = provider.Provider.of<AuthService>(
                        context,
                        listen: false);
                    final canWrite = authService.canWrite;
                    final isSuperAdmin = authService.isSuperAdmin;
                    return [
                      PopupMenuItem(
                        value: 'view',
                        child: Row(
                          children: [
                            Icon(
                              Icons.visibility_outlined,
                              color: AppColors.getTextColor(isDarkMode),
                              size: 18,
                            ),
                            const SizedBox(width: 10),
                            Text(
                              'Voir les détails',
                              style: TextStyle(
                                color: AppColors.getTextColor(isDarkMode),
                                fontWeight: FontWeight.w500,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (canWrite) ...[
                        PopupMenuItem(
                          value: 'edit',
                          child: Row(
                            children: [
                              Icon(
                                Icons.edit_outlined,
                                color: AppColors.primary,
                                size: 18,
                              ),
                              const SizedBox(width: 10),
                              Text(
                                'Modifier',
                                style: TextStyle(
                                  color: AppColors.getTextColor(isDarkMode),
                                  fontWeight: FontWeight.w500,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (adherent.estActif)
                          PopupMenuItem(
                            value: 'add_cotisation',
                            child: Row(
                              children: [
                                Icon(
                                  Icons.payments_outlined,
                                  color: AppColors.success,
                                  size: 18,
                                ),
                                const SizedBox(width: 10),
                                Text(
                                  'Ajouter cotisation',
                                  style: TextStyle(
                                    color: AppColors.getTextColor(isDarkMode),
                                    fontWeight: FontWeight.w500,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                      // Activer/désactiver/supprimer un compte : réservé au super admin.
                      if (isSuperAdmin) ...[
                        PopupMenuItem(
                          value: 'toggle',
                          child: Row(
                            children: [
                              Icon(
                                adherent.estActif
                                    ? Icons.block_outlined
                                    : Icons.check_circle_outline,
                                color: adherent.estActif
                                    ? AppColors.warning
                                    : AppColors.success,
                                size: 18,
                              ),
                              const SizedBox(width: 10),
                              Text(
                                adherent.estActif ? 'Désactiver' : 'Activer',
                                style: TextStyle(
                                  color: AppColors.getTextColor(isDarkMode),
                                  fontWeight: FontWeight.w500,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                        PopupMenuItem(
                          value: 'delete',
                          child: Row(
                            children: [
                              Icon(
                                Icons.delete_outline,
                                color: AppColors.error,
                                size: 18,
                              ),
                              const SizedBox(width: 10),
                              Text(
                                'Supprimer',
                                style: TextStyle(
                                  color: AppColors.error,
                                  fontWeight: FontWeight.w500,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ];
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _handleMenuAction(String action, Adherent adherent) {
    switch (action) {
      case 'view':
        _viewAdherentDetails(adherent);
        break;
      case 'edit':
        _showEditAdherentDialog(adherent);
        break;
      case 'toggle':
        _toggleAdherentStatus(adherent);
        break;
      case 'add_cotisation':
        _showAddCotisationDialog(adherent);
        break;
      case 'delete':
        _showDeleteConfirmation(adherent);
        break;
    }
  }

  void _viewAdherentDetails(Adherent adherent) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => AdherentDetailsScreen(adherent: adherent),
      ),
    );
  }

  void _showAddAdherentDialog() {
    ReusableBottomSheet.show(
      context: context,
      title: 'Nouvel Adhérent',
      subtitle: 'Saisissez les informations du nouvel adhérent',
      icon: Icons.person_add_rounded,
      iconColor: AppColors.primary,
      iconBackgroundColor: AppColors.primary.withOpacity(0.1),
      initialChildSize: 0.85,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      wrapWithScrollView: false,
      content: const AdherentFormScreen(),
    ).then((_) {
      ref.read(adherentProvider.notifier).loadAdherents();
    });
  }

  void _showEditAdherentDialog(Adherent adherent) {
    ReusableBottomSheet.show(
      context: context,
      title: 'Modifier l\'Adhérent',
      subtitle: 'Modifiez les informations de ${adherent.nomComplet}',
      icon: Icons.edit_rounded,
      iconColor: AppColors.primary,
      iconBackgroundColor: AppColors.primary.withOpacity(0.1),
      initialChildSize: 0.85,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      wrapWithScrollView: false,
      content: AdherentFormScreen(adherent: adherent),
    ).then((_) {
      ref.read(adherentProvider.notifier).loadAdherents();
    });
  }

  void _toggleAdherentStatus(Adherent adherent) {
    final updatedAdherent = adherent.copyWith(estActif: !adherent.estActif);
    ref.read(adherentProvider.notifier).updateAdherent(updatedAdherent);
    AuditService.log(
        adherent.estActif
            ? 'Désactivation d\'un adhérent'
            : 'Activation d\'un adhérent',
        cible: adherent.nomComplet);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          adherent.estActif ? 'Adhérent désactivé' : 'Adhérent activé',
        ),
      ),
    );
  }

  void _showAddCotisationDialog(Adherent adherent) {
    ReusableBottomSheet.show(
      context: context,
      title: 'Nouvelle Cotisation',
      subtitle: 'Pour ${adherent.nomComplet}',
      icon: Icons.add_card_rounded,
      iconColor: AppColors.primary,
      iconBackgroundColor: AppColors.primary.withOpacity(0.1),
      initialChildSize: 0.85,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      wrapWithScrollView: false,
      content: CotisationFormScreen(adherent: adherent),
    );
  }

  void _showDeleteConfirmation(Adherent adherent) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Supprimer l\'adhérent'),
        content: Text(
          'Êtes-vous sûr de vouloir supprimer ${adherent.nomComplet}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(AppStrings.annuler),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              ref.read(adherentProvider.notifier).deleteAdherent(adherent.id);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Adhérent supprimé')),
              );
            },
            child: Text('Supprimer', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  void _showClearAllDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            Icon(
              Icons.warning_amber,
              color: AppColors.error,
              size: 24,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                '⚠️ ATTENTION - Suppression totale',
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
              'Cette action va SUPPRIMER DÉFINITIVEMENT:',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: AppColors.error,
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 16),
            ...[
              '❌ Tous les adhérents',
              '❌ Toutes les cotisations',
              '❌ Tout l\'historique des paiements',
              '❌ Tous les rapports générés',
            ].map((item) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    children: [
                      Text(
                        item,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: AppColors.error,
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                    ],
                  ),
                )),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.error.toSurface(),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppColors.error.withOpacity(0.5),
                  width: 2,
                ),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.dangerous,
                        color: AppColors.error,
                        size: 24,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Cette action est IRRÉVERSIBLE!',
                          style:
                              Theme.of(context).textTheme.bodyLarge?.copyWith(
                                    color: AppColors.error,
                                    fontWeight: FontWeight.w800,
                                  ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Aucune récupération ne sera possible.',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: AppColors.error,
                          fontWeight: FontWeight.w500,
                        ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'Annuler',
              style: TextStyle(
                color: AppColors.getTextColor(ThemeService().isDarkMode),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              await _clearAllData();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: AppColors.white,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            ),
            child: Text(
              'Tout supprimer',
              style: TextStyle(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _clearAllData() async {
    // Afficher un indicateur de chargement
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: AppColors.error),
            const SizedBox(height: 16),
            Text(
              'Suppression en cours...',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: AppColors.getTextColor(ThemeService().isDarkMode),
              ),
            ),
            Text(
              'Veuillez patienter',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.getTextColor(ThemeService().isDarkMode,
                        type: TextType.secondary),
                  ),
            ),
          ],
        ),
      ),
    );

    try {
      // Exécuter la suppression de toutes les données
      await ref.read(adherentProvider.notifier).clearAllData();
      // clearAllData() ne recharge que les adhérents : sans ces appels, les
      // autres écrans (Cotisations, Paiements, Bénéfices, Rapports)
      // continuaient d'afficher leurs anciennes données en mémoire après le
      // "nettoyage complet", donnant l'impression que le bouton ne marche
      // pas vraiment.
      await Future.wait([
        ref.read(cotisationProvider.notifier).loadCotisations(),
        ref.read(paiementProvider.notifier).loadPaiements(),
        ref.read(beneficeProvider.notifier).loadBenefices(),
        ref.read(rapportProvider.notifier).loadRapports(),
      ]);
      if (!mounted) return;

      // Fermer le dialogue de chargement
      Navigator.pop(context);

      // Afficher un message de succès
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.success,
          content: Row(
            children: [
              Icon(Icons.check_circle, color: AppColors.white),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Toutes les données ont été supprimées avec succès!',
                  style: TextStyle(
                    color: AppColors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          duration: const Duration(seconds: 4),
        ),
      );

      // Réinitialiser les animations de la liste
      _listAnimationController.reset();
      _listAnimationController.forward();
    } catch (error) {
      if (!mounted) return;
      // Fermer le dialogue de chargement
      Navigator.pop(context);

      // Afficher un message d'erreur
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.error,
          content: Row(
            children: [
              Icon(Icons.error, color: AppColors.white),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Erreur lors de la suppression: $error',
                  style: TextStyle(color: AppColors.white),
                ),
              ),
            ],
          ),
          duration: const Duration(seconds: 5),
        ),
      );
    }
  }

  void _showImportDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            Icon(
              Icons.upload_file,
              color: AppColors.primary,
              size: 24,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Importer nouvelle liste',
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
              'Cette action va:',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            ...[
              '❌ Supprimer tous les adhérents existants',
              '✅ Importer la nouvelle liste de 39 adhérents',
              '✅ Conserver les cotisations et paiements existants',
            ].map((item) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Text(
                    item,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                )),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.warning.toSurface(),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: AppColors.warning.withOpacity(0.3),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.warning_amber,
                    color: AppColors.warning,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Cette action est irréversible!',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: AppColors.warning,
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Annuler'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              await _importNewAdherents();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: AppColors.white,
            ),
            child: Text('Importer'),
          ),
        ],
      ),
    );
  }

  Future<void> _importNewAdherents() async {
    // Afficher un indicateur de chargement
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: AppColors.primary),
            const SizedBox(height: 16),
            Text('Importation en cours...'),
            Text(
              'Veuillez patienter',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.getTextColor(ThemeService().isDarkMode,
                        type: TextType.secondary),
                  ),
            ),
          ],
        ),
      ),
    );

    try {
      // Créer la liste des nouveaux adhérents à partir de la liste complète
      final newAdherents = [
        Adherent(
          nom: 'YAO',
          prenom: 'KOUASSI ETIENNE',
          telephone: '0504392510',
          montantAnnuelContribution: 50000,
        ),
        Adherent(
          nom: 'KOFFI',
          prenom: 'YAO VALENTIN',
          telephone: '0708372926',
          montantAnnuelContribution: 60000,
        ),
        Adherent(
          nom: 'KOUAKOU',
          prenom: 'BROU DESIRE',
          telephone: '0758256724',
          montantAnnuelContribution: 50000,
        ),
        Adherent(
          nom: 'KOUAME',
          prenom: 'ADRIEN',
          telephone: '0759329607',
          montantAnnuelContribution: 50000,
        ),
        Adherent(
          nom: 'KOUAKOU',
          prenom: 'EUGENE',
          telephone: '0708234209',
          montantAnnuelContribution: 50000,
        ),
        Adherent(
          nom: 'KANGAH',
          prenom: 'KOUADIO RODRIGUE',
          telephone: '0707394444',
          montantAnnuelContribution: 50000,
        ),
        Adherent(
          nom: 'KOFFI',
          prenom: 'YAO ALBERT',
          telephone: '0707058217',
          montantAnnuelContribution: 50000,
        ),
        Adherent(
          nom: 'YAO',
          prenom: 'KOUADIO PARFAIT',
          telephone: '0748855948',
          montantAnnuelContribution: 50000,
        ),
        Adherent(
          nom: 'YAO',
          prenom: 'MARCELLIN',
          telephone: '0101650936',
          montantAnnuelContribution: 50000,
        ),
        Adherent(
          nom: 'YAO',
          prenom: 'KABEGE',
          telephone: '0709541039',
          montantAnnuelContribution: 50000,
        ),
        Adherent(
          nom: 'KOUAME',
          prenom: 'KOUAKOU EDMOND',
          telephone: '0707673232',
          montantAnnuelContribution: 50000,
        ),
        Adherent(
          nom: 'YAO',
          prenom: 'MATHURIN',
          telephone: '0709983874',
          montantAnnuelContribution: 50000,
        ),
        Adherent(
          nom: 'KOUAKOU',
          prenom: 'EDMOND',
          telephone: '0749345289',
          montantAnnuelContribution: 50000,
        ),
        Adherent(
          nom: 'KOUAKOU',
          prenom: 'N\'GUESSAN AROUINETTE',
          telephone: '',
          montantAnnuelContribution: 50000,
        ),
        Adherent(
          nom: 'KOUADIO',
          prenom: 'KOUAKI JONAS',
          telephone: '0748804695',
          montantAnnuelContribution: 50000,
        ),
        Adherent(
          nom: 'KOUASSI',
          prenom: 'KOUAKOU LUCIEN',
          telephone: '0759695264',
          montantAnnuelContribution: 50000,
        ),
        Adherent(
          nom: 'KOUASSI',
          prenom: 'KOUAME CAMILLE',
          telephone: '0747967420',
          montantAnnuelContribution: 40000,
        ),
        Adherent(
          nom: 'KOUADIO',
          prenom: 'KOUAKOU JEAN',
          telephone: '0709877128',
          montantAnnuelContribution: 30000,
        ),
        Adherent(
          nom: 'YAO',
          prenom: 'CHRISTIAN',
          telephone: '0709220365',
          montantAnnuelContribution: 30000,
        ),
        Adherent(
          nom: 'KONAN',
          prenom: 'PIERRE',
          telephone: '',
          montantAnnuelContribution: 30000,
        ),
        Adherent(
          nom: 'BROU',
          prenom: 'KOUASSI BENJAMIN',
          telephone: '0748154196',
          montantAnnuelContribution: 25000,
        ),
        Adherent(
          nom: 'N\'GUESSAN',
          prenom: 'ANNICK DIANE',
          telephone: '0727553216',
          montantAnnuelContribution: 25000,
        ),
        Adherent(
          nom: 'SHAKA',
          prenom: 'KOFFI ALEX',
          telephone: '0748201010',
          montantAnnuelContribution: 25000,
        ),
        Adherent(
          nom: 'KOFFI',
          prenom: 'KOUADIO CELESTIN',
          telephone: '0709864401',
          montantAnnuelContribution: 20000,
        ),
        Adherent(
          nom: 'KOFFI',
          prenom: 'AKISSI GEORGETTE',
          telephone: '0747506425',
          montantAnnuelContribution: 20000,
        ),
        Adherent(
          nom: 'KONAN',
          prenom: 'KOFFI FIRMIN',
          telephone: '0747737216',
          montantAnnuelContribution: 20000,
        ),
        Adherent(
          nom: 'KOUASSI',
          prenom: 'AMENAN JACQUELINE',
          telephone: '0708868157',
          montantAnnuelContribution: 20000,
        ),
        Adherent(
          nom: 'KOUADIO',
          prenom: 'ADRIEN',
          telephone: '0787309414',
          montantAnnuelContribution: 20000,
        ),
        Adherent(
          nom: 'KOFFI',
          prenom: 'YAO',
          telephone: '0708804961',
          montantAnnuelContribution: 10000,
        ),
        Adherent(
          nom: 'KANGAH',
          prenom: 'EULALIE',
          telephone: '0759976778',
          montantAnnuelContribution: 10000,
        ),
        Adherent(
          nom: 'KOFFI',
          prenom: 'N\'GOUAN CLARISSE',
          telephone: '0749660300',
          montantAnnuelContribution: 10000,
        ),
        Adherent(
          nom: 'KOUAKOU',
          prenom: 'KOUADIO ARTHUR',
          telephone: '0757259824',
          montantAnnuelContribution: 5000,
        ),
        Adherent(
          nom: 'KOUAKOU',
          prenom: 'YAO FREDERIC',
          telephone: '0768556608',
          montantAnnuelContribution: 5000,
        ),
        Adherent(
          nom: 'KOUADIO',
          prenom: 'YAO SERGE',
          telephone: '0566469740',
          montantAnnuelContribution: 5000,
        ),
        Adherent(
          nom: 'KOUADIO',
          prenom: 'BENJAMIN',
          telephone: '',
          montantAnnuelContribution: 50000,
        ),
        Adherent(
          nom: 'KONAN',
          prenom: 'AHOU JACQUELINE',
          telephone: '',
          montantAnnuelContribution: 50000,
        ),
      ];

      // Exécuter l'importation
      await ref
          .read(adherentProvider.notifier)
          .resetWithNewAdherents(newAdherents);
      if (!mounted) return;

      // Fermer le dialogue de chargement
      Navigator.pop(context);

      // Afficher un message de succès
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.success,
          content: Row(
            children: [
              Icon(Icons.check_circle, color: AppColors.white),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Succès! ${newAdherents.length} adhérents importés',
                  style: TextStyle(color: AppColors.white),
                ),
              ),
            ],
          ),
          duration: const Duration(seconds: 3),
        ),
      );

      // Réinitialiser les animations de la liste
      _listAnimationController.reset();
      _listAnimationController.forward();
    } catch (error) {
      if (!mounted) return;
      // Fermer le dialogue de chargement
      Navigator.pop(context);

      // Afficher un message d'erreur
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.error,
          content: Row(
            children: [
              Icon(Icons.error, color: AppColors.white),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Erreur lors de l\'importation: $error',
                  style: TextStyle(color: AppColors.white),
                ),
              ),
            ],
          ),
          duration: const Duration(seconds: 5),
        ),
      );
    }
  }

  void _showFilterDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Filtrer les adhérents'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text('Tous'),
              onTap: () {
                Navigator.pop(context);
                ref.read(adherentsSearchQueryProvider.notifier).state = '';
              },
            ),
            ListTile(
              title: Text('Actifs uniquement'),
              onTap: () {
                Navigator.pop(context);
                // Implémenter le filtre
              },
            ),
            ListTile(
              title: Text('Inactifs uniquement'),
              onTap: () {
                Navigator.pop(context);
                // Implémenter le filtre
              },
            ),
          ],
        ),
      ),
    );
  }
}

class AdherentDetailsScreen extends ConsumerStatefulWidget {
  final Adherent adherent;

  const AdherentDetailsScreen({Key? key, required this.adherent})
      : super(key: key);

  @override
  ConsumerState<AdherentDetailsScreen> createState() =>
      _AdherentDetailsScreenState();
}

class _AdherentDetailsScreenState extends ConsumerState<AdherentDetailsScreen>
    with TickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;
  late TabController _tabController;
  final ThemeService _themeService = ThemeService();
  final Set<String> _expandedCotisations = <String>{};

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );

    _tabController = TabController(length: 4, vsync: this);

    _fadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeInOut,
    ));

    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.3),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeOutCubic,
    ));

    _animationController.forward();
  }

  @override
  void dispose() {
    _animationController.dispose();
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = _themeService.isDarkMode;

    return Scaffold(
      // Bleu (et non blanc) : les coins arrondis du haut de la carte blanche
      // ci-dessous dévoilent ce fond dans leurs petites encoches
      // transparentes — sans ça, fond et carte étant de la même couleur,
      // l'arrondi ne se voyait pas. primaryDark (et non primary) pour
      // correspondre exactement au bas du dégradé vertical de l'AppBar.
      backgroundColor: AppColors.primaryDark,
      body: CustomScrollView(
        slivers: [
          _buildSliverAppBar(isDarkMode),
          SliverToBoxAdapter(
            child: AnimatedBuilder(
              animation: _animationController,
              builder: (context, child) {
                return FadeTransition(
                  opacity: _fadeAnimation,
                  child: SlideTransition(
                    position: _slideAnimation,
                    child: Container(
                      decoration: BoxDecoration(
                        color: AppColors.getPureBackground(isDarkMode),
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(28),
                        ),
                      ),
                      child: Column(
                        children: [
                          const SizedBox(height: 18),
                          _buildTabBarSection(),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          _buildTabBarView(),
        ],
      ),
    );
  }

  Widget _buildTabBarSection() {
    return CustomTabBar(
      controller: _tabController,
      tabs: [
        TabItem(
          title: 'Informations',
          icon: Icons.person_outline,
        ),
        TabItem(
          title: 'Cotisations',
          icon: Icons.receipt_long,
        ),
        TabItem(
          title: 'Paiements',
          icon: Icons.account_balance_wallet,
        ),
        TabItem(
          title: 'Historique',
          icon: Icons.history,
        ),
      ],
    );
  }

  Widget _buildTabBarView() {
    final isDarkMode = _themeService.isDarkMode;
    return SliverFillRemaining(
      // Fond explicite : le Scaffold est bleu (pour l'encoche arrondie de la
      // carte au-dessus), donc cette zone doit rester blanche par elle-même.
      child: Container(
        color: AppColors.getPureBackground(isDarkMode),
        child: TabBarView(
          controller: _tabController,
          children: [
            _buildInformationsTab(),
            _buildCotisationsTab(),
            _buildPaiementsTab(),
            _buildHistoriqueTab(),
          ],
        ),
      ),
    );
  }

  Widget _buildInformationsTab() {
    final isDarkMode = _themeService.isDarkMode;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: _buildInformationsSection(context),
    );
  }

  Widget _buildCotisationsTab() {
    final isDarkMode = _themeService.isDarkMode;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          _buildAdherentCotisationsList(isDarkMode),
        ],
      ),
    );
  }

  Widget _buildAdherentCotisationsList(bool isDarkMode) {
    return Consumer(
      builder: (context, ref, child) {
        final cotisationsAsync = ref.watch(cotisationProvider);

        return cotisationsAsync.when(
          loading: () => Center(
            child: CircularProgressIndicator(
              color: AppColors.primary,
            ),
          ),
          error: (error, stack) => Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.error_outline,
                  size: 64,
                  color: AppColors.error,
                ),
                const SizedBox(height: 16),
                Text(
                  'Erreur de chargement',
                  style: TextStyle(
                    fontSize: 18,
                    color: AppColors.getTextColor(isDarkMode),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  error.toString(),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.getTextColor(isDarkMode,
                        type: TextType.secondary),
                  ),
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () => ref.refresh(cotisationProvider),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Réessayer'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: AppColors.white,
                  ),
                ),
              ],
            ),
          ),
          data: (cotisations) {
            // Filtrer les cotisations pour cet adhérent uniquement
            final adherentCotisations = cotisations
                .where((c) => c.adherentId == widget.adherent.id)
                .toList()
              ..sort((a, b) => b.annee.compareTo(a.annee));

            if (adherentCotisations.isEmpty) {
              return Center(
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.receipt_long_outlined,
                        size: 64,
                        color: AppColors.getTextColor(isDarkMode,
                            type: TextType.tertiary),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Aucune cotisation trouvée',
                        style: TextStyle(
                          fontSize: 18,
                          color: AppColors.getTextColor(isDarkMode),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Cet adhérent n\'a pas encore de cotisation enregistrée',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: AppColors.getTextColor(isDarkMode,
                              type: TextType.secondary),
                        ),
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton.icon(
                        onPressed: () => ref.refresh(cotisationProvider),
                        icon: const Icon(Icons.refresh),
                        label: const Text('Actualiser'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: AppColors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }

            return Column(
              children: [
                // Résumé compact des cotisations
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.getSurfaceColor(isDarkMode),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: AppColors.getBorderColor(isDarkMode),
                      width: 0.5,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.info_outline,
                        color: AppColors.info,
                        size: 14,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          '${adherentCotisations.length} cotisation(s)',
                          style: TextStyle(
                            color: AppColors.getTextColor(isDarkMode),
                            fontWeight: FontWeight.w500,
                            fontSize: 11,
                          ),
                        ),
                      ),
                      GestureDetector(
                        onTap: () => ref.refresh(cotisationProvider),
                        child: Icon(
                          Icons.refresh,
                          color: AppColors.primary,
                          size: 14,
                        ),
                      ),
                    ],
                  ),
                ),
                // Afficher les cotisations sans cartes
                ...adherentCotisations.map((cotisation) {
                  return _buildCotisationItem(cotisation, isDarkMode);
                }).toList(),
              ],
            );
          },
        );
      },
    );
  }

  void _showPaymentDialog(Cotisation cotisation) {
    showDialog(
      context: context,
      builder: (context) => PaymentDialog(
        cotisation: cotisation,
        adherent: widget.adherent,
      ),
    ).then((_) {
      ref.read(cotisationProvider.notifier).loadCotisations();
      ref.read(paiementProvider.notifier).loadPaiements();
    });
  }

  Widget _buildCotisationItem(Cotisation cotisation, bool isDarkMode) {
    final canWrite = provider.Provider.of<AuthService>(context).canWrite;
    final estSoldee = cotisation.estSoldee;
    final statusColor = estSoldee
        ? AppColors.success
        : cotisation.montantPaye > 0
            ? AppColors.warning
            : AppColors.error;
    final isExpanded = _expandedCotisations.contains(cotisation.id);

    final statusBgColor = isDarkMode
        ? statusColor.withOpacity(0.18)
        : (estSoldee
            ? const Color(0xFFDCFCE7)
            : cotisation.montantPaye > 0
                ? const Color(0xFFFEF3C7)
                : const Color(0xFFFEE2E2));

    final statusTextColor = isDarkMode
        ? statusColor
        : (estSoldee
            ? const Color(0xFF166534)
            : cotisation.montantPaye > 0
                ? const Color(0xFF92400E)
                : const Color(0xFF991B1B));

    return GestureDetector(
      onTap: () {
        setState(() {
          if (isExpanded) {
            _expandedCotisations.remove(cotisation.id);
          } else {
            _expandedCotisations.add(cotisation.id);
          }
        });
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(
          color: AppColors.getSurfaceColor(isDarkMode),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isDarkMode
                ? AppColors.white.withOpacity(0.08)
                : AppColors.grey200,
            width: 1.0,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(isDarkMode ? 0.2 : 0.02),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: statusColor.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.receipt_long_rounded,
                      color: statusColor,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              'Année ${cotisation.annee}',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                                color: AppColors.getTextColor(isDarkMode),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: statusBgColor,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                cotisation.statut,
                                style: TextStyle(
                                  color: statusTextColor,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 10,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Text(
                              cotisation.montantFormate,
                              style: TextStyle(
                                color: AppColors.getTextColor(isDarkMode,
                                    type: TextType.secondary),
                                fontWeight: FontWeight.w600,
                                fontSize: 11,
                              ),
                            ),
                            if (canWrite && !estSoldee) ...[
                              const SizedBox(width: 6),
                              Text(
                                '(Reste: -${cotisation.resteFormate})',
                                style: const TextStyle(
                                  color: AppColors.error,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '${cotisation.pourcentagePaye.toStringAsFixed(0)}%',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                          color: statusColor,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Icon(
                        isExpanded
                            ? Icons.keyboard_arrow_up
                            : Icons.keyboard_arrow_down,
                        size: 18,
                        color: AppColors.getTextColor(isDarkMode,
                            type: TextType.tertiary),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: (cotisation.pourcentagePaye / 100).clamp(0.0, 1.0),
                  minHeight: 4,
                  backgroundColor: isDarkMode
                      ? AppColors.white.withOpacity(0.08)
                      : AppColors.grey200,
                  valueColor: AlwaysStoppedAnimation<Color>(statusColor),
                ),
              ),
              if (canWrite && !isExpanded && !estSoldee) ...[
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerRight,
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      gradient: LinearGradient(
                        colors: [
                          const Color(0xFF7B1FA2),
                          const Color(0xFF7B1FA2).withOpacity(0.85),
                        ],
                      ),
                    ),
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: () => _showPaymentDialog(cotisation),
                        child: const Padding(
                          padding:
                              EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.payment,
                                size: 14,
                                color: Colors.white,
                              ),
                              SizedBox(width: 6),
                              Text(
                                'Payer',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
              if (isExpanded) ...[
                const SizedBox(height: 12),
                Divider(
                  height: 1,
                  color: AppColors.getBorderColor(isDarkMode),
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Déjà payé',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppColors.getTextColor(isDarkMode,
                                type: TextType.secondary),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          cotisation.montantPayeFormate,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: AppColors.success,
                          ),
                        ),
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          'Reste à payer',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppColors.getTextColor(isDarkMode,
                                type: TextType.secondary),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          cotisation.resteFormate,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: cotisation.resteAPayer > 0
                                ? AppColors.error
                                : AppColors.success,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                if (canWrite && !estSoldee) ...[
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () => _showPaymentDialog(cotisation),
                      icon: const Icon(Icons.payment, size: 16),
                      label: const Text('Effectuer un paiement'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF7B1FA2),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPaiementsTab() {
    final isDarkMode = _themeService.isDarkMode;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          _buildAdherentPaiementsList(isDarkMode),
        ],
      ),
    );
  }

  Widget _buildAdherentPaiementsList(bool isDarkMode) {
    return Consumer(
      builder: (context, ref, child) {
        final paiementsAsync = ref.watch(paiementProvider);

        return paiementsAsync.when(
          loading: () => Center(
            child: CircularProgressIndicator(
              color: AppColors.primary,
            ),
          ),
          error: (error, stack) => Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.error_outline,
                  size: 64,
                  color: AppColors.error,
                ),
                const SizedBox(height: 16),
                Text(
                  'Erreur de chargement',
                  style: TextStyle(
                    fontSize: 18,
                    color: AppColors.getTextColor(isDarkMode),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  error.toString(),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.getTextColor(isDarkMode,
                        type: TextType.secondary),
                  ),
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () => ref.refresh(paiementProvider),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Réessayer'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: AppColors.white,
                  ),
                ),
              ],
            ),
          ),
          data: (paiements) {
            // Filtrer les paiements pour cet adhérent uniquement
            final adherentPaiements = paiements
                .where((p) => p.adherentId == widget.adherent.id)
                .toList()
              ..sort((a, b) => b.datePaiement.compareTo(a.datePaiement));

            if (adherentPaiements.isEmpty) {
              return Center(
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.payment_outlined,
                        size: 64,
                        color: AppColors.getTextColor(isDarkMode,
                            type: TextType.tertiary),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Aucun paiement trouvé',
                        style: TextStyle(
                          fontSize: 18,
                          color: AppColors.getTextColor(isDarkMode),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Cet adhérent n\'a pas encore effectué de paiement',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: AppColors.getTextColor(isDarkMode,
                              type: TextType.secondary),
                        ),
                      ),
                      const SizedBox(height: 16),
                      // Ajouter un bouton pour forcer le rechargement
                      ElevatedButton.icon(
                        onPressed: () {
                          ref.refresh(paiementProvider);
                        },
                        icon: const Icon(Icons.refresh),
                        label: const Text('Actualiser'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: AppColors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }

            return Column(
              children: [
                // Résumé compact des paiements
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.getSurfaceColor(isDarkMode),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: AppColors.getBorderColor(isDarkMode),
                      width: 0.5,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.info_outline,
                        color: AppColors.info,
                        size: 14,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          '${adherentPaiements.length} paiement(s)',
                          style: TextStyle(
                            color: AppColors.getTextColor(isDarkMode),
                            fontWeight: FontWeight.w500,
                            fontSize: 11,
                          ),
                        ),
                      ),
                      GestureDetector(
                        onTap: () => ref.refresh(paiementProvider),
                        child: Icon(
                          Icons.refresh,
                          color: AppColors.primary,
                          size: 14,
                        ),
                      ),
                    ],
                  ),
                ),
                // Afficher les paiements
                ...adherentPaiements.map((paiement) {
                  return _buildPaiementCard(paiement, isDarkMode);
                }).toList(),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildPaiementCard(Paiement paiement, bool isDarkMode) {
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      decoration: BoxDecoration(
        color: AppColors.getSurfaceColor(isDarkMode),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: AppColors.getBorderColor(isDarkMode),
          width: 0.5,
        ),
        boxShadow: AppDimensions.getBottomSheetShadow(context),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Row(
              children: [
                // Avatar compact
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: AppColors.success.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: AppColors.success.withOpacity(0.2),
                      width: 0.5,
                    ),
                  ),
                  child: Icon(
                    Icons.payment,
                    color: AppColors.success.withOpacity(0.7),
                    size: 16,
                  ),
                ),
                const SizedBox(width: 8),

                // Informations principales
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Première ligne: Année et montant
                      Row(
                        children: [
                          Text(
                            '${paiement.annee}',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                              color: AppColors.getTextColor(isDarkMode),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 4, vertical: 1),
                            decoration: BoxDecoration(
                              color: AppColors.success.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              paiement.montantFormate,
                              style: TextStyle(
                                color: AppColors.success,
                                fontWeight: FontWeight.w600,
                                fontSize: 10,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      // Deuxième ligne: Date et méthode
                      Row(
                        children: [
                          Icon(
                            Icons.calendar_today_outlined,
                            size: 10,
                            color: AppColors.getTextColor(isDarkMode,
                                type: TextType.tertiary),
                          ),
                          const SizedBox(width: 3),
                          Text(
                            DateFormat('dd MMM yyyy')
                                .format(paiement.datePaiement),
                            style: TextStyle(
                              color: AppColors.getTextColor(isDarkMode,
                                  type: TextType.secondary),
                              fontSize: 10,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Icon(
                            Icons.credit_card_outlined,
                            size: 10,
                            color: AppColors.getTextColor(isDarkMode,
                                type: TextType.tertiary),
                          ),
                          const SizedBox(width: 3),
                          Expanded(
                            child: Text(
                              paiement.methodeFormate,
                              style: TextStyle(
                                color: AppColors.getTextColor(isDarkMode,
                                    type: TextType.secondary),
                                fontSize: 10,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // Notes compactes si présentes
                if (paiement.notes != null && paiement.notes!.isNotEmpty) ...[
                  Container(
                    width: 20,
                    height: 20,
                    decoration: BoxDecoration(
                      color: AppColors.info.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.note_outlined,
                      size: 12,
                      color: AppColors.info.withOpacity(0.7),
                    ),
                  ),
                ] else ...[
                  const SizedBox(width: 20),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHistoriqueTab() {
    final isDarkMode = _themeService.isDarkMode;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          _buildHistoriqueItems(isDarkMode),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(
      String title, IconData icon, Color color, bool isDarkMode) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.getSurfaceColor(isDarkMode),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: AppColors.getBorderColor(isDarkMode),
        ),
        boxShadow: AppDimensions.getBottomSheetShadow(context),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.toSurface(),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              icon,
              color: color,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Text(
            title,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: AppColors.getTextColor(isDarkMode),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHistoriqueItems(bool isDarkMode) {
    // Simuler des données d'audit trail pour l'utilisateur connecté
    final auditTrailItems = [
      {
        'timestamp': DateTime.now().subtract(Duration(hours: 2)),
        'action': 'create',
        'entity': 'Adhérent',
        'description': 'Création de l\'adhérent KOFFI YAO',
        'details': 'Nouvel adhérent ajouté avec succès',
        'icon': Icons.person_add,
        'color': AppColors.success,
      },
      {
        'timestamp': DateTime.now().subtract(Duration(hours: 5)),
        'action': 'update',
        'entity': 'Cotisation',
        'description': 'Modification de la cotisation 2024',
        'details': 'Montant annuel mis à jour: 50 000 FCFA',
        'icon': Icons.edit,
        'color': AppColors.info,
      },
      {
        'timestamp': DateTime.now().subtract(Duration(days: 1)),
        'action': 'payment',
        'entity': 'Paiement',
        'description': 'Enregistrement d\'un paiement',
        'details': 'Paiement de 25 000 FCFA reçu',
        'icon': Icons.payment,
        'color': AppColors.success,
      },
      {
        'timestamp': DateTime.now().subtract(Duration(days: 2)),
        'action': 'delete',
        'entity': 'Paiement',
        'description': 'Suppression d\'un paiement erroné',
        'details': 'Paiement de 10 000 FCFA supprimé',
        'icon': Icons.delete,
        'color': AppColors.error,
      },
      {
        'timestamp': DateTime.now().subtract(Duration(days: 3)),
        'action': 'create',
        'entity': 'Cotisation',
        'description': 'Création d\'une nouvelle cotisation',
        'details': 'Cotisation 2024 créée pour l\'adhérent',
        'icon': Icons.receipt_long,
        'color': AppColors.primary,
      },
    ];

    return Column(
      children: auditTrailItems.asMap().entries.map((entry) {
        final index = entry.key;
        final item = entry.value;
        final timestamp = item['timestamp'] as DateTime;
        final action = item['action'] as String;
        final entity = item['entity'] as String;
        final description = item['description'] as String;
        final details = item['details'] as String;
        final icon = item['icon'] as IconData;
        final color = item['color'] as Color;

        // Formatter le timestamp
        final now = DateTime.now();
        final difference = now.difference(timestamp);
        String timeAgo;

        if (difference.inMinutes < 1) {
          timeAgo = 'À l\'instant';
        } else if (difference.inMinutes < 60) {
          timeAgo = 'Il y a ${difference.inMinutes} min';
        } else if (difference.inHours < 24) {
          timeAgo = 'Il y a ${difference.inHours}h';
        } else if (difference.inDays < 7) {
          timeAgo = 'Il y a ${difference.inDays}j';
        } else {
          timeAgo = DateFormat('dd MMM yyyy', 'fr').format(timestamp);
        }

        return Container(
          margin: const EdgeInsets.only(bottom: 16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Ligne de connexion
              Column(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: color.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: color.withOpacity(0.3),
                        width: 2,
                      ),
                    ),
                    child: Icon(
                      icon,
                      color: color,
                      size: 20,
                    ),
                  ),
                  if (index < auditTrailItems.length - 1)
                    Container(
                      width: 2,
                      height: 60,
                      color:
                          AppColors.getBorderColor(isDarkMode).withOpacity(0.3),
                    ),
                ],
              ),
              const SizedBox(width: 16),
              // Carte d'activité
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.getSurfaceColor(isDarkMode),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: color.withOpacity(0.2),
                      width: 1,
                    ),
                    boxShadow: AppDimensions.getBottomSheetShadow(context),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // En-tête avec action et entité
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: color.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              _getActionLabel(action),
                              style: TextStyle(
                                color: color,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: AppColors.getBorderColor(isDarkMode)
                                  .withOpacity(0.1),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              entity,
                              style: TextStyle(
                                color: AppColors.getTextColor(isDarkMode,
                                    type: TextType.secondary),
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          const Spacer(),
                          Text(
                            timeAgo,
                            style: TextStyle(
                              color: AppColors.getTextColor(isDarkMode,
                                  type: TextType.tertiary),
                              fontSize: 10,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      // Description
                      Text(
                        description,
                        style: TextStyle(
                          color: AppColors.getTextColor(isDarkMode),
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      // Détails
                      Text(
                        details,
                        style: TextStyle(
                          color: AppColors.getTextColor(isDarkMode,
                              type: TextType.secondary),
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 8),
                      // Timestamp complet
                      Text(
                        DateFormat('dd MMM yyyy à HH:mm', 'fr')
                            .format(timestamp),
                        style: TextStyle(
                          color: AppColors.getTextColor(isDarkMode,
                              type: TextType.tertiary),
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  String _getActionLabel(String action) {
    switch (action) {
      case 'create':
        return 'Création';
      case 'update':
        return 'Modification';
      case 'delete':
        return 'Suppression';
      case 'payment':
        return 'Paiement';
      default:
        return action;
    }
  }

  Widget _buildSliverAppBar(bool isDarkMode) {
    final adherent = widget.adherent;
    final initiales =
        '${adherent.nom.isNotEmpty ? adherent.nom[0] : ''}${adherent.prenom.isNotEmpty ? adherent.prenom[0] : ''}'
            .toUpperCase();

    return CustomSliverAppBar(
      // Nom, statut et téléphone dans la barre elle-même (titleWidget) :
      // toujours visible, y compris une fois la barre réduite — plus de
      // bloc séparé plus bas qui laissait un grand vide bleu au-dessus.
      title: '',
      titleWidget: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: Colors.white.withOpacity(0.2),
            child: Text(
              initiales,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 13,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  adherent.nomComplet,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 3),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: (adherent.estActif
                                ? AppColors.success
                                : AppColors.error)
                            .withOpacity(0.9),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        adherent.estActif ? 'Actif' : 'Inactif',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (adherent.telephone.trim().isNotEmpty) ...[
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          adherent.telephone,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white.withOpacity(0.85),
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
      isSliver: true,
      expandedHeight: 220,
      floating: false,
      pinned: true,
      surfaceTintColor: Colors.transparent,
      useDynamicBackground: true,
      // Même dégradé que useDynamicBackground, avec les statistiques de
      // l'adhérent en bas de la zone étendue : continuité visuelle totale
      // de l'AppBar jusqu'au bas de cette zone colorée, sans coupure entre
      // barre et contenu.
      flexibleSpace: FlexibleSpaceBar(
        background: Container(
          decoration: BoxDecoration(gradient: AppColors.primaryGradient),
          child: SafeArea(
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: _buildSummaryCards(isDarkMode),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildProfileHeader(bool isDarkMode) {
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      decoration: BoxDecoration(
        gradient: AppColors.primaryGradient,
        borderRadius: BorderRadius.circular(20),
        boxShadow: AppDimensions.getBottomSheetShadow(context),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.white, width: 3),
                  boxShadow: AppDimensions.getBottomSheetShadow(context),
                ),
                child: CircleAvatar(
                  backgroundColor: AppColors.white,
                  child: widget.adherent.photoUrl.isNotEmpty
                      ? ClipOval(
                          child: Image.network(
                            widget.adherent.photoUrl,
                            width: 80,
                            height: 80,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) {
                              return _buildDefaultAvatar();
                            },
                          ),
                        )
                      : _buildDefaultAvatar(),
                ),
              ),
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.adherent.nomComplet,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: AppColors.white,
                      ),
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      widget.adherent.email,
                      style: TextStyle(
                        fontSize: 14,
                        color: AppColors.white.withOpacity(0.7),
                        fontWeight: FontWeight.w500,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        _buildStatusBadge(
                          widget.adherent.estActif ? '✓ Actif' : '✗ Inactif',
                          widget.adherent.estActif
                              ? AppColors.success
                              : AppColors.error,
                        ),
                        const SizedBox(width: 8),
                        _buildStatusBadge(
                          'Membre',
                          AppColors.secondary,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDefaultAvatar() {
    return Icon(
      Icons.person,
      size: 40,
      color: AppColors.primary,
    );
  }

  Widget _buildStatusBadge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.white.withOpacity(0.9),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.white.withOpacity(0.5)),
        boxShadow: AppDimensions.getBottomSheetShadow(context),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }

  Widget _buildSummaryCards(bool isDarkMode) {
    return Consumer(
      builder: (context, ref, child) {
        // Récupérer les vraies données de l'adhérent
        final cotisationsAsync = ref.watch(cotisationProvider);
        final paiementsAsync = ref.watch(paiementProvider);

        return cotisationsAsync.when(
          loading: () => const SizedBox(
            height: 136,
            child: Center(
              child: CircularProgressIndicator(color: Colors.white),
            ),
          ),
          error: (_, __) => const SizedBox(
            height: 136,
            child: Center(
              child: Text(
                'Erreur de chargement',
                style: TextStyle(color: Colors.white),
              ),
            ),
          ),
          data: (cotisations) {
            // Calculer les vraies statistiques
            final adherentCotisations = cotisations
                .where((c) => c.adherentId == widget.adherent.id)
                .toList();
            final totalCotisations = adherentCotisations.fold<int>(
                0, (sum, c) => sum + c.montantAnnuel);
            final totalPaye = adherentCotisations.fold<int>(
                0, (sum, c) => sum + c.montantPaye);

            // Calculer les totaux de l'association
            final totalCotisationsAssociation =
                cotisations.fold<int>(0, (sum, c) => sum + c.montantAnnuel);
            final totalPayeAssociation =
                cotisations.fold<int>(0, (sum, c) => sum + c.montantPaye);

            // Calculer le bénéfice estimé de l'association (paiements - dépenses estimées)
            // Pour l'exemple, on considère que 70% des cotisations sont des bénéfices nets
            final beneficeEstime = (totalPayeAssociation * 0.7).round();

            // Calculer les 3 métriques
            final tauxParticipation = totalCotisations > 0
                ? (totalPaye / totalCotisations * 100)
                : 0.0;

            final contributionBenefice =
                beneficeEstime > 0 ? (totalPaye / beneficeEstime * 100) : 0.0;

            final partBudgetTotal = totalCotisationsAssociation > 0
                ? (totalCotisations / totalCotisationsAssociation * 100)
                : 0.0;

            // Calculer le dernier paiement (non utilisé actuellement)
            // DateTime? dernierPaiement;
            // if (paiementsAsync.hasValue) {
            //   final adherentPaiements = paiementsAsync.value!
            //       .where((p) => p.adherentId == widget.adherent.id)
            //       .toList();
            //   if (adherentPaiements.isNotEmpty) {
            //     dernierPaiement = adherentPaiements
            //         .map((p) => p.datePaiement)
            //         .reduce((a, b) => a.isAfter(b) ? a : b);
            //   }
            // }

            final cards = [
              _buildSummaryCard(
                title: 'Cotisations Total',
                value:
                    '${NumberFormat.currency(locale: 'fr_FR', symbol: '').format(totalCotisations)} FCFA',
                subtitle: '${adherentCotisations.length} cotisation(s)',
                progress: totalCotisations > 0
                    ? (totalPaye / totalCotisations).clamp(0.0, 1.0)
                    : 0.0,
                color: AppColors.success,
                icon: Icons.receipt_long_rounded,
                onGradient: true,
              ),
              _buildSummaryCard(
                title: 'Taux Participation',
                value: '${tauxParticipation.toStringAsFixed(1)}%',
                subtitle: totalCotisations > 0
                    ? '${NumberFormat.currency(locale: 'fr_FR', symbol: '').format(totalPaye)} FCFA réglés'
                    : 'Aucune cotisation',
                progress: (tauxParticipation / 100).clamp(0.0, 1.0),
                color: tauxParticipation >= 100
                    ? AppColors.success
                    : tauxParticipation >= 50
                        ? AppColors.warning
                        : AppColors.error,
                icon: Icons.donut_large_rounded,
                onGradient: true,
              ),
              _buildSummaryCard(
                title: 'Contribution Bénéfice',
                value: '${contributionBenefice.toStringAsFixed(1)}%',
                subtitle: 'Sur bénéfice association',
                progress: (contributionBenefice / 20).clamp(0.0, 1.0),
                color: contributionBenefice >= 10
                    ? AppColors.success
                    : contributionBenefice >= 5
                        ? AppColors.warning
                        : AppColors.secondary,
                icon: Icons.trending_up_rounded,
                onGradient: true,
              ),
              _buildSummaryCard(
                title: 'Part Budget Total',
                value: '${partBudgetTotal.toStringAsFixed(1)}%',
                subtitle: 'Budget global assos.',
                progress: (partBudgetTotal / 20).clamp(0.0, 1.0),
                color: partBudgetTotal >= 5
                    ? AppColors.primary
                    : partBudgetTotal >= 2
                        ? AppColors.warning
                        : AppColors.secondary,
                icon: Icons.pie_chart_outline_rounded,
                onGradient: true,
              ),
            ];

            return SizedBox(
              height: 136,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                itemCount: cards.length,
                separatorBuilder: (_, __) => const SizedBox(width: 10),
                itemBuilder: (context, index) => SizedBox(
                  width: 168,
                  child: cards[index],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildSummaryCard({
    required String title,
    required String value,
    required String subtitle,
    required double progress,
    required Color color,
    required IconData icon,
    bool onGradient = false,
  }) {
    final isDarkMode = _themeService.isDarkMode;
    final cardBg = onGradient
        ? Colors.white.withOpacity(0.14)
        : AppColors.getSurfaceColor(isDarkMode);
    final borderColor = onGradient
        ? Colors.white.withOpacity(0.28)
        : (isDarkMode ? AppColors.white.withOpacity(0.08) : AppColors.grey200);
    final primaryTextColor =
        onGradient ? Colors.white : AppColors.getTextColor(isDarkMode);
    final secondaryTextColor = onGradient
        ? Colors.white
        : AppColors.getTextColor(isDarkMode, type: TextType.secondary);
    final tertiaryTextColor = onGradient
        ? Colors.white
        : AppColors.getTextColor(isDarkMode, type: TextType.tertiary);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: borderColor,
          width: 1.0,
        ),
        boxShadow: onGradient
            ? null
            : [
                BoxShadow(
                  color: Colors.black.withOpacity(isDarkMode ? 0.3 : 0.03),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: color.withOpacity(onGradient ? 0.25 : 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon,
                    color: onGradient ? Colors.white : color, size: 18),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: color.withOpacity(onGradient ? 0.22 : 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${(progress * 100).toInt()}%',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: onGradient ? Colors.white : color,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            value,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: primaryTextColor,
              letterSpacing: -0.2,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text(
            title,
            style: TextStyle(
              fontSize: 11,
              color: secondaryTextColor,
              fontWeight: FontWeight.w600,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 4,
              backgroundColor: color.withOpacity(onGradient ? 0.25 : 0.12),
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: TextStyle(
              fontSize: 9.5,
              color: tertiaryTextColor,
              fontWeight: FontWeight.w500,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildInformationsSection(BuildContext context) {
    final isDarkMode = _themeService.isDarkMode;

    return Container(
      margin: const EdgeInsets.all(0),
      decoration: BoxDecoration(
        color: AppColors.getSurfaceColor(isDarkMode),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: AppColors.getBorderColor(isDarkMode),
        ),
        boxShadow: AppDimensions.getBottomSheetShadow(context),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Section Header
          Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.primary.toSurface(),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    Icons.person_outline,
                    color: AppColors.primary,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  'Informations Personnelles',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: AppColors.getTextColor(isDarkMode),
                  ),
                ),
              ],
            ),
          ),

          // Information Fields
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              children: [
                _buildInfoRow(
                    'Téléphone', widget.adherent.telephone, isDarkMode),
                const SizedBox(height: 16),
                _buildInfoRow('Email', widget.adherent.email, isDarkMode),
                const SizedBox(height: 16),
                _buildInfoRow('Adresse', widget.adherent.adresse, isDarkMode),
                const SizedBox(height: 16),
                _buildInfoRow(
                  'Date d\'adhésion',
                  DateFormat('dd MMMM yyyy')
                      .format(widget.adherent.dateAdhesion),
                  isDarkMode,
                ),
                const SizedBox(height: 20),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(String label, String value, bool isDarkMode) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 100,
          child: Text(
            label,
            style: TextStyle(
              fontWeight: FontWeight.w500,
              color:
                  AppColors.getTextColor(isDarkMode, type: TextType.secondary),
            ),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Text(
            value.isNotEmpty ? value : 'Non renseigné',
            style: TextStyle(
              color: value.isNotEmpty
                  ? AppColors.getTextColor(isDarkMode)
                  : AppColors.getTextColor(isDarkMode, type: TextType.tertiary),
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPaiementsSection(BuildContext context) {
    final isDarkMode = _themeService.isDarkMode;

    return Container(
      margin: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.getSurfaceColor(isDarkMode),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: AppColors.getBorderColor(isDarkMode),
        ),
        boxShadow: AppDimensions.getBottomSheetShadow(context),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Section Header
          Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.warning.toSurface(),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.account_balance_wallet,
                    color: AppColors.warning,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  'Paiements',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: AppColors.getTextColor(isDarkMode),
                  ),
                ),
              ],
            ),
          ),

          // Content
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              children: [
                _buildPaiementItem('15 Janvier 2024', '50 000 FCFA',
                    'Cotisation 2024', AppColors.success, isDarkMode),
                const SizedBox(height: 12),
                _buildPaiementItem('20 Décembre 2023', '50 000 FCFA',
                    'Cotisation 2023', AppColors.success, isDarkMode),
                const SizedBox(height: 12),
                _buildPaiementItem('18 Novembre 2022', '45 000 FCFA',
                    'Cotisation 2022', AppColors.success, isDarkMode),
                const SizedBox(height: 20),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPaiementItem(String date, String amount, String description,
      Color color, bool isDarkMode) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color:
            isDarkMode ? AppColors.white.withOpacity(0.05) : AppColors.grey50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppColors.getBorderColor(isDarkMode).withOpacity(0.5),
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.toSurface(),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              Icons.payment,
              color: color,
              size: 16,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  description,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: AppColors.getTextColor(isDarkMode),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  date,
                  style: TextStyle(
                    color: AppColors.getTextColor(isDarkMode,
                        type: TextType.secondary),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          Text(
            amount,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class AdherentFormScreen extends ConsumerStatefulWidget {
  final Adherent? adherent;

  const AdherentFormScreen({Key? key, this.adherent}) : super(key: key);

  @override
  ConsumerState<AdherentFormScreen> createState() => _AdherentFormScreenState();
}

class _AdherentFormScreenState extends ConsumerState<AdherentFormScreen>
    with TickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _nomController = TextEditingController();
  final _prenomController = TextEditingController();
  final _telephoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _adresseController = TextEditingController();
  final _contributionController = TextEditingController();
  final _dateAdhesionController = TextEditingController();
  DateTime? _dateAdhesion;
  bool _isLoading = false;

  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;
  final ThemeService _themeService = ThemeService();
  final Map<String, bool> _fieldFocused = {
    'nom': false,
    'prenom': false,
    'telephone': false,
    'email': false,
    'adresse': false,
    'contribution': false,
  };

  @override
  void initState() {
    super.initState();

    _animationController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );

    _fadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeInOut,
    ));

    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.3),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeOutCubic,
    ));

    _animationController.forward();

    if (widget.adherent != null) {
      _nomController.text = widget.adherent!.nom;
      _prenomController.text = widget.adherent!.prenom;
      _telephoneController.text = widget.adherent!.telephone;
      _emailController.text = widget.adherent!.email;
      _adresseController.text = widget.adherent!.adresse;
      _contributionController.text =
          widget.adherent!.montantAnnuelContribution.toString();
      _dateAdhesion = widget.adherent!.dateAdhesion;
    } else {
      _dateAdhesion = DateTime.now();
      _contributionController.text = '12000';
    }
    _dateAdhesionController.text =
        DateFormat('dd/MM/yyyy').format(_dateAdhesion!);
  }

  @override
  void dispose() {
    _nomController.dispose();
    _prenomController.dispose();
    _telephoneController.dispose();
    _emailController.dispose();
    _adresseController.dispose();
    _contributionController.dispose();
    _dateAdhesionController.dispose();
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
            CustomTextInput(
              controller: _nomController,
              label: 'Nom',
              hint: 'Entrez le nom',
              icon: Icons.person,
              required: true,
              keyboardType: TextInputType.name,
              validator: (value) =>
                  value?.isEmpty == true ? 'Champ obligatoire' : null,
            ),
            const SizedBox(height: 16),
            CustomTextInput(
              controller: _prenomController,
              label: 'Prénom',
              hint: 'Entrez le prénom',
              icon: Icons.person_outline,
              required: true,
              keyboardType: TextInputType.name,
              validator: (value) =>
                  value?.isEmpty == true ? 'Champ obligatoire' : null,
            ),
            const SizedBox(height: 16),
            CustomTextInput(
              controller: _telephoneController,
              label: 'Téléphone',
              hint: 'Entrez le numéro',
              icon: Icons.phone,
              required: true,
              keyboardType: TextInputType.phone,
              validator: (value) {
                if (value?.isEmpty == true) return 'Champ obligatoire';
                if (value!.length < 8) return 'Numéro invalide';
                return null;
              },
            ),
            const SizedBox(height: 16),
            CustomTextInput(
              controller: _emailController,
              label: 'Email',
              hint: 'Entrez l\'email',
              icon: Icons.email,
              required: false,
              keyboardType: TextInputType.emailAddress,
              validator: (value) {
                if (value != null && value.isNotEmpty) {
                  final emailRegex =
                      RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$');
                  if (!emailRegex.hasMatch(value)) return 'Email invalide';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            CustomTextInput(
              controller: _adresseController,
              label: 'Adresse',
              hint: 'Entrez l\'adresse',
              icon: Icons.location_on,
              required: false,
              maxLines: 2,
            ),
            const SizedBox(height: 16),
            CustomTextInput(
              controller: _contributionController,
              label: 'Contribution annuelle (FCFA)',
              hint: 'Entrez le montant',
              icon: Icons.money,
              required: true,
              keyboardType: TextInputType.number,
              validator: (value) {
                if (value?.isEmpty == true) return 'Champ obligatoire';
                final montant = int.tryParse(value!);
                if (montant == null) return 'Montant invalide';
                if (montant < 1000)
                  return 'Le montant minimum est de 1000 FCFA';
                return null;
              },
            ),
            const SizedBox(height: 16),
            CustomDateInput(
              controller: _dateAdhesionController,
              label: 'Date d\'adhésion',
              hint: 'Sélectionnez une date',
              icon: Icons.calendar_today,
              required: true,
              readOnly: true,
              onTap: _selectDate,
            ),
          ],
        ),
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
              text: 'Enregistrer',
              onPressed: _saveAdherent,
              color: AppColors.primary,
              isLoading: _isLoading,
            ),
          ),
        ],
      ),
    );
  }

  void _saveAdherent() {
    if (_formKey.currentState?.validate() == true) {
      setState(() {
        _isLoading = true;
      });

      // Simuler un délai pour montrer l'animation de chargement
      Future.delayed(const Duration(milliseconds: 500), () {
        final adherent = Adherent(
          id: widget.adherent?.id,
          nom: _nomController.text.trim(),
          prenom: _prenomController.text.trim(),
          telephone: _telephoneController.text.trim(),
          email: _emailController.text.trim(),
          adresse: _adresseController.text.trim(),
          dateAdhesion: _dateAdhesion ?? DateTime.now(),
          montantAnnuelContribution: int.parse(_contributionController.text),
          estActif: widget.adherent?.estActif ?? true,
        );

        if (widget.adherent == null) {
          ref.read(adherentProvider.notifier).addAdherent(adherent);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Row(
                children: [
                  Icon(Icons.check_circle, color: Colors.white),
                  SizedBox(width: 12),
                  Text('Adhérent ajouté avec succès!'),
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
          ref.read(adherentProvider.notifier).updateAdherent(adherent);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Row(
                children: [
                  Icon(Icons.check_circle, color: Colors.white),
                  SizedBox(width: 12),
                  Text('Adhérent modifié avec succès!'),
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
      });
    }
  }

  Future<void> _selectDate() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _dateAdhesion ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(Duration(days: 365)),
    );
    if (picked != null && picked != _dateAdhesion && mounted) {
      setState(() {
        _dateAdhesion = picked;
        _dateAdhesionController.text = DateFormat('dd/MM/yyyy').format(picked);
      });
    }
  }
}
