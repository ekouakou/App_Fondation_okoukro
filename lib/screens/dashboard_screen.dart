import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, TargetPlatform;
import '../config/app_dimensions.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart' as provider;
import 'package:url_launcher/url_launcher.dart';
import '../models/adherent.dart';
import '../models/cotisation.dart';
import '../models/paiement.dart';
import '../models/benefice.dart';
import '../providers/adherent_provider.dart';
import '../providers/cotisation_provider.dart';
import '../providers/paiement_provider.dart';
import '../providers/benefice_provider.dart';
import '../providers/search_provider.dart';
import '../services/auth_service.dart';
import '../services/theme_service.dart';
import '../config/app_colors.dart';
import '../utils/constants.dart';
import '../widgets/loading_widget.dart';
import '../widgets/rounded_content_scaffold.dart';
import '../widgets/empty_state_widget.dart';
import '../widgets/custom_tab_bar.dart';
import '../widgets/bottom_sheets/reusable_bottom_sheet.dart';
import '../widgets/components/year_selector_pill.dart';
import 'cotisations_screen.dart';

class DashboardScreen extends ConsumerStatefulWidget {
  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  int anneeSelectionnee = DateTime.now().year;
  late TabController _tabController;
  final ThemeService _themeService = ThemeService();

  // File d'envoi groupé de relances (WhatsApp ou SMS, voir section FAB plus bas).
  List<Map<String, dynamic>> _fileEnvoiRappel = [];
  int _indexEnvoiRappel = 0;
  bool _attenteRetourRappel = false;
  String _canalEnvoiRappel = 'whatsapp';
  Timer? _timerAvanceRappel;
  ValueNotifier<_EtatEnvoiRappel>? _etatEnvoiRappel;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timerAvanceRappel?.cancel();
    _tabController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.resumed) {
      _avancerFileEnvoiRappel();
    }
  }

  @override
  Widget build(BuildContext context) {
    final adherentsAsync = ref.watch(adherentProvider);
    final cotisationsAsync = ref.watch(cotisationProvider);
    final paiementsAsync = ref.watch(paiementProvider);
    final beneficesAsync = ref.watch(beneficeProvider);
    final isDarkMode = _themeService.isDarkMode;
    final canWrite = provider.Provider.of<AuthService>(context).canWrite;

    return RoundedContentScaffold(
      contentColor:
          isDarkMode ? const Color(0xFF0F1115) : const Color(0xFFF5F6FA),
      body: RefreshIndicator(
        onRefresh: _rafraichirDonnees,
        child: adherentsAsync.when(
          loading: () => LoadingWidget(),
          error: (error, stack) => _buildErrorState(error),
          data: (adherents) => cotisationsAsync.when(
            loading: () => LoadingWidget(),
            error: (error, stack) => _buildErrorState(error),
            data: (cotisations) => paiementsAsync.when(
              loading: () => LoadingWidget(),
              error: (error, stack) => _buildErrorState(error),
              data: (paiements) => beneficesAsync.when(
                loading: () => LoadingWidget(),
                error: (error, stack) => _buildErrorState(error),
                data: (benefices) =>
                    _buildBody(adherents, cotisations, paiements, benefices),
              ),
            ),
          ),
        ),
      ),
      floatingActionButton: canWrite
          ? _buildWhatsAppFAB(
              adherentsAsync.value ?? [],
              cotisationsAsync.value ?? [],
              paiementsAsync.value ?? [],
            )
          : null,
    );
  }

  Widget _buildErrorState(Object error) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: AppColors.error.withOpacity(0.08),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.wifi_off_rounded,
                  size: 40, color: AppColors.error),
            ),
            SizedBox(height: 16),
            Text(
              'Une erreur est survenue',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
            SizedBox(height: 6),
            Text(
              '$error',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
            ),
            SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: _rafraichirDonnees,
              icon: Icon(Icons.refresh_rounded, size: 18),
              label: Text('Réessayer'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                padding: EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(
    List<Adherent> adherents,
    List<Cotisation> cotisations,
    List<Paiement> paiements,
    List<Benefice> benefices,
  ) {
    final isDarkMode = _themeService.isDarkMode;

    return CustomScrollView(
      physics: AlwaysScrollableScrollPhysics(),
      slivers: [
        SliverToBoxAdapter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(),
              _buildHeroCard(adherents.cast<Adherent>(),
                  cotisations.cast<Cotisation>(), paiements.cast<Paiement>()),
              SizedBox(height: 20),
              _buildMiniStatsRow(adherents.cast<Adherent>(),
                  cotisations.cast<Cotisation>(), paiements.cast<Paiement>()),
              SizedBox(height: 24),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Text(
                  'Suivi',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: AppColors.getTextColor(isDarkMode),
                  ),
                ),
              ),
              SizedBox(height: 10),
              _buildSegmentedTabs(),
              SizedBox(height: 12),
              _buildTabContent(adherents.cast<Adherent>(),
                  cotisations.cast<Cotisation>(), paiements.cast<Paiement>()),
              SizedBox(height: 100),
            ],
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------
  // HEADER
  // ---------------------------------------------------------------------
  Widget _buildHeader() {
    final isDarkMode = _themeService.isDarkMode;
    final now = DateTime.now();
    final hour = now.hour;
    final greeting = hour < 12
        ? 'Bonjour 👋'
        : hour < 18
            ? 'Bon après-midi 👋'
            : 'Bonsoir 👋';

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                greeting,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: AppColors.getTextColor(isDarkMode,
                      type: TextType.secondary),
                ),
              ),
              SizedBox(height: 2),
              Text(
                'Fondation Okoukro',
                style: TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.bold,
                  color: AppColors.getTextColor(isDarkMode),
                  letterSpacing: -0.3,
                ),
              ),
            ],
          ),
          YearSelectorPill(
            selectedYear: anneeSelectionnee,
            onPrevious: () => setState(() => anneeSelectionnee--),
            onNext: () => setState(() => anneeSelectionnee++),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------
  // HERO CARD (vue d'ensemble)
  // ---------------------------------------------------------------------
  Widget _buildHeroCard(List<Adherent> adherents, List<Cotisation> cotisations,
      List<Paiement> paiements) {
    final cotisationsAnnee =
        cotisations.where((c) => c.annee == anneeSelectionnee).toList();
    final paiementsAnnee =
        paiements.where((p) => p.annee == anneeSelectionnee).toList();

    final totalCotisations =
        cotisationsAnnee.fold<int>(0, (sum, c) => sum + c.montantAnnuel);
    final totalPayements =
        paiementsAnnee.fold<int>(0, (sum, p) => sum + p.montantVerse);
    final tauxRecouvrement =
        totalCotisations > 0 ? (totalPayements / totalCotisations * 100) : 0.0;
    final formatCurrency = NumberFormat.currency(
        locale: 'fr_FR', symbol: 'FCFA', decimalDigits: 0);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(24),
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: () => _showMontantCollecteDetail(
              context, adherents, cotisations, paiements),
          child: Container(
            padding: EdgeInsets.all(20),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  AppColors.primary,
                  AppColors.primary.withOpacity(0.75)
                ],
              ),
              boxShadow: [
                BoxShadow(
                  color: AppColors.primary.withOpacity(0.28),
                  blurRadius: 20,
                  offset: Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Montant collecté',
                      style: TextStyle(
                          color: Colors.white.withOpacity(0.85),
                          fontSize: 13,
                          fontWeight: FontWeight.w500),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding:
                              EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.18),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.trending_up_rounded,
                                  size: 13, color: Colors.white),
                              SizedBox(width: 4),
                              Text(
                                '${tauxRecouvrement.toStringAsFixed(0)}%',
                                style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(width: 6),
                        Icon(Icons.chevron_right_rounded,
                            size: 18, color: Colors.white.withOpacity(0.85)),
                      ],
                    ),
                  ],
                ),
                SizedBox(height: 6),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    formatCurrency.format(totalPayements),
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 30,
                      fontWeight: FontWeight.bold,
                      letterSpacing: -0.5,
                    ),
                  ),
                ),
                SizedBox(height: 16),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: (tauxRecouvrement / 100).clamp(0, 1),
                    minHeight: 8,
                    backgroundColor: Colors.white.withOpacity(0.22),
                    valueColor: AlwaysStoppedAnimation(Colors.white),
                  ),
                ),
                SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: _buildHeroStat(
                        'Objectif',
                        formatCurrency.format(totalCotisations),
                        Icons.flag_rounded,
                      ),
                    ),
                    Container(
                        width: 1,
                        height: 30,
                        color: Colors.white.withOpacity(0.2)),
                    Expanded(
                      child: _buildHeroStat(
                        'Adhérents actifs',
                        '${adherents.where((a) => a.estActif == true).length}',
                        Icons.groups_rounded,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showMontantCollecteDetail(
    BuildContext context,
    List<Adherent> adherents,
    List<Cotisation> cotisations,
    List<Paiement> paiements,
  ) {
    final isDarkMode = _themeService.isDarkMode;
    final formatCurrency = NumberFormat.currency(
        locale: 'fr_FR', symbol: 'FCFA', decimalDigits: 0);

    final cotisationsAnnee =
        cotisations.where((c) => c.annee == anneeSelectionnee).toList();
    final paiementsAnnee =
        paiements.where((p) => p.annee == anneeSelectionnee).toList();
    final adherentsActifs = adherents.where((a) => a.estActif == true).toList();

    final totalCotisations =
        cotisationsAnnee.fold<int>(0, (sum, c) => sum + c.montantAnnuel);
    final totalPayements =
        paiementsAnnee.fold<int>(0, (sum, p) => sum + p.montantVerse);
    final resteACollecter =
        (totalCotisations - totalPayements).clamp(0, totalCotisations);
    final tauxRecouvrement =
        totalCotisations > 0 ? (totalPayements / totalCotisations * 100) : 0.0;

    // Adhérents à jour vs en retard
    int adherentsAJour = 0;
    for (var adherent in adherentsActifs) {
      final cAnnee =
          cotisationsAnnee.where((c) => c.adherentId == adherent.id).toList();
      if (cAnnee.isNotEmpty) {
        final paye = paiementsAnnee
            .where((p) => p.adherentId == adherent.id)
            .fold<int>(0, (s, p) => s + p.montantVerse);
        if (paye >= cAnnee.first.montantAnnuel) adherentsAJour++;
      }
    }

    final montantMoyenParPaiement = paiementsAnnee.isNotEmpty
        ? (totalPayements / paiementsAnnee.length).round()
        : 0;

    Paiement? dernierPaiement;
    for (var p in paiementsAnnee) {
      if (dernierPaiement == null ||
          p.datePaiement.isAfter(dernierPaiement.datePaiement)) {
        dernierPaiement = p;
      }
    }

    ReusableBottomSheet.show(
      context: context,
      title: 'Détails du recouvrement',
      subtitle: 'Année $anneeSelectionnee',
      icon: Icons.bar_chart_rounded,
      iconColor: AppColors.primary,
      iconBackgroundColor: AppColors.primary.withOpacity(0.1),
      initialChildSize: 0.55,
      minChildSize: 0.4,
      maxChildSize: 0.85,
      wrapWithScrollView: true,
      content: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 8.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildActivityDetailRow(isDarkMode, 'Montant collecté',
                formatCurrency.format(totalPayements), Icons.payments_rounded,
                isBold: true),
            const SizedBox(height: 16),
            _buildActivityDetailRow(isDarkMode, 'Objectif annuel',
                formatCurrency.format(totalCotisations), Icons.flag_rounded),
            const SizedBox(height: 16),
            _buildActivityDetailRow(
                isDarkMode,
                'Reste à collecter',
                formatCurrency.format(resteACollecter),
                Icons.hourglass_bottom_rounded),
            const SizedBox(height: 16),
            _buildActivityDetailRow(
                isDarkMode,
                'Taux de recouvrement',
                '${tauxRecouvrement.toStringAsFixed(1)}%',
                Icons.trending_up_rounded),
            const Divider(height: 32),
            _buildActivityDetailRow(
                isDarkMode,
                'Adhérents à jour',
                '$adherentsAJour / ${adherentsActifs.length}',
                Icons.verified_rounded),
            const SizedBox(height: 16),
            _buildActivityDetailRow(isDarkMode, 'Paiements enregistrés',
                '${paiementsAnnee.length}', Icons.receipt_long_rounded),
            const SizedBox(height: 16),
            _buildActivityDetailRow(
                isDarkMode,
                'Montant moyen / paiement',
                formatCurrency.format(montantMoyenParPaiement),
                Icons.calculate_rounded),
            if (dernierPaiement != null) ...[
              const SizedBox(height: 16),
              _buildActivityDetailRow(
                isDarkMode,
                'Dernier paiement',
                '${formatCurrency.format(dernierPaiement.montantVerse)} · ${DateFormat('dd MMM yyyy', 'fr').format(dernierPaiement.datePaiement)}',
                Icons.access_time_rounded,
              ),
            ],
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildHeroStat(String label, String value, IconData icon) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Row(
        children: [
          Icon(icon, size: 15, color: Colors.white.withOpacity(0.85)),
          SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                      color: Colors.white.withOpacity(0.75), fontSize: 10.5),
                ),
                Text(
                  value,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------
  // MINI STATS ROW
  // ---------------------------------------------------------------------
  Widget _buildMiniStatsRow(List<Adherent> adherents,
      List<Cotisation> cotisations, List<Paiement> paiements) {
    final adherentsRetard =
        _getAdherentsRetard(adherents, cotisations, paiements);
    final nombreAdherents = adherents.where((a) => a.estActif == true).length;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          Expanded(
            child: _buildMiniStatCard(
              icon: Icons.person_add_alt_1_rounded,
              iconColor: Color(0xFF3B82F6),
              label: 'Adhérents',
              value: '$nombreAdherents',
              onTap: () =>
                  _showAdherentsDetail(adherents, cotisations, paiements),
            ),
          ),
          SizedBox(width: 10),
          Expanded(
            child: _buildMiniStatCard(
              icon: Icons.error_outline_rounded,
              iconColor: AppColors.error,
              label: 'En retard',
              value: '${adherentsRetard.length}',
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMiniStatCard({
    required IconData icon,
    required Color iconColor,
    required String label,
    required String value,
    VoidCallback? onTap,
  }) {
    final isDarkMode = _themeService.isDarkMode;
    return Container(
      decoration: BoxDecoration(
        color: AppColors.getSurfaceColor(isDarkMode),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.getBorderColor(isDarkMode)),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  padding: EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: iconColor.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, size: 18, color: iconColor),
                ),
                SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        value,
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                          color: AppColors.getTextColor(isDarkMode),
                        ),
                      ),
                      Text(
                        label,
                        style: TextStyle(
                          fontSize: 11,
                          color: AppColors.getTextColor(isDarkMode,
                              type: TextType.secondary),
                        ),
                      ),
                    ],
                  ),
                ),
                if (onTap != null)
                  Icon(Icons.chevron_right_rounded,
                      size: 18, color: Colors.grey.shade400),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showAdherentsDetail(List<Adherent> adherents,
      List<Cotisation> cotisations, List<Paiement> paiements) {
    final isDarkMode = _themeService.isDarkMode;
    final actifs = adherents.where((a) => a.estActif == true).length;
    final inactifs = adherents.length - actifs;
    final tauxActivite =
        adherents.isNotEmpty ? (actifs / adherents.length * 100) : 0.0;
    final enRetard =
        _getAdherentsRetard(adherents, cotisations, paiements).length;
    final aJour = actifs - enRetard;

    ReusableBottomSheet.show(
      context: context,
      title: 'Adhérents',
      subtitle: 'Répartition détaillée pour $anneeSelectionnee',
      icon: Icons.groups_rounded,
      iconColor: Color(0xFF3B82F6),
      iconBackgroundColor: Color(0xFF3B82F6).withOpacity(0.1),
      initialChildSize: 0.5,
      minChildSize: 0.35,
      maxChildSize: 0.75,
      wrapWithScrollView: true,
      content: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 8.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildActivityDetailRow(isDarkMode, 'Total adhérents',
                '${adherents.length}', Icons.people_alt_rounded),
            const SizedBox(height: 16),
            _buildActivityDetailRow(isDarkMode, 'Actifs', '$actifs',
                Icons.check_circle_outline_rounded,
                isBold: true),
            const SizedBox(height: 16),
            _buildActivityDetailRow(isDarkMode, 'Inactifs', '$inactifs',
                Icons.remove_circle_outline_rounded),
            const SizedBox(height: 16),
            Divider(color: AppColors.getBorderColor(isDarkMode)),
            const SizedBox(height: 4),
            _buildActivityDetailRow(isDarkMode, 'À jour de cotisation',
                '$aJour', Icons.verified_rounded),
            const SizedBox(height: 16),
            _buildActivityDetailRow(isDarkMode, 'En retard', '$enRetard',
                Icons.warning_amber_rounded),
            const SizedBox(height: 16),
            _buildActivityDetailRow(isDarkMode, "Taux d'activité",
                '${tauxActivite.toStringAsFixed(1)}%', Icons.pie_chart_rounded,
                isBold: true),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------
  // SEGMENTED TABS + CONTENT
  // ---------------------------------------------------------------------
  Widget _buildSegmentedTabs() {
    final isDarkMode = _themeService.isDarkMode;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        padding: EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: AppColors.getSurfaceColor(isDarkMode),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.getBorderColor(isDarkMode)),
        ),
        child: CustomTabBar(
          height: 40,
          controller: _tabController,
          tabs: [
            TabItem(title: 'Activités', icon: Icons.history_rounded),
            TabItem(title: 'Retards', icon: Icons.warning_amber_rounded),
            TabItem(title: 'Soldés', icon: Icons.savings_outlined),
            TabItem(
                title: 'Paiement partiel',
                icon: Icons.pending_actions_outlined),
          ],
        ),
      ),
    );
  }

  Widget _buildTabContent(List<Adherent> adherents,
      List<Cotisation> cotisations, List<Paiement> paiements) {
    return AnimatedBuilder(
      animation: _tabController,
      builder: (context, _) {
        switch (_tabController.index) {
          case 0:
            return _buildActivitiesTab(adherents, cotisations, paiements);
          case 1:
            return _buildRetardTab(adherents, cotisations, paiements);
          case 2:
            return _buildSoldeTab(adherents, cotisations, paiements);
          default:
            return _buildPaiementPartielTab(adherents, cotisations, paiements);
        }
      },
    );
  }

  void _showActivityDetail(BuildContext context, Map<String, dynamic> activity,
      List<Adherent> adherents) {
    final isDarkMode = _themeService.isDarkMode;
    final adherentId = activity['adherentId'];
    final adherent = adherents
        .cast<Adherent?>()
        .firstWhere((a) => a?.id == adherentId, orElse: () => null);
    final adherentName = adherent != null
        ? '${adherent.nom} ${adherent.prenom}'
        : 'Adhérent inconnu';

    ReusableBottomSheet.show(
      context: context,
      title: activity['title'],
      subtitle: 'Détails de l\'activité',
      icon: activity['icon'],
      iconColor: activity['color'],
      iconBackgroundColor: activity['color'].withOpacity(0.1),
      initialChildSize: 0.4,
      minChildSize: 0.3,
      maxChildSize: 0.6,
      wrapWithScrollView: true,
      content: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 8.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildActivityDetailRow(isDarkMode, 'Adhérent', adherentName,
                Icons.person_outline_rounded),
            const SizedBox(height: 16),
            _buildActivityDetailRow(isDarkMode, 'Montant',
                activity['description'], Icons.payments_outlined,
                isBold: true),
            const SizedBox(height: 16),
            _buildActivityDetailRow(
                isDarkMode,
                'Date',
                DateFormat('dd MMMM yyyy à HH:mm', 'fr')
                    .format(activity['date']),
                Icons.calendar_today_rounded),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildActivityDetailRow(
      bool isDarkMode, String label, String value, IconData icon,
      {bool isBold = false}) {
    return Row(
      children: [
        Container(
          padding: EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: AppColors.primary.withOpacity(0.08),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 18, color: AppColors.primary),
        ),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(
                color: AppColors.getTextColor(isDarkMode,
                    type: TextType.secondary),
                fontSize: 12,
              ),
            ),
            Text(
              value,
              style: TextStyle(
                color: AppColors.getTextColor(isDarkMode),
                fontSize: 16,
                fontWeight: isBold ? FontWeight.bold : FontWeight.w500,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildActivitiesTab(List<Adherent> adherents,
      List<Cotisation> cotisations, List<Paiement> paiements) {
    final isDarkMode = _themeService.isDarkMode;
    final activities = <Map<String, dynamic>>[];

    for (var paiement in paiements.take(10)) {
      activities.add({
        'type': 'paiement',
        'adherentId': paiement.adherentId,
        'title': 'Paiement reçu',
        'description': NumberFormat.currency(locale: 'fr_FR', symbol: '')
            .format(paiement.montantVerse),
        'date': paiement.datePaiement,
        'icon': Icons.arrow_downward_rounded,
        'color': AppColors.success,
      });
    }

    for (var cotisation in cotisations.take(5)) {
      activities.add({
        'type': 'cotisation',
        'adherentId': cotisation.adherentId,
        'title': 'Nouvelle cotisation',
        'description': NumberFormat.currency(locale: 'fr_FR', symbol: '')
            .format(cotisation.montantAnnuel),
        'date': cotisation.dateModification,
        'icon': Icons.account_balance_rounded,
        'color': AppColors.primary,
      });
    }

    activities.sort((a, b) => b['date'].compareTo(a['date']));

    final query = ref.watch(dashboardSearchQueryProvider).trim().toLowerCase();
    if (query.isNotEmpty) {
      activities.retainWhere((activity) {
        final adherent = adherents.cast<Adherent?>().firstWhere(
            (a) => a?.id == activity['adherentId'],
            orElse: () => null);
        return adherent != null && _correspondARecherche(adherent, query);
      });
    }

    if (activities.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: EmptyStateWidget(
          icon: query.isNotEmpty
              ? Icons.search_off_rounded
              : Icons.history_rounded,
          title: query.isNotEmpty ? 'Aucun résultat' : 'Aucune activité',
          subtitle: query.isNotEmpty
              ? 'Aucun adhérent ne correspond à "$query"'
              : 'Aucune activité récente à afficher',
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        children: activities.map((activity) {
          return Container(
            margin: EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(
              color: AppColors.getSurfaceColor(isDarkMode),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.getBorderColor(isDarkMode)),
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => _showActivityDetail(context, activity, adherents),
                child: Padding(
                  padding: EdgeInsets.all(12),
                  child: Row(
                    children: [
                      Container(
                        padding: EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: activity['color'].withOpacity(0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(activity['icon'],
                            color: activity['color'], size: 18),
                      ),
                      SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              activity['title'],
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 14,
                                color: AppColors.getTextColor(isDarkMode),
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            SizedBox(height: 2),
                            Text(
                              DateFormat('dd MMM, HH:mm', 'fr')
                                  .format(activity['date']),
                              style: TextStyle(
                                color: AppColors.getTextColor(isDarkMode,
                                    type: TextType.tertiary),
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        activity['description'],
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13.5,
                          color: activity['color'],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildRetardTab(List<Adherent> adherents, List<Cotisation> cotisations,
      List<Paiement> paiements) {
    return _buildAdherentsStatutTab(
      _getAdherentsRetard(adherents, cotisations, paiements),
      accentColor: AppColors.error,
      iconVide: Icons.check_circle_outline_rounded,
      titreVide: 'Aucun retard',
      sousTitreVide: 'Tous les adhérents sont à jour',
    );
  }

  Widget _buildSoldeTab(List<Adherent> adherents, List<Cotisation> cotisations,
      List<Paiement> paiements) {
    return _buildAdherentsStatutTab(
      _getAdherentsSoldes(adherents, cotisations, paiements),
      accentColor: AppColors.success,
      iconVide: Icons.savings_outlined,
      titreVide: 'Aucun adhérent soldé',
      sousTitreVide:
          'Aucune cotisation entièrement payée pour $anneeSelectionnee',
    );
  }

  Widget _buildPaiementPartielTab(List<Adherent> adherents,
      List<Cotisation> cotisations, List<Paiement> paiements) {
    return _buildAdherentsStatutTab(
      _getAdherentsPaiementPartiel(adherents, cotisations, paiements),
      accentColor: AppColors.warning,
      iconVide: Icons.pending_actions_outlined,
      titreVide: 'Aucun paiement partiel',
      sousTitreVide:
          'Aucun adhérent en paiement partiel pour $anneeSelectionnee',
    );
  }

  /// Avatar de l'adhérent : même style que la liste des adhérents (cercle
  /// clair teinté, photo si disponible sinon icône personne).
  Widget _buildAvatarAdherent(Adherent adherent, Color accentColor) {
    return Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        color: accentColor.withOpacity(0.08),
        shape: BoxShape.circle,
        border: Border.all(color: accentColor.withOpacity(0.2), width: 1),
      ),
      child: adherent.photoUrl.isNotEmpty
          ? ClipRRect(
              borderRadius: BorderRadius.circular(21),
              child: Image.network(
                adherent.photoUrl,
                width: 42,
                height: 42,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => Icon(
                  Icons.person,
                  color: accentColor.withOpacity(0.6),
                  size: 20,
                ),
              ),
            )
          : Icon(Icons.person, color: accentColor.withOpacity(0.6), size: 20),
    );
  }

  /// Liste d'adhérents (en retard, soldés ou en paiement partiel selon
  /// l'appelant), avec carte dépliable au clic affichant les actions.
  Widget _buildAdherentsStatutTab(
    List<Map<String, dynamic>> items, {
    required Color accentColor,
    required IconData iconVide,
    required String titreVide,
    required String sousTitreVide,
  }) {
    final isDarkMode = _themeService.isDarkMode;
    final canWrite = provider.Provider.of<AuthService>(context).canWrite;
    final query = ref.watch(dashboardSearchQueryProvider).trim().toLowerCase();
    final itemsFiltres = query.isEmpty
        ? items
        : items
            .where((item) =>
                _correspondARecherche(item['adherent'] as Adherent, query))
            .toList();

    if (itemsFiltres.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: EmptyStateWidget(
          icon: query.isNotEmpty ? Icons.search_off_rounded : iconVide,
          title: query.isNotEmpty ? 'Aucun résultat' : titreVide,
          subtitle: query.isNotEmpty
              ? 'Aucun adhérent ne correspond à "$query"'
              : sousTitreVide,
        ),
      );
    }

    return StatefulBuilder(
      builder: (context, setStateLocal) {
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            children: itemsFiltres.map((item) {
              final adherent = item['adherent'] as Adherent;
              final pourcentagePaye =
                  (item['totalPaye'] / item['montantTotal'] * 100);
              final isExpanded = item['_expanded'] == true;
              final aucunPaiement = (item['totalPaye'] as int) <= 0;

              return AnimatedContainer(
                duration: Duration(milliseconds: 250),
                margin: EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  color: AppColors.getSurfaceColor(isDarkMode),
                  border:
                      Border.all(color: AppColors.getBorderColor(isDarkMode)),
                ),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: () => setStateLocal(() {
                      final nouvelEtat = !isExpanded;
                      for (var autre in itemsFiltres) {
                        autre['_expanded'] = false;
                      }
                      item['_expanded'] = nouvelEtat;
                    }),
                    child: Padding(
                      padding: EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              _buildAvatarAdherent(adherent, accentColor),
                              SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${adherent.nom} ${adherent.prenom}',
                                      style: TextStyle(
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w700,
                                        color:
                                            AppColors.getTextColor(isDarkMode),
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    SizedBox(height: 3),
                                    Text(
                                      '${pourcentagePaye.toStringAsFixed(0)}% payé · $anneeSelectionnee',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: AppColors.getTextColor(
                                            isDarkMode,
                                            type: TextType.secondary),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              AnimatedRotation(
                                turns: isExpanded ? 0.5 : 0,
                                duration: Duration(milliseconds: 250),
                                child: Icon(Icons.keyboard_arrow_down_rounded,
                                    color: Colors.grey.shade500),
                              ),
                            ],
                          ),
                          if (!aucunPaiement) ...[
                            SizedBox(height: 12),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(5),
                              child: LinearProgressIndicator(
                                value: (pourcentagePaye / 100).clamp(0, 1),
                                minHeight: 6,
                                backgroundColor: isDarkMode
                                    ? Colors.white12
                                    : Colors.grey.shade200,
                                valueColor: AlwaysStoppedAnimation(
                                  pourcentagePaye >= 50
                                      ? AppColors.success
                                      : pourcentagePaye >= 25
                                          ? AppColors.warning
                                          : AppColors.error,
                                ),
                              ),
                            ),
                          ],
                          if (isExpanded) ...[
                            SizedBox(height: 14),
                            Row(
                              children: [
                                Expanded(
                                    child: _buildRetardAmount(
                                        'Total',
                                        item['montantTotal'],
                                        AppColors.getTextColor(isDarkMode))),
                                Expanded(
                                    child: _buildRetardAmount('Payé',
                                        item['totalPaye'], AppColors.success)),
                                Expanded(
                                    child: _buildRetardAmount('Reste',
                                        item['montantDu'], AppColors.error)),
                              ],
                            ),
                            SizedBox(height: 14),
                            Divider(
                                height: 1,
                                color: AppColors.getBorderColor(isDarkMode)),
                            SizedBox(height: 12),
                            _buildRetardInfoRow(
                              Icons.phone_outlined,
                              adherent.telephone.trim().isEmpty
                                  ? 'Numéro manquant'
                                  : adherent.telephone,
                              isDarkMode,
                            ),
                            SizedBox(height: 8),
                            _buildRetardInfoRow(
                              Icons.history_rounded,
                              _dernierPaiementTexte(
                                  item['paiements'] as List<Paiement>),
                              isDarkMode,
                            ),
                            if (canWrite) ...[
                              SizedBox(height: 14),
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      onPressed:
                                          adherent.telephone.trim().isEmpty
                                              ? null
                                              : () => _appelerAdherent(
                                                  adherent.telephone),
                                      icon: Icon(Icons.call_rounded, size: 13),
                                      label: Text(
                                        'Appeler',
                                        style: TextStyle(fontSize: 11.5),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      style: OutlinedButton.styleFrom(
                                        padding: EdgeInsets.symmetric(
                                            horizontal: 4, vertical: 10),
                                        shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(10)),
                                      ),
                                    ),
                                  ),
                                  SizedBox(width: 6),
                                  Expanded(
                                    child: ElevatedButton.icon(
                                      onPressed: adherent.telephone
                                              .trim()
                                              .isEmpty
                                          ? null
                                          : () {
                                              final message =
                                                  _genererMessageWhatsApp(
                                                      adherent,
                                                      item['montantTotal']
                                                          as int,
                                                      item['totalPaye'] as int,
                                                      item['montantDu'] as int);
                                              _envoyerMessageWhatsApp(
                                                  adherent.telephone, message);
                                            },
                                      icon: Icon(Icons.chat_rounded, size: 13),
                                      label: Text(
                                        'WhatsApp',
                                        style: TextStyle(fontSize: 11.5),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: Color(0xFF25D366),
                                        foregroundColor: Colors.white,
                                        padding: EdgeInsets.symmetric(
                                            horizontal: 4, vertical: 10),
                                        shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(10)),
                                      ),
                                    ),
                                  ),
                                  SizedBox(width: 6),
                                  Expanded(
                                    child: ElevatedButton.icon(
                                      onPressed: adherent.telephone
                                              .trim()
                                              .isEmpty
                                          ? null
                                          : () {
                                              final message =
                                                  _genererMessageRappelSMS(
                                                      adherent,
                                                      item['montantTotal']
                                                          as int,
                                                      item['totalPaye'] as int,
                                                      item['montantDu'] as int);
                                              _envoyerMessageSMS(
                                                  adherent.telephone, message);
                                            },
                                      icon: Icon(Icons.sms_rounded, size: 13),
                                      label: Text(
                                        'SMS',
                                        style: TextStyle(fontSize: 11.5),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: AppColors.primary,
                                        foregroundColor: Colors.white,
                                        padding: EdgeInsets.symmetric(
                                            horizontal: 4, vertical: 10),
                                        shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(10)),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              if ((item['montantDu'] as int) > 0) ...[
                                SizedBox(height: 10),
                                SizedBox(
                                  width: double.infinity,
                                  child: ElevatedButton.icon(
                                    onPressed: () {
                                      final cotisation =
                                          item['cotisation'] as Cotisation;
                                      showDialog(
                                        context: context,
                                        builder: (_) => PaymentDialog(
                                          cotisation: cotisation,
                                          adherent: adherent,
                                        ),
                                      ).then((_) {
                                        ref
                                            .read(cotisationProvider.notifier)
                                            .loadCotisations();
                                        ref
                                            .read(paiementProvider.notifier)
                                            .loadPaiements();
                                      });
                                    },
                                    icon:
                                        Icon(Icons.payments_rounded, size: 16),
                                    label: Text('Procéder au paiement'),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: AppColors.primary,
                                      foregroundColor: Colors.white,
                                      padding:
                                          EdgeInsets.symmetric(vertical: 11),
                                      shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(10)),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        );
      },
    );
  }

  Widget _buildRetardAmount(String label, int amount, Color color) {
    final formatCurrency = NumberFormat.currency(locale: 'fr_FR', symbol: '');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: TextStyle(fontSize: 10.5, color: Colors.grey.shade500)),
        SizedBox(height: 2),
        Text(
          formatCurrency.format(amount),
          style: TextStyle(
              fontSize: 12.5, fontWeight: FontWeight.bold, color: color),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }

  Widget _buildRetardInfoRow(IconData icon, String texte, bool isDarkMode) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 15, color: Colors.grey.shade500),
        SizedBox(width: 8),
        Expanded(
          child: Text(
            texte,
            style: TextStyle(
              fontSize: 12.5,
              color:
                  AppColors.getTextColor(isDarkMode, type: TextType.secondary),
            ),
          ),
        ),
      ],
    );
  }

  String _dernierPaiementTexte(List<Paiement> paiements) {
    if (paiements.isEmpty) {
      return 'Aucun paiement enregistré pour $anneeSelectionnee';
    }

    var dernier = paiements.first;
    for (var p in paiements) {
      if (p.datePaiement.isAfter(dernier.datePaiement)) dernier = p;
    }

    final formatCurrency = NumberFormat.currency(
      locale: 'fr_FR',
      symbol: 'FCFA',
      decimalDigits: 0,
    );

    return 'Dernier paiement : ${formatCurrency.format(dernier.montantVerse)} '
        '· ${DateFormat('dd MMM yyyy', 'fr').format(dernier.datePaiement)} '
        '(${dernier.methodeFormate})';
  }

  Future<void> _appelerAdherent(String telephone) async {
    final numero = telephone.trim();
    if (numero.isEmpty) return;

    final uri = Uri(scheme: 'tel', path: numero);
    bool lance = false;
    try {
      lance = await launchUrl(uri);
    } catch (_) {
      lance = false;
    }

    if (!mounted) return;

    if (!lance) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Impossible de lancer l\'appel vers $numero.'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  // ---------------------------------------------------------------------
  // FAB
  // ---------------------------------------------------------------------
  Widget _buildWhatsAppFAB(List<Adherent> adherents,
      List<Cotisation> cotisations, List<Paiement> paiements) {
    if (_tabController.index != 1) return SizedBox.shrink();

    final adherentsRetard =
        _getAdherentsRetard(adherents, cotisations, paiements);
    if (adherentsRetard.isEmpty) return SizedBox.shrink();

    return FloatingActionButton.extended(
      heroTag: 'dashboard_whatsapp_fab',
      onPressed: () => _envoyerMessagesRappel(adherentsRetard),
      backgroundColor: Color(0xFF25D366),
      foregroundColor: Colors.white,
      elevation: 3,
      icon: Icon(Icons.campaign_rounded, size: 20),
      label: Text(
        'Relancer (${adherentsRetard.length})',
        style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    );
  }

  /// Adhérents actifs ayant une cotisation pour l'année sélectionnée et dont
  /// le couple (montant payé, montant dû) correspond au prédicat donné.
  /// Partagé par les onglets Retards / Soldés / Paiement partiel.
  List<Map<String, dynamic>> _getAdherentsParStatut(
    List<Adherent> adherents,
    List<Cotisation> cotisations,
    List<Paiement> paiements,
    bool Function(int totalPaye, int montantDu) correspond,
  ) {
    final resultat = <Map<String, dynamic>>[];

    for (var adherent in adherents.where((a) => a.estActif == true)) {
      final cotisationsAnnee = cotisations
          .where(
            (c) => c.adherentId == adherent.id && c.annee == anneeSelectionnee,
          )
          .toList();

      if (cotisationsAnnee.isNotEmpty) {
        final cotisationAnnee = cotisationsAnnee.first;
        final paiementAnnee = paiements
            .where(
              (p) =>
                  p.adherentId == adherent.id && p.annee == anneeSelectionnee,
            )
            .toList();

        final totalPaye =
            paiementAnnee.fold<int>(0, (sum, p) => sum + p.montantVerse);
        final montantDu = cotisationAnnee.montantAnnuel;

        if (correspond(totalPaye, montantDu)) {
          resultat.add({
            'adherent': adherent,
            'cotisation': cotisationAnnee,
            'montantDu': montantDu > totalPaye ? montantDu - totalPaye : 0,
            'totalPaye': totalPaye,
            'montantTotal': montantDu,
            'paiements': paiementAnnee,
          });
        }
      }
    }

    return resultat;
  }

  List<Map<String, dynamic>> _getAdherentsRetard(List<Adherent> adherents,
      List<Cotisation> cotisations, List<Paiement> paiements) {
    return _getAdherentsParStatut(adherents, cotisations, paiements,
        (totalPaye, montantDu) => totalPaye < montantDu);
  }

  List<Map<String, dynamic>> _getAdherentsSoldes(List<Adherent> adherents,
      List<Cotisation> cotisations, List<Paiement> paiements) {
    return _getAdherentsParStatut(adherents, cotisations, paiements,
        (totalPaye, montantDu) => montantDu > 0 && totalPaye >= montantDu);
  }

  List<Map<String, dynamic>> _getAdherentsPaiementPartiel(
      List<Adherent> adherents,
      List<Cotisation> cotisations,
      List<Paiement> paiements) {
    return _getAdherentsParStatut(adherents, cotisations, paiements,
        (totalPaye, montantDu) => totalPaye > 0 && totalPaye < montantDu);
  }

  /// Vérifie si un adhérent correspond à une recherche (nom, prénom ou
  /// téléphone), utilisé par les onglets du tableau de bord.
  bool _correspondARecherche(Adherent adherent, String query) {
    if (query.isEmpty) return true;
    final nom = adherent.nom.toLowerCase();
    final prenom = adherent.prenom.toLowerCase();
    return '$nom $prenom'.contains(query) ||
        '$prenom $nom'.contains(query) ||
        adherent.telephone.toLowerCase().contains(query);
  }

  void _envoyerMessagesRappel(List<Map<String, dynamic>> adherentsRetard) {
    final isDarkMode = _themeService.isDarkMode;
    final valides = adherentsRetard
        .where((item) =>
            (item['adherent'] as Adherent).telephone.trim().isNotEmpty)
        .length;
    final ignores = adherentsRetard.length - valides;

    ReusableBottomSheet.show(
      context: context,
      title: 'Relancer les adhérents en retard',
      subtitle: '$valides adhérent(s) seront contactés',
      icon: Icons.campaign_rounded,
      iconColor: AppColors.primary,
      iconBackgroundColor: AppColors.primary.withOpacity(0.1),
      initialChildSize: 0.42,
      minChildSize: 0.3,
      maxChildSize: 0.6,
      content: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 8.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Choisissez le canal d\'envoi. Les messages s\'ouvrent automatiquement l\'un après l\'autre : appuyez sur "Envoyer" puis revenez sur l\'application pour passer au contact suivant.',
              style: TextStyle(
                fontSize: 13,
                color: AppColors.getTextColor(isDarkMode,
                    type: TextType.secondary),
              ),
            ),
            if (ignores > 0) ...[
              SizedBox(height: 8),
              Text(
                '$ignores adhérent(s) ignoré(s) (numéro manquant)',
                style: TextStyle(fontSize: 12, color: AppColors.error),
              ),
            ],
            SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: valides == 0
                    ? null
                    : () {
                        Navigator.of(context).pop();
                        _demarrerEnvoiGroupeRappel(adherentsRetard, 'whatsapp');
                      },
                icon: Icon(Icons.chat_rounded, size: 18),
                label: Text('WhatsApp ($valides)'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Color(0xFF25D366),
                  foregroundColor: Colors.white,
                  padding: EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
            SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: valides == 0
                    ? null
                    : () {
                        Navigator.of(context).pop();
                        _demarrerEnvoiGroupeRappel(adherentsRetard, 'sms');
                      },
                icon: Icon(Icons.sms_rounded, size: 18),
                label: Text('SMS ($valides)'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding: EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _demarrerEnvoiGroupeRappel(
      List<Map<String, dynamic>> adherentsRetard, String canal) {
    final file = adherentsRetard
        .where((item) =>
            (item['adherent'] as Adherent).telephone.trim().isNotEmpty)
        .toList();
    final ignores = adherentsRetard.length - file.length;

    if (file.isEmpty) return;

    final premier = file.first['adherent'] as Adherent;

    _timerAvanceRappel?.cancel();
    _canalEnvoiRappel = canal;
    _fileEnvoiRappel = file;
    _indexEnvoiRappel = 0;
    _attenteRetourRappel = false;
    _etatEnvoiRappel = ValueNotifier(_EtatEnvoiRappel(
      canal: canal,
      total: file.length,
      index: 0,
      nomActuel: '${premier.prenom} ${premier.nom}',
      termine: false,
      ignores: ignores,
    ));

    _afficherProgressionEnvoiRappel();
    _envoyerProchainMessageFileRappel();
  }

  void _afficherProgressionEnvoiRappel() {
    final isDarkMode = _themeService.isDarkMode;
    final notifier = _etatEnvoiRappel!;
    final estWhatsApp = _canalEnvoiRappel == 'whatsapp';
    final couleurCanal = estWhatsApp ? Color(0xFF25D366) : AppColors.primary;
    final nomCanal = estWhatsApp ? 'WhatsApp' : 'SMS';

    ReusableBottomSheet.show(
      context: context,
      title: 'Envoi des relances $nomCanal',
      subtitle: 'Un contact à la fois',
      icon: estWhatsApp ? Icons.chat_rounded : Icons.sms_rounded,
      iconColor: couleurCanal,
      iconBackgroundColor: couleurCanal.withOpacity(0.1),
      initialChildSize: 0.42,
      minChildSize: 0.3,
      maxChildSize: 0.65,
      content: ValueListenableBuilder<_EtatEnvoiRappel>(
        valueListenable: notifier,
        builder: (context, etat, _) {
          return Padding(
            padding:
                const EdgeInsets.symmetric(horizontal: 24.0, vertical: 8.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: etat.termine
                  ? [
                      Row(
                        children: [
                          Icon(Icons.check_circle_rounded, color: Colors.green),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Relance terminée (${etat.total} message(s) ouvert(s))',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ),
                      if (etat.ignores > 0) ...[
                        SizedBox(height: 8),
                        Text(
                          '${etat.ignores} adhérent(s) ignoré(s) (numéro manquant)',
                          style:
                              TextStyle(fontSize: 12.5, color: AppColors.error),
                        ),
                      ],
                      SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: () => Navigator.of(context).pop(),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                            padding: EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12)),
                          ),
                          child: Text('Fermer'),
                        ),
                      ),
                    ]
                  : [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Contact ${etat.index + 1} / ${etat.total}',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                          Flexible(
                            child: Text(
                              etat.nomActuel,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.right,
                              style: TextStyle(
                                fontSize: 12.5,
                                color: AppColors.getTextColor(isDarkMode,
                                    type: TextType.secondary),
                              ),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 10),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          value: etat.total == 0 ? 0 : etat.index / etat.total,
                          minHeight: 8,
                          backgroundColor: AppColors.getBorderColor(isDarkMode),
                          color: couleurCanal,
                        ),
                      ),
                      SizedBox(height: 14),
                      Text(
                        etat.compteARebours != null
                            ? 'Contact suivant dans ${etat.compteARebours}s. Vous pouvez arrêter l\'envoi à tout moment.'
                            : '$nomCanal s\'est ouvert avec le message pré-rempli. Appuyez sur "Envoyer" puis revenez ici : le contact suivant s\'ouvrira automatiquement.',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.getTextColor(isDarkMode,
                              type: TextType.secondary),
                        ),
                      ),
                      SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: _arreterEnvoiGroupeRappel,
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.error,
                                side: BorderSide(color: AppColors.error),
                              ),
                              child: Text('Arrêter'),
                            ),
                          ),
                          SizedBox(width: 10),
                          Expanded(
                            child: ElevatedButton(
                              onPressed: etat.compteARebours != null
                                  ? _declencherEnvoiImmediatRappel
                                  : _avancerFileEnvoiRappel,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: couleurCanal,
                                foregroundColor: Colors.white,
                              ),
                              child: Text('Contact suivant'),
                            ),
                          ),
                        ],
                      ),
                    ],
            ),
          );
        },
      ),
    ).whenComplete(() {
      if (!_etatEnvoiRappel!.value.termine) {
        _nettoyerFileEnvoiRappel();
      }
    });
  }

  Future<void> _envoyerProchainMessageFileRappel() async {
    final notifier = _etatEnvoiRappel;
    if (notifier == null) return;

    _timerAvanceRappel?.cancel();

    if (_indexEnvoiRappel >= _fileEnvoiRappel.length) {
      notifier.value = notifier.value
          .copyWith(index: _fileEnvoiRappel.length, termine: true);
      return;
    }

    final item = _fileEnvoiRappel[_indexEnvoiRappel];
    final adherent = item['adherent'] as Adherent;
    final estWhatsApp = _canalEnvoiRappel == 'whatsapp';
    final message = estWhatsApp
        ? _genererMessageWhatsApp(adherent, item['montantTotal'] as int,
            item['totalPaye'] as int, item['montantDu'] as int)
        : _genererMessageRappelSMS(adherent, item['montantTotal'] as int,
            item['totalPaye'] as int, item['montantDu'] as int);

    notifier.value = notifier.value.copyWith(
      index: _indexEnvoiRappel,
      nomActuel: '${adherent.prenom} ${adherent.nom}',
      clearCompteARebours: true,
    );

    _attenteRetourRappel = true;
    final envoye = estWhatsApp
        ? await _envoyerMessageWhatsApp(adherent.telephone, message)
        : await _envoyerMessageSMS(adherent.telephone, message);

    // Si l'application de messagerie n'a pas pu s'ouvrir, l'app n'a jamais
    // quitté le premier plan : il n'y aura pas de retour à détecter, donc on
    // avance seul.
    if (!envoye) {
      _avancerFileEnvoiRappel();
    }
  }

  void _avancerFileEnvoiRappel() {
    if (!_attenteRetourRappel) return;
    _attenteRetourRappel = false;
    _indexEnvoiRappel++;
    _demarrerCompteARebours();
  }

  /// Laisse quelques secondes, avec un compte à rebours visible et annulable
  /// à tout instant, avant d'ouvrir automatiquement le contact suivant.
  /// Sans ce délai, le retour dans l'app depuis WhatsApp/SMS relançait la
  /// messagerie immédiatement, ne laissant aucune fenêtre réelle pour
  /// appuyer sur "Arrêter".
  void _demarrerCompteARebours() {
    _timerAvanceRappel?.cancel();
    final notifier = _etatEnvoiRappel;
    if (notifier == null) return;

    var restant = 2;
    notifier.value = notifier.value.copyWith(compteARebours: restant);

    _timerAvanceRappel = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted || _fileEnvoiRappel.isEmpty) {
        timer.cancel();
        return;
      }
      restant--;
      if (restant <= 0) {
        timer.cancel();
        _envoyerProchainMessageFileRappel();
      } else {
        notifier.value = notifier.value.copyWith(compteARebours: restant);
      }
    });
  }

  void _declencherEnvoiImmediatRappel() {
    _timerAvanceRappel?.cancel();
    _envoyerProchainMessageFileRappel();
  }

  void _nettoyerFileEnvoiRappel() {
    _timerAvanceRappel?.cancel();
    _attenteRetourRappel = false;
    _fileEnvoiRappel = [];
  }

  void _arreterEnvoiGroupeRappel() {
    _nettoyerFileEnvoiRappel();
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  String _genererMessageWhatsApp(
      Adherent adherent, int montantTotal, int totalPaye, int montantDu) {
    final formatCurrency = NumberFormat.currency(
      locale: 'fr_FR',
      symbol: 'FCFA',
      decimalDigits: 0,
    );
    final tauxPaiement = montantTotal > 0
        ? (totalPaye / montantTotal * 100).clamp(0, 100).toDouble()
        : 0.0;

    String ligne(String label, String valeur) =>
        '${label.padRight(14)}: $valeur';

    const separateur = '━━━━━━━━━━━━━━━━━━━━';

    return '''
$separateur
📢 *RAPPEL DE COTISATION*
Fondation Okoukro
$separateur

Bonjour *${adherent.prenom} ${adherent.nom}*,

Voici votre situation de cotisation pour l'année *$anneeSelectionnee* :

```
${ligne('Montant total', formatCurrency.format(montantTotal))}
${ligne('Montant payé', formatCurrency.format(totalPaye))}
${ligne('Reste à payer', formatCurrency.format(montantDu))}
```

📊 *Taux de paiement : ${tauxPaiement.toStringAsFixed(0)}%*
${_barreDeProgression(tauxPaiement)}

$separateur

Merci de régulariser votre situation dans les meilleurs délais.
Pour toute question, n'hésitez pas à nous contacter.

🙏 _Fondation Okoukro - Ensemble pour l'avenir_
    ''';
  }

  /// Barre visuelle (texte) représentant le taux de paiement, ex: [███████░░░░░░░].
  String _barreDeProgression(double pourcentage) {
    const largeur = 14;
    final rempli = (pourcentage / 100 * largeur).round().clamp(0, largeur);
    return '[${'█' * rempli}${'░' * (largeur - rempli)}]';
  }

  /// Formate un numéro de téléphone ivoirien pour wa.me : indicatif 225 +
  /// les 10 chiffres du numéro (le préfixe opérateur 01/05/07 fait partie
  /// du numéro depuis le passage à 10 chiffres et ne doit pas être retiré).
  /// Retourne null si le numéro est vide ou n'a pas la bonne longueur.
  String? _formaterNumeroWhatsApp(String telephone) {
    var chiffres = telephone.replaceAll(RegExp(r'[^\d]'), '');
    if (chiffres.isEmpty) return null;

    if (!chiffres.startsWith('225')) {
      chiffres = '225$chiffres';
    }

    if (chiffres.length != 13) return null;

    return chiffres;
  }

  Future<bool> _envoyerMessageWhatsApp(String telephone, String message) async {
    final numeroWhatsApp = _formaterNumeroWhatsApp(telephone);

    if (numeroWhatsApp == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Numéro de téléphone invalide : "$telephone"'),
          backgroundColor: Colors.red,
          duration: Duration(seconds: 3),
        ),
      );
      return false;
    }

    final encodedMessage = Uri.encodeComponent(message);
    final uri = Uri.parse('https://wa.me/$numeroWhatsApp?text=$encodedMessage');

    bool envoye = false;
    try {
      envoye = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      envoye = false;
    }

    if (!mounted) return envoye;

    if (envoye) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('WhatsApp ouvert pour +$numeroWhatsApp'),
          backgroundColor: Colors.green,
          duration: Duration(seconds: 2),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
              'Impossible d\'ouvrir WhatsApp. Vérifiez que l\'application est installée.'),
          backgroundColor: Colors.red,
          duration: Duration(seconds: 4),
          action: SnackBarAction(
            label: 'Copier message',
            textColor: Colors.white,
            onPressed: () => _copierMessageDansPressePapiers(message),
          ),
        ),
      );
    }

    return envoye;
  }

  /// Message de rappel en texte brut (sans mise en forme WhatsApp) pour SMS.
  String _genererMessageRappelSMS(
      Adherent adherent, int montantTotal, int totalPaye, int montantDu) {
    final formatCurrency = NumberFormat.currency(
      locale: 'fr_FR',
      symbol: 'FCFA',
      decimalDigits: 0,
    );

    return 'Fondation Okoukro - Bonjour ${adherent.prenom} ${adherent.nom}, '
        'votre cotisation $anneeSelectionnee : total ${formatCurrency.format(montantTotal)}, '
        'payé ${formatCurrency.format(totalPaye)}, reste à payer '
        '${formatCurrency.format(montantDu)}. Merci de régulariser votre '
        'situation dans les meilleurs délais.';
  }

  Future<bool> _envoyerMessageSMS(String telephone, String message) async {
    final numero = telephone.trim();

    if (numero.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Numéro de téléphone invalide : "$telephone"'),
          backgroundColor: Colors.red,
          duration: Duration(seconds: 3),
        ),
      );
      return false;
    }

    // Sur iOS, le paramètre "body" du schéma sms: doit être introduit par
    // "&" (et non "?") pour être reconnu par l'app Messages.
    final separateur = defaultTargetPlatform == TargetPlatform.iOS ? '&' : '?';
    final uri = Uri.parse(
        'sms:$numero${separateur}body=${Uri.encodeComponent(message)}');

    bool envoye = false;
    try {
      envoye = await launchUrl(uri);
    } catch (_) {
      envoye = false;
    }

    if (!mounted) return envoye;

    if (envoye) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('SMS ouvert pour $numero'),
          backgroundColor: Colors.green,
          duration: Duration(seconds: 2),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
              'Impossible d\'ouvrir l\'application SMS. Vérifiez le numéro.'),
          backgroundColor: Colors.red,
          duration: Duration(seconds: 4),
          action: SnackBarAction(
            label: 'Copier message',
            textColor: Colors.white,
            onPressed: () => _copierMessageDansPressePapiers(message),
          ),
        ),
      );
    }

    return envoye;
  }

  Future<void> _copierMessageDansPressePapiers(String message) async {
    await Clipboard.setData(ClipboardData(text: message));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Message copié dans le presse-papiers'),
        backgroundColor: Colors.green,
        duration: Duration(seconds: 2),
      ),
    );
  }

  Future<void> _rafraichirDonnees() async {
    // Les 4 chargements sont indépendants : les lancer en parallèle plutôt
    // qu'en série divise par ~4 le temps du pull-to-refresh.
    await Future.wait([
      ref.read(adherentProvider.notifier).loadAdherents(),
      ref.read(cotisationProvider.notifier).loadCotisations(),
      ref.read(paiementProvider.notifier).loadPaiements(),
      ref.read(beneficeProvider.notifier).loadBenefices(),
    ]);
  }
}

/// État de la file d'envoi groupé de relances (WhatsApp ou SMS), affiché
/// dans la feuille de progression (voir _afficherProgressionEnvoiRappel).
class _EtatEnvoiRappel {
  final String canal;
  final int total;
  final int index;
  final String nomActuel;
  final bool termine;
  final int ignores;
  final int? compteARebours;

  const _EtatEnvoiRappel({
    required this.canal,
    required this.total,
    required this.index,
    required this.nomActuel,
    required this.termine,
    required this.ignores,
    this.compteARebours,
  });

  _EtatEnvoiRappel copyWith({
    int? index,
    String? nomActuel,
    bool? termine,
    int? compteARebours,
    bool clearCompteARebours = false,
  }) {
    return _EtatEnvoiRappel(
      canal: canal,
      total: total,
      index: index ?? this.index,
      nomActuel: nomActuel ?? this.nomActuel,
      termine: termine ?? this.termine,
      ignores: ignores,
      compteARebours:
          clearCompteARebours ? null : (compteARebours ?? this.compteARebours),
    );
  }
}
