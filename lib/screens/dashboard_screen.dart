import 'package:flutter/material.dart';
import '../config/app_dimensions.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/adherent.dart';
import '../models/cotisation.dart';
import '../models/paiement.dart';
import '../models/benefice.dart';
import '../providers/adherent_provider.dart';
import '../providers/cotisation_provider.dart';
import '../providers/paiement_provider.dart';
import '../providers/benefice_provider.dart';
import '../services/theme_service.dart';
import '../config/app_colors.dart';
import '../utils/constants.dart';
import '../widgets/loading_widget.dart';
import '../widgets/empty_state_widget.dart';
import '../widgets/custom_tab_bar.dart';
import '../widgets/bottom_sheets/reusable_bottom_sheet.dart';

class DashboardScreen extends ConsumerStatefulWidget {
  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen>
    with SingleTickerProviderStateMixin {
  int anneeSelectionnee = DateTime.now().year;
  late TabController _tabController;
  final ThemeService _themeService = ThemeService();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final adherentsAsync = ref.watch(adherentProvider);
    final cotisationsAsync = ref.watch(cotisationProvider);
    final paiementsAsync = ref.watch(paiementProvider);
    final beneficesAsync = ref.watch(beneficeProvider);
    final isDarkMode = _themeService.isDarkMode;

    return Scaffold(
      backgroundColor: isDarkMode ? const Color(0xFF0F1115) : Colors.white,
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
      floatingActionButton: _buildWhatsAppFAB(
        adherentsAsync.value ?? [],
        cotisationsAsync.value ?? [],
        paiementsAsync.value ?? [],
      ),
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
          _buildYearPill(),
        ],
      ),
    );
  }

  Widget _buildYearPill() {
    final isDarkMode = _themeService.isDarkMode;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.getSurfaceColor(isDarkMode),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.getBorderColor(isDarkMode)),
        boxShadow: AppDimensions.getBottomSheetShadow(context),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildYearArrow(Icons.chevron_left_rounded,
              () => setState(() => anneeSelectionnee--)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Text(
              '$anneeSelectionnee',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppColors.getTextColor(isDarkMode),
              ),
            ),
          ),
          _buildYearArrow(Icons.chevron_right_rounded,
              () => setState(() => anneeSelectionnee++)),
        ],
      ),
    );
  }

  Widget _buildYearArrow(IconData icon, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Icon(icon, size: 18, color: AppColors.primary),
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
          splashColor: Colors.transparent,
          highlightColor: Colors.transparent,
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
        boxShadow: AppDimensions.getBottomSheetShadow(context),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          splashColor: Colors.transparent,
          highlightColor: Colors.transparent,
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
        return _tabController.index == 0
            ? _buildActivitiesTab(adherents, cotisations, paiements)
            : _buildRetardTab(adherents, cotisations, paiements);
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

    if (activities.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: EmptyStateWidget(
          icon: Icons.history_rounded,
          title: 'Aucune activité',
          subtitle: 'Aucune activité récente à afficher',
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
              boxShadow: AppDimensions.getBottomSheetShadow(context),
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                splashColor: Colors.transparent,
                highlightColor: Colors.transparent,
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
    final isDarkMode = _themeService.isDarkMode;
    final adherentsRetard =
        _getAdherentsRetard(adherents, cotisations, paiements);

    if (adherentsRetard.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: EmptyStateWidget(
          icon: Icons.check_circle_outline_rounded,
          title: 'Aucun retard',
          subtitle: 'Tous les adhérents sont à jour',
        ),
      );
    }

    return StatefulBuilder(
      builder: (context, setStateLocal) {
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            children: adherentsRetard.map((item) {
              final adherent = item['adherent'] as Adherent;
              final pourcentagePaye =
                  (item['totalPaye'] / item['montantTotal'] * 100);
              final isExpanded = item['_expanded'] == true;
              final initiales = _getInitiales(adherent);

              return AnimatedContainer(
                duration: Duration(milliseconds: 250),
                margin: EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  color: AppColors.getSurfaceColor(isDarkMode),
                  boxShadow: AppDimensions.getBottomSheetShadow(context),
                ),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(18),
                    splashColor: Colors.transparent,
                    highlightColor: Colors.transparent,
                    onTap: () =>
                        setStateLocal(() => item['_expanded'] = !isExpanded),
                    child: Padding(
                      padding: EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 42,
                                height: 42,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: LinearGradient(
                                    colors: [
                                      AppColors.error,
                                      AppColors.errorDark
                                    ],
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                  ),
                                ),
                                child: Text(
                                  initiales,
                                  style: TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14),
                                ),
                              ),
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

  String _getInitiales(Adherent adherent) {
    final n = adherent.nom.isNotEmpty ? adherent.nom[0] : '';
    final p = adherent.prenom.isNotEmpty ? adherent.prenom[0] : '';
    return ('$n$p').toUpperCase();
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
      onPressed: () => _envoyerMessagesWhatsApp(adherentsRetard),
      backgroundColor: Color(0xFF25D366),
      foregroundColor: Colors.white,
      elevation: 3,
      icon: Icon(Icons.chat_rounded, size: 20),
      label: Text(
        'Relancer (${adherentsRetard.length})',
        style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    );
  }

  List<Map<String, dynamic>> _getAdherentsRetard(List<Adherent> adherents,
      List<Cotisation> cotisations, List<Paiement> paiements) {
    final adherentsRetard = <Map<String, dynamic>>[];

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

        if (totalPaye < montantDu) {
          adherentsRetard.add({
            'adherent': adherent,
            'montantDu': montantDu - totalPaye,
            'totalPaye': totalPaye,
            'montantTotal': montantDu,
          });
        }
      }
    }

    return adherentsRetard;
  }

  Future<void> _envoyerMessagesWhatsApp(
      List<Map<String, dynamic>> adherentsRetard) async {
    for (var item in adherentsRetard) {
      final adherent = item['adherent'] as Adherent;
      final montantTotal = item['montantTotal'] as int;
      final totalPaye = item['totalPaye'] as int;
      final montantDu = item['montantDu'] as int;

      final message =
          _genererMessageWhatsApp(adherent, montantTotal, totalPaye, montantDu);
      await _envoyerMessageWhatsApp(adherent.telephone, message);
      await Future.delayed(Duration(milliseconds: 500));
    }
  }

  String _genererMessageWhatsApp(
      Adherent adherent, int montantTotal, int totalPaye, int montantDu) {
    final formatCurrency =
        NumberFormat.currency(locale: 'fr_FR', symbol: 'FCFA');

    return '''
📢 *Rappel de cotisation - Fondation Okoukro*

Cher(ère) *${adherent.prenom} ${adherent.nom}*,

Voici un récapitulatif de votre situation de cotisation pour l'année *$anneeSelectionnee* :

💰 *Montant total de la cotisation :* ${formatCurrency.format(montantTotal)}
✅ *Montant déjà payé :* ${formatCurrency.format(totalPaye)}
⏳ *Reste à payer :* ${formatCurrency.format(montantDu)}

📊 *Taux de paiement :* ${(totalPaye / montantTotal * 100).toStringAsFixed(1)}%

Nous vous remercions pour votre contribution à notre association. Pour régulariser votre situation, merci de nous contacter.

🙏 *Fondation Okoukro - Ensemble pour l'avenir*
    ''';
  }

  Future<void> _envoyerMessageWhatsApp(String telephone, String message) async {
    try {
      String cleanPhone = telephone.replaceAll(RegExp(r'[^\d+]'), '');

      if (!cleanPhone.startsWith('+')) {
        cleanPhone = '+225$cleanPhone';
      }

      String encodedMessage = Uri.encodeComponent(message);
      final whatsappUrl = 'https://wa.me/$cleanPhone?text=$encodedMessage';

      final uri = Uri.parse(whatsappUrl);
      await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Message WhatsApp envoyé à $cleanPhone'),
          backgroundColor: Colors.green,
          duration: Duration(seconds: 2),
        ),
      );
    } catch (e) {
      bool isEmulator = false;

      if (e.toString().contains('Unable to establish connection') ||
          e.toString().contains('unavailable') ||
          e.toString().contains('ActivityNotFoundError')) {
        isEmulator = true;
      }

      String errorMessage = isEmulator
          ? 'WhatsApp n\'est pas disponible sur l\'émulateur. Sur un appareil réel, le message serait envoyé.'
          : 'Impossible de se connecter à WhatsApp. Vérifiez que l\'application est installée.';

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(errorMessage),
          backgroundColor: isEmulator ? Colors.orange : Colors.red,
          duration: Duration(seconds: isEmulator ? 4 : 3),
          action: isEmulator
              ? SnackBarAction(
                  label: 'Copier message',
                  textColor: Colors.white,
                  onPressed: () => _copierMessageDansPressePapiers(message),
                )
              : SnackBarAction(
                  label: 'OK',
                  textColor: Colors.white,
                  onPressed: () {},
                ),
        ),
      );
    }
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
    await ref.read(adherentProvider.notifier).loadAdherents();
    await ref.read(cotisationProvider.notifier).loadCotisations();
    await ref.read(paiementProvider.notifier).loadPaiements();
    await ref.read(beneficeProvider.notifier).loadBenefices();
  }
}
