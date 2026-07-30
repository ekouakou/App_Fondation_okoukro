import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../models/adherent.dart';
import '../models/cotisation.dart';
import '../models/paiement.dart';
import '../models/benefice.dart';
import '../models/rapport.dart';
import '../providers/adherent_provider.dart';
import '../providers/cotisation_provider.dart';
import '../providers/paiement_provider.dart';
import '../providers/benefice_provider.dart';
import '../providers/rapport_provider.dart';
import '../services/calcul_service.dart';
import '../services/theme_service.dart';
import '../config/app_colors.dart';
import '../config/app_dimensions.dart';
import '../widgets/loading_widget.dart';
import '../widgets/empty_state_widget.dart';
import '../widgets/custom_tab_bar.dart';
import '../widgets/bottom_sheets/reusable_bottom_sheet.dart';
import 'rapport_pdf_viewer_screen.dart';

class RapportsScreen extends ConsumerStatefulWidget {
  @override
  ConsumerState<RapportsScreen> createState() => _RapportsScreenState();
}

class _RapportsScreenState extends ConsumerState<RapportsScreen>
    with SingleTickerProviderStateMixin {
  int anneeSelectionnee = DateTime.now().year;
  late TabController _tabController;
  final ThemeService _themeService = ThemeService();
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  bool _searchExpanded = false;
  String? _adherentFiltre;
  DateTime? _dateDebutFiltre;
  DateTime? _dateFinFiltre;

  // Index des tabs -> type de rapport filtré (null = Tous)
  static const List<TypeRapport?> _tabTypes = [
    null,
    TypeRapport.cotisations,
    TypeRapport.benefices,
    TypeRapport.global,
    TypeRapport.adherent,
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: _tabTypes.length, vsync: this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(rapportProvider.notifier).loadRapports();
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = _themeService.isDarkMode;
    final adherentsAsync = ref.watch(adherentProvider);
    final cotisationsAsync = ref.watch(cotisationProvider);
    final paiementsAsync = ref.watch(paiementProvider);
    final beneficesAsync = ref.watch(beneficeProvider);

    return Scaffold(
      backgroundColor: isDarkMode ? const Color(0xFF0F1115) : Colors.white,
      body: RefreshIndicator(
        onRefresh: _rafraichirDonnees,
        child: adherentsAsync.when(
          loading: () => LoadingWidget(),
          error: (error, stack) => _buildFullScreenError(
              error, () => ref.read(adherentProvider.notifier).loadAdherents()),
          data: (adherents) => cotisationsAsync.when(
            loading: () => LoadingWidget(),
            error: (error, stack) => _buildFullScreenError(error,
                () => ref.read(cotisationProvider.notifier).loadCotisations()),
            data: (cotisations) => paiementsAsync.when(
              loading: () => LoadingWidget(),
              error: (error, stack) => _buildFullScreenError(error,
                  () => ref.read(paiementProvider.notifier).loadPaiements()),
              data: (paiements) => beneficesAsync.when(
                loading: () => LoadingWidget(),
                error: (error, stack) => _buildFullScreenError(error,
                    () => ref.read(beneficeProvider.notifier).loadBenefices()),
                data: (benefices) =>
                    _buildBody(adherents, cotisations, paiements, benefices),
              ),
            ),
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showGenerateRapportSheet,
        icon: Icon(Icons.add_chart_rounded),
        label:
            Text('Générer', style: TextStyle(fontWeight: FontWeight.w600)),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 3,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
    );
  }

  Future<void> _rafraichirDonnees() async {
    await ref.read(adherentProvider.notifier).loadAdherents();
    await ref.read(cotisationProvider.notifier).loadCotisations();
    await ref.read(paiementProvider.notifier).loadPaiements();
    await ref.read(beneficeProvider.notifier).loadBenefices();
    await ref.read(rapportProvider.notifier).loadRapports();
  }

  Widget _buildFullScreenError(Object error, VoidCallback onRetry) {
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
              child:
                  Icon(Icons.wifi_off_rounded, size: 40, color: AppColors.error),
            ),
            SizedBox(height: 16),
            Text('Une erreur est survenue',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            SizedBox(height: 6),
            Text(
              '$error',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
            ),
            SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: onRetry,
              icon: Icon(Icons.refresh_rounded, size: 18),
              label: Text('Réessayer'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                padding: EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                shape:
                    RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------
  // BODY
  // ---------------------------------------------------------------------
  Widget _buildBody(List<Adherent> adherents, List<Cotisation> cotisations,
      List<Paiement> paiements, List<Benefice> benefices) {
    final rapportsAsync = ref.watch(rapportProvider);
    final stats = CalculService.genererStatistiques(
        adherents, cotisations, paiements, anneeSelectionnee);

    return CustomScrollView(
      physics: AlwaysScrollableScrollPhysics(),
      slivers: [
        SliverToBoxAdapter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(),
              _buildOverviewCard(stats),
              SizedBox(height: 20),
              _buildMiniStatsGrid(stats, cotisations, benefices, rapportsAsync),
              SizedBox(height: 24),
              _buildSectionHeader(),
              if (_searchExpanded) ...[
                SizedBox(height: 10),
                _buildSearchField(),
              ],
              SizedBox(height: 12),
              _buildTypeTabs(rapportsAsync),
              _buildActiveFilterChips(adherents),
              SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: AnimatedBuilder(
                  animation: _tabController,
                  builder: (context, _) =>
                      _buildRapportsSection(rapportsAsync, adherents),
                ),
              ),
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
                'Rapports',
                style: TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.bold,
                  color: AppColors.getTextColor(isDarkMode),
                  letterSpacing: -0.3,
                ),
              ),
              SizedBox(height: 2),
              Text(
                'Suivi et historique',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: AppColors.getTextColor(isDarkMode,
                      type: TextType.secondary),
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
  // OVERVIEW HERO CARD
  // ---------------------------------------------------------------------
  Widget _buildOverviewCard(Map<String, dynamic> stats) {
    final formatCurrency = NumberFormat.currency(
        locale: 'fr_FR', symbol: 'FCFA', decimalDigits: 0);
    final tauxRecouvrement = stats['tauxRecouvrement'] as double;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(24),
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          splashColor: Colors.transparent,
          highlightColor: Colors.transparent,
          onTap: () => _showOverviewDetailSheet(stats),
          child: Container(
            padding: EdgeInsets.all(20),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [AppColors.primary, AppColors.primary.withOpacity(0.75)],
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
                      'Montant collecté $anneeSelectionnee',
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
                    formatCurrency.format(stats['totalPayementsAnnee']),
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
                        formatCurrency.format(stats['totalCotisationsAnnee']),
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
                        '${stats['nombreAdherents']}',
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

  void _showOverviewDetailSheet(Map<String, dynamic> stats) {
    final isDarkMode = _themeService.isDarkMode;
    final formatCurrency = NumberFormat.currency(
        locale: 'fr_FR', symbol: 'FCFA', decimalDigits: 0);

    ReusableBottomSheet.show(
      context: context,
      title: 'Vue d\'ensemble',
      subtitle: 'Année $anneeSelectionnee',
      icon: Icons.bar_chart_rounded,
      iconColor: AppColors.primary,
      iconBackgroundColor: AppColors.primary.withOpacity(0.1),
      initialChildSize: 0.5,
      minChildSize: 0.35,
      maxChildSize: 0.8,
      wrapWithScrollView: true,
      content: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildDetailRow(isDarkMode, 'Montant collecté',
                formatCurrency.format(stats['totalPayementsAnnee']),
                Icons.payments_rounded,
                isBold: true),
            SizedBox(height: 16),
            _buildDetailRow(isDarkMode, 'Objectif annuel',
                formatCurrency.format(stats['totalCotisationsAnnee']),
                Icons.flag_rounded),
            SizedBox(height: 16),
            _buildDetailRow(isDarkMode, 'Reste à collecter',
                formatCurrency.format(stats['montantRestant']),
                Icons.hourglass_bottom_rounded),
            SizedBox(height: 16),
            _buildDetailRow(
                isDarkMode,
                'Taux de recouvrement',
                '${(stats['tauxRecouvrement'] as double).toStringAsFixed(1)}%',
                Icons.trending_up_rounded),
            Divider(height: 32),
            _buildDetailRow(isDarkMode, 'Adhérents à jour',
                '${stats['adherentsAJour']}', Icons.verified_rounded),
            SizedBox(height: 16),
            _buildDetailRow(isDarkMode, 'Adhérents en retard',
                '${stats['adherentsRetard']}', Icons.warning_amber_rounded),
            SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailRow(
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
        Expanded(
          child: Column(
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
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------
  // MINI STATS GRID
  // ---------------------------------------------------------------------
  Widget _buildMiniStatsGrid(Map<String, dynamic> stats,
      List<Cotisation> cotisations, List<Benefice> benefices,
      AsyncValue<List<Rapport>> rapportsAsync) {
    final cotisationsAnnee =
        cotisations.where((c) => c.annee == anneeSelectionnee).toList();
    final cotisationsSoldees =
        cotisationsAnnee.where((c) => c.estSoldee).length;
    final beneficesAnnee =
        benefices.where((b) => b.annee == anneeSelectionnee).toList();
    final beneficesDistribues =
        beneficesAnnee.where((b) => b.estDistribue).length;
    final nombreRapports =
        rapportsAsync.maybeWhen(data: (r) => r.length, orElse: () => 0);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: GridView.count(
        shrinkWrap: true,
        physics: NeverScrollableScrollPhysics(),
        crossAxisCount: 2,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 2.6,
        children: [
          _buildMiniStatCard(
            icon: Icons.receipt_long_rounded,
            iconColor: Color(0xFF3B82F6),
            label: 'Cotisations soldées',
            value: '$cotisationsSoldees/${cotisationsAnnee.length}',
          ),
          _buildMiniStatCard(
            icon: Icons.card_giftcard_rounded,
            iconColor: AppColors.success,
            label: 'Bénéfices distribués',
            value: '$beneficesDistribues/${beneficesAnnee.length}',
          ),
          _buildMiniStatCard(
            icon: Icons.warning_amber_rounded,
            iconColor: AppColors.error,
            label: 'Adhérents en retard',
            value: '${stats['adherentsRetard']}',
          ),
          _buildMiniStatCard(
            icon: Icons.assessment_rounded,
            iconColor: Color(0xFF8B5CF6),
            label: 'Rapports générés',
            value: '$nombreRapports',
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
            padding: EdgeInsets.all(12),
            child: Row(
              children: [
                Container(
                  padding: EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: iconColor.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(icon, size: 16, color: iconColor),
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
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: AppColors.getTextColor(isDarkMode),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10.5,
                          color: AppColors.getTextColor(isDarkMode,
                              type: TextType.secondary),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------
  // SECTION HEADER (recherche / filtre / refresh)
  // ---------------------------------------------------------------------
  Widget _buildSectionHeader() {
    final isDarkMode = _themeService.isDarkMode;
    final hasActiveFilters =
        _adherentFiltre != null || _dateDebutFiltre != null;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            'Rapports générés',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: AppColors.getTextColor(isDarkMode),
            ),
          ),
          Row(
            children: [
              _buildIconButton(
                _searchExpanded ? Icons.close_rounded : Icons.search_rounded,
                () => setState(() {
                  _searchExpanded = !_searchExpanded;
                  if (!_searchExpanded) {
                    _searchController.clear();
                    _searchQuery = '';
                  }
                }),
              ),
              SizedBox(width: 6),
              _buildIconButton(Icons.filter_list_rounded, _showFilterSheet,
                  badge: hasActiveFilters),
              SizedBox(width: 6),
              _buildIconButton(Icons.refresh_rounded,
                  () => ref.read(rapportProvider.notifier).loadRapports()),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildIconButton(IconData icon, VoidCallback onTap,
      {bool badge = false}) {
    final isDarkMode = _themeService.isDarkMode;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: onTap,
            child: Container(
              width: 36,
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.getSurfaceColor(isDarkMode),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.getBorderColor(isDarkMode)),
              ),
              child: Icon(icon, size: 17, color: AppColors.getTextColor(isDarkMode)),
            ),
          ),
        ),
        if (badge)
          Positioned(
            top: -2,
            right: -2,
            child: Container(
              width: 9,
              height: 9,
              decoration: BoxDecoration(
                color: AppColors.primary,
                shape: BoxShape.circle,
                border: Border.all(
                    color: isDarkMode ? Color(0xFF0F1115) : Color(0xFFF5F6FA),
                    width: 2),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildSearchField() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: TextField(
        controller: _searchController,
        decoration: InputDecoration(
          hintText: 'Rechercher un rapport...',
          prefixIcon: Icon(Icons.search_rounded, size: 20),
          isDense: true,
        ),
        onChanged: (value) => setState(() => _searchQuery = value),
      ),
    );
  }

  // ---------------------------------------------------------------------
  // TYPE TABS
  // ---------------------------------------------------------------------
  Widget _buildTypeTabs(AsyncValue<List<Rapport>> rapportsAsync) {
    final isDarkMode = _themeService.isDarkMode;
    final rapports =
        rapportsAsync.maybeWhen(data: (r) => r, orElse: () => <Rapport>[]);

    String? countFor(TypeRapport? type) {
      final n = type == null
          ? rapports.length
          : rapports.where((r) => r.type == type).length;
      return n > 0 ? '$n' : null;
    }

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
          height: 38,
          controller: _tabController,
          tabs: [
            TabItem(title: 'Tous', badge: countFor(null)),
            TabItem(
                title: 'Cotisations',
                icon: Icons.receipt_long_rounded,
                badge: countFor(TypeRapport.cotisations)),
            TabItem(
                title: 'Bénéfices',
                icon: Icons.card_giftcard_rounded,
                badge: countFor(TypeRapport.benefices)),
            TabItem(
                title: 'Global',
                icon: Icons.assessment_rounded,
                badge: countFor(TypeRapport.global)),
            TabItem(
                title: 'Adhérent',
                icon: Icons.person_rounded,
                badge: countFor(TypeRapport.adherent)),
          ],
        ),
      ),
    );
  }

  Widget _buildActiveFilterChips(List<Adherent> adherents) {
    if (_adherentFiltre == null && _dateDebutFiltre == null) {
      return SizedBox.shrink();
    }

    final adherent = _adherentFiltre != null
        ? adherents.firstWhere(
            (a) => a.id == _adherentFiltre,
            orElse: () => Adherent(nom: 'Inconnu', prenom: '', telephone: ''),
          )
        : null;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          if (adherent != null)
            _buildFilterChip('Adhérent: ${adherent.nomComplet}',
                () => setState(() => _adherentFiltre = null)),
          if (_dateDebutFiltre != null && _dateFinFiltre != null)
            _buildFilterChip(
              '${DateFormat('dd/MM/yy').format(_dateDebutFiltre!)} - ${DateFormat('dd/MM/yy').format(_dateFinFiltre!)}',
              () => setState(() {
                _dateDebutFiltre = null;
                _dateFinFiltre = null;
              }),
            ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String label, VoidCallback onDeleted) {
    return Chip(
      label: Text(label, style: TextStyle(fontSize: 12)),
      onDeleted: onDeleted,
      backgroundColor: AppColors.primary.withOpacity(0.1),
      side: BorderSide(color: AppColors.primary.withOpacity(0.3)),
      labelStyle: TextStyle(color: AppColors.primary),
      deleteIconColor: AppColors.primary,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
  }

  // ---------------------------------------------------------------------
  // LISTE DES RAPPORTS
  // ---------------------------------------------------------------------
  Widget _buildRapportsSection(
      AsyncValue<List<Rapport>> rapportsAsync, List<Adherent> adherents) {
    return rapportsAsync.when(
      loading: () => Padding(
        padding: EdgeInsets.symmetric(vertical: 40),
        child: LoadingWidget(message: 'Chargement des rapports...'),
      ),
      error: (error, stack) => _buildInlineError('$error',
          () => ref.read(rapportProvider.notifier).loadRapports()),
      data: (rapports) => _buildRapportsList(rapports, adherents),
    );
  }

  Widget _buildInlineError(String message, VoidCallback onRetry) {
    final isDarkMode = _themeService.isDarkMode;
    return Container(
      padding: EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.error.withOpacity(0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.error.withOpacity(0.2)),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline_rounded, color: AppColors.error, size: 20),
          SizedBox(width: 12),
          Expanded(
            child: Text(
              'Erreur de chargement des rapports',
              style: TextStyle(
                color: AppColors.getTextColor(isDarkMode),
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
          ),
          TextButton(onPressed: onRetry, child: Text('Réessayer')),
        ],
      ),
    );
  }

  Widget _buildRapportsList(List<Rapport> rapports, List<Adherent> adherents) {
    final typeFiltre = _tabTypes[_tabController.index];
    List<Rapport> filtres = rapports;

    if (typeFiltre != null) {
      filtres = filtres.where((r) => r.type == typeFiltre).toList();
    }
    if (_adherentFiltre != null) {
      filtres = filtres.where((r) => r.adherentId == _adherentFiltre).toList();
    }
    if (_dateDebutFiltre != null && _dateFinFiltre != null) {
      filtres = filtres.where((r) {
        return r.dateDebut
                .isAfter(_dateDebutFiltre!.subtract(Duration(days: 1))) &&
            r.dateFin.isBefore(_dateFinFiltre!.add(Duration(days: 1)));
      }).toList();
    }
    if (_searchQuery.isNotEmpty) {
      final q = _searchQuery.toLowerCase();
      filtres = filtres.where((r) {
        return r.titre.toLowerCase().contains(q) ||
            r.description.toLowerCase().contains(q) ||
            r.typeFormate.toLowerCase().contains(q);
      }).toList();
    }

    filtres.sort((a, b) => b.dateGeneration.compareTo(a.dateGeneration));

    if (filtres.isEmpty) {
      final aDesFiltres = _searchQuery.isNotEmpty ||
          _adherentFiltre != null ||
          _dateDebutFiltre != null ||
          typeFiltre != null;
      return Padding(
        padding: EdgeInsets.symmetric(vertical: 20),
        child: EmptyStateWidget(
          icon: Icons.assessment_rounded,
          title: 'Aucun rapport trouvé',
          subtitle: aDesFiltres
              ? 'Aucun rapport ne correspond à vos critères'
              : 'Commencez par générer votre premier rapport',
          action: ElevatedButton.icon(
            onPressed: _showGenerateRapportSheet,
            icon: Icon(Icons.add_chart_rounded, size: 18),
            label: Text('Générer un rapport'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              padding: EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              shape:
                  RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
          ),
        ),
      );
    }

    return Column(
      children: filtres.map((r) => _buildRapportCard(r, adherents)).toList(),
    );
  }

  Widget _buildRapportCard(Rapport rapport, List<Adherent> adherents) {
    final isDarkMode = _themeService.isDarkMode;
    final adherentMap = {for (var a in adherents) a.id: a};
    final adherent =
        rapport.adherentId != null ? adherentMap[rapport.adherentId] : null;
    final color = _getTypeColor(rapport.type);

    return Container(
      margin: EdgeInsets.only(bottom: 10),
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
          onTap: () => _showRapportDetailsSheet(rapport, adherent),
          child: Padding(
            padding: EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(_getTypeIcon(rapport.type), color: color, size: 18),
                ),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        rapport.titre,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14.5,
                          color: AppColors.getTextColor(isDarkMode),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      SizedBox(height: 3),
                      Text(
                        '${rapport.typeFormate} · ${rapport.periodeTexte}',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: AppColors.getTextColor(isDarkMode,
                              type: TextType.secondary),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (adherent != null) ...[
                        SizedBox(height: 2),
                        Text(
                          adherent.nomComplet,
                          style: TextStyle(
                            fontSize: 11.5,
                            color: AppColors.getTextColor(isDarkMode,
                                type: TextType.tertiary),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                      SizedBox(height: 4),
                      Text(
                        'Généré le ${DateFormat('dd MMM yyyy', 'fr').format(rapport.dateGeneration)}',
                        style: TextStyle(
                          fontSize: 10.5,
                          color: AppColors.getTextColor(isDarkMode,
                              type: TextType.tertiary),
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      _getResumeStatistiques(rapport),
                      textAlign: TextAlign.right,
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: color),
                    ),
                    SizedBox(height: 6),
                    InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () => _showRapportActionsSheet(rapport),
                      child: Padding(
                        padding: EdgeInsets.all(4),
                        child: Icon(Icons.more_vert_rounded,
                            size: 18, color: Colors.grey.shade500),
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

  Color _getTypeColor(TypeRapport type) {
    switch (type) {
      case TypeRapport.cotisations:
        return Color(0xFF3B82F6);
      case TypeRapport.benefices:
        return AppColors.success;
      case TypeRapport.global:
        return Color(0xFF8B5CF6);
      case TypeRapport.adherent:
        return Color(0xFFF59E0B);
    }
  }

  IconData _getTypeIcon(TypeRapport type) {
    switch (type) {
      case TypeRapport.cotisations:
        return Icons.receipt_long_rounded;
      case TypeRapport.benefices:
        return Icons.card_giftcard_rounded;
      case TypeRapport.global:
        return Icons.assessment_rounded;
      case TypeRapport.adherent:
        return Icons.person_rounded;
    }
  }

  String _getResumeStatistiques(Rapport rapport) {
    switch (rapport.type) {
      case TypeRapport.cotisations:
        return '${rapport.totalCotisationsFormate}\n${rapport.nombreCotisations} cotisations';
      case TypeRapport.benefices:
        return '${rapport.totalBeneficesFormate}\n${rapport.donnees['nombreBenefices'] ?? 0} bénéfices';
      case TypeRapport.global:
        final solde = (rapport.donnees['solde'] ?? 0).toDouble();
        return '${solde.toInt()} FCFA\nSolde global';
      case TypeRapport.adherent:
        return '${rapport.totalCotisationsFormate}\n${rapport.nombreCotisations} cotisations';
    }
  }

  // ---------------------------------------------------------------------
  // ACTIONS BOTTOM SHEET (par carte)
  // ---------------------------------------------------------------------
  void _showRapportActionsSheet(Rapport rapport) {
    final isDarkMode = _themeService.isDarkMode;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => Container(
        decoration: BoxDecoration(
          color: AppColors.screenSurfaceThemed(sheetContext),
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40,
                  height: 4,
                  margin: EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade400,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 20),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      rapport.titre,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.getTextColor(isDarkMode),
                      ),
                    ),
                  ),
                ),
                SizedBox(height: 8),
                _buildActionTile(
                  icon: Icons.visibility_rounded,
                  color: AppColors.primary,
                  label: 'Voir les détails',
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _showRapportDetailsSheet(rapport, null);
                  },
                ),
                _buildActionTile(
                  icon: Icons.picture_as_pdf_rounded,
                  color: Colors.red,
                  label: 'Voir en PDF',
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _showRapportPdf(rapport);
                  },
                ),
                if (rapport.estModifiable) ...[
                  _buildActionTile(
                    icon: Icons.edit_rounded,
                    color: AppColors.warning,
                    label: 'Modifier',
                    onTap: () {
                      Navigator.pop(sheetContext);
                      _showEditRapportSheet(rapport);
                    },
                  ),
                  _buildActionTile(
                    icon: Icons.copy_rounded,
                    color: Color(0xFF8B5CF6),
                    label: 'Dupliquer',
                    onTap: () {
                      Navigator.pop(sheetContext);
                      _showDuplicateRapportSheet(rapport);
                    },
                  ),
                ],
                _buildActionTile(
                  icon: Icons.ios_share_rounded,
                  color: AppColors.success,
                  label: 'Exporter',
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _showExportRapportSheet(rapport);
                  },
                ),
                if (rapport.estModifiable)
                  _buildActionTile(
                    icon: Icons.delete_rounded,
                    color: AppColors.error,
                    label: 'Supprimer',
                    onTap: () {
                      Navigator.pop(sheetContext);
                      _showDeleteConfirmation(rapport);
                    },
                  ),
                SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildActionTile({
    required IconData icon,
    required Color color,
    required String label,
    required VoidCallback onTap,
  }) {
    final isDarkMode = _themeService.isDarkMode;
    return ListTile(
      onTap: onTap,
      leading: Container(
        padding: EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: color, size: 20),
      ),
      title: Text(
        label,
        style: TextStyle(
            fontWeight: FontWeight.w500, color: AppColors.getTextColor(isDarkMode)),
      ),
    );
  }

  void _showRapportPdf(Rapport rapport) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => RapportPdfViewerScreen(rapport: rapport)),
    );
  }

  // ---------------------------------------------------------------------
  // GÉNÉRER UN RAPPORT (bottom sheet)
  // ---------------------------------------------------------------------
  void _showGenerateRapportSheet() {
    ReusableBottomSheet.show(
      context: context,
      title: 'Générer un rapport',
      subtitle: 'Créer un nouveau rapport à partir des données',
      icon: Icons.add_chart_rounded,
      iconColor: AppColors.primary,
      iconBackgroundColor: AppColors.primary.withOpacity(0.1),
      initialChildSize: 0.75,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      useKeyboardPadding: true,
      content: _GenerateRapportForm(),
    );
  }

  // ---------------------------------------------------------------------
  // FILTRER (bottom sheet)
  // ---------------------------------------------------------------------
  void _showFilterSheet() {
    ReusableBottomSheet.show(
      context: context,
      title: 'Filtrer les rapports',
      subtitle: 'Par adhérent ou période',
      icon: Icons.filter_list_rounded,
      iconColor: AppColors.primary,
      iconBackgroundColor: AppColors.primary.withOpacity(0.1),
      initialChildSize: 0.5,
      minChildSize: 0.35,
      maxChildSize: 0.8,
      content: _FilterSheetContent(
        adherentFiltre: _adherentFiltre,
        dateDebutFiltre: _dateDebutFiltre,
        dateFinFiltre: _dateFinFiltre,
        onApply: (adherentId, dateDebut, dateFin) {
          setState(() {
            _adherentFiltre = adherentId;
            _dateDebutFiltre = dateDebut;
            _dateFinFiltre = dateFin;
          });
        },
      ),
    );
  }

  // ---------------------------------------------------------------------
  // DÉTAILS (bottom sheet)
  // ---------------------------------------------------------------------
  void _showRapportDetailsSheet(Rapport rapport, Adherent? adherent) {
    final color = _getTypeColor(rapport.type);
    ReusableBottomSheet.show(
      context: context,
      title: rapport.titre,
      subtitle: rapport.typeFormate,
      icon: _getTypeIcon(rapport.type),
      iconColor: color,
      iconBackgroundColor: color.withOpacity(0.1),
      initialChildSize: 0.55,
      minChildSize: 0.4,
      maxChildSize: 0.9,
      content: _RapportDetailsContent(rapport: rapport, adherent: adherent),
    );
  }

  // ---------------------------------------------------------------------
  // EXPORTER (bottom sheet)
  // ---------------------------------------------------------------------
  void _showExportRapportSheet(Rapport rapport) {
    ReusableBottomSheet.show(
      context: context,
      title: 'Exporter le rapport',
      subtitle: rapport.titre,
      icon: Icons.ios_share_rounded,
      iconColor: AppColors.success,
      iconBackgroundColor: AppColors.success.withOpacity(0.1),
      initialChildSize: 0.4,
      minChildSize: 0.3,
      maxChildSize: 0.6,
      content: _ExportSheetContent(rapport: rapport),
    );
  }

  // ---------------------------------------------------------------------
  // MODIFIER (bottom sheet)
  // ---------------------------------------------------------------------
  void _showEditRapportSheet(Rapport rapport) {
    ReusableBottomSheet.show(
      context: context,
      title: 'Modifier le rapport',
      icon: Icons.edit_rounded,
      iconColor: AppColors.warning,
      iconBackgroundColor: AppColors.warning.withOpacity(0.1),
      initialChildSize: 0.45,
      minChildSize: 0.3,
      maxChildSize: 0.7,
      useKeyboardPadding: true,
      content: _EditRapportForm(rapport: rapport),
    );
  }

  // ---------------------------------------------------------------------
  // DUPLIQUER (bottom sheet)
  // ---------------------------------------------------------------------
  void _showDuplicateRapportSheet(Rapport rapport) {
    ReusableBottomSheet.show(
      context: context,
      title: 'Dupliquer le rapport',
      icon: Icons.copy_rounded,
      iconColor: Color(0xFF8B5CF6),
      iconBackgroundColor: Color(0xFF8B5CF6).withOpacity(0.1),
      initialChildSize: 0.4,
      minChildSize: 0.3,
      maxChildSize: 0.6,
      useKeyboardPadding: true,
      content: _DuplicateRapportForm(rapportOriginal: rapport),
    );
  }

  // ---------------------------------------------------------------------
  // SUPPRIMER (confirmation)
  // ---------------------------------------------------------------------
  void _showDeleteConfirmation(Rapport rapport) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        icon: Container(
          padding: EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.error.withOpacity(0.1),
            shape: BoxShape.circle,
          ),
          child: Icon(Icons.delete_rounded, color: AppColors.error, size: 28),
        ),
        title: Text('Supprimer le rapport'),
        content: Text(
            'Êtes-vous sûr de vouloir supprimer le rapport "${rapport.titre}" ? Cette action est irréversible.'),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Annuler'),
          ),
          ElevatedButton(
            onPressed: () {
              ref.read(rapportProvider.notifier).deleteRapport(rapport.id);
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Rapport supprimé avec succès'),
                  backgroundColor: Colors.green,
                ),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: Text('Supprimer'),
          ),
        ],
      ),
    );
  }
}

// =====================================================================
// FORMULAIRE : Générer un rapport
// =====================================================================
class _GenerateRapportForm extends ConsumerStatefulWidget {
  @override
  ConsumerState<_GenerateRapportForm> createState() =>
      _GenerateRapportFormState();
}

class _GenerateRapportFormState extends ConsumerState<_GenerateRapportForm> {
  static const String _tousAdherentsValue = '__tous_les_adherents__';

  final _formKey = GlobalKey<FormState>();
  final _titreController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _dateDebutController = TextEditingController();
  final _dateFinController = TextEditingController();

  TypeRapport _selectedType = TypeRapport.global;
  String? _selectedAdherentId;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _dateDebutController.text =
        DateFormat('dd/MM/yyyy').format(DateTime(DateTime.now().year, 1, 1));
    _dateFinController.text = DateFormat('dd/MM/yyyy').format(DateTime.now());
  }

  @override
  void dispose() {
    _titreController.dispose();
    _descriptionController.dispose();
    _dateDebutController.dispose();
    _dateFinController.dispose();
    super.dispose();
  }

  String _typeLabel(TypeRapport type) {
    switch (type) {
      case TypeRapport.cotisations:
        return 'Cotisations';
      case TypeRapport.benefices:
        return 'Bénéfices';
      case TypeRapport.global:
        return 'Global';
      case TypeRapport.adherent:
        return 'Adhérent';
    }
  }

  @override
  Widget build(BuildContext context) {
    final adherentsAsync = ref.watch(adherentProvider);
    final adherents = adherentsAsync.value ?? [];

    return Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DropdownButtonFormField<TypeRapport>(
            value: _selectedType,
            decoration: InputDecoration(
              labelText: 'Type de rapport *',
              prefixIcon: Icon(Icons.category_rounded),
            ),
            items: TypeRapport.values
                .map((type) => DropdownMenuItem(
                    value: type, child: Text(_typeLabel(type))))
                .toList(),
            onChanged: (value) => setState(() {
              _selectedType = value!;
              // Évite qu'un choix "Tous les adhérents" (ou un adhérent précis)
              // reste appliqué par erreur après un changement de type.
              _selectedAdherentId = null;
            }),
          ),
          SizedBox(height: 16),
          if (_selectedType == TypeRapport.adherent) ...[
            DropdownButtonFormField<String>(
              value: _selectedAdherentId,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: 'Adhérent *',
                prefixIcon: Icon(Icons.person_rounded),
              ),
              items: [
                DropdownMenuItem(
                  value: _tousAdherentsValue,
                  child: Text(
                    'Tous les adhérents',
                    style: TextStyle(fontWeight: FontWeight.w600, color: AppColors.primary),
                  ),
                ),
                ...adherents.map((a) => DropdownMenuItem(
                    value: a.id, child: Text(a.nomComplet))),
              ],
              onChanged: (value) => setState(() => _selectedAdherentId = value),
              validator: (value) =>
                  value == null ? 'Veuillez sélectionner un adhérent' : null,
            ),
            SizedBox(height: 16),
          ],
          TextFormField(
            controller: _titreController,
            decoration: InputDecoration(
              labelText: 'Titre du rapport',
              prefixIcon: Icon(Icons.title_rounded),
            ),
          ),
          SizedBox(height: 16),
          TextFormField(
            controller: _descriptionController,
            decoration: InputDecoration(
              labelText: 'Description',
              prefixIcon: Icon(Icons.description_rounded),
            ),
            maxLines: 3,
          ),
          SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  controller: _dateDebutController,
                  decoration: InputDecoration(
                    labelText: 'Date de début *',
                    prefixIcon: Icon(Icons.calendar_today_rounded),
                  ),
                  readOnly: true,
                  onTap: _selectDateDebut,
                  validator: (value) =>
                      value?.isEmpty == true ? 'Champ obligatoire' : null,
                ),
              ),
              SizedBox(width: 16),
              Expanded(
                child: TextFormField(
                  controller: _dateFinController,
                  decoration: InputDecoration(
                    labelText: 'Date de fin *',
                    prefixIcon: Icon(Icons.calendar_today_rounded),
                  ),
                  readOnly: true,
                  onTap: _selectDateFin,
                  validator: (value) =>
                      value?.isEmpty == true ? 'Champ obligatoire' : null,
                ),
              ),
            ],
          ),
          SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _isLoading ? null : _generateRapport,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                padding: EdgeInsets.symmetric(vertical: 14),
                shape:
                    RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              child: _isLoading
                  ? SizedBox(
                      width: 20,
                      height: 20,
                      child:
                          CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : Text('Générer le rapport',
                      style: TextStyle(fontWeight: FontWeight.w600)),
            ),
          ),
          SizedBox(height: 8),
        ],
      ),
    );
  }

  Future<void> _selectDateDebut() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.tryParse(_dateDebutController.text) ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(Duration(days: 365)),
    );
    if (picked != null) {
      setState(() => _dateDebutController.text = DateFormat('dd/MM/yyyy').format(picked));
    }
  }

  Future<void> _selectDateFin() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.tryParse(_dateFinController.text) ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(Duration(days: 365)),
    );
    if (picked != null) {
      setState(() => _dateFinController.text = DateFormat('dd/MM/yyyy').format(picked));
    }
  }

  Future<void> _generateRapport() async {
    if (_formKey.currentState?.validate() != true) return;

    setState(() => _isLoading = true);

    try {
      final dateDebut = DateFormat('dd/MM/yyyy').parse(_dateDebutController.text);
      final dateFin = DateFormat('dd/MM/yyyy').parse(_dateFinController.text);
      final titre = _titreController.text.trim();
      final description = _descriptionController.text.trim();

      switch (_selectedType) {
        case TypeRapport.cotisations:
          await ref.read(rapportProvider.notifier).genererRapportCotisations(
                dateDebut: dateDebut,
                dateFin: dateFin,
                adherentId: _selectedAdherentId,
                titre: titre.isNotEmpty ? titre : 'Rapport des cotisations',
                description: description,
              );
          break;
        case TypeRapport.benefices:
          await ref.read(rapportProvider.notifier).genererRapportBenefices(
                dateDebut: dateDebut,
                dateFin: dateFin,
                titre: titre.isNotEmpty ? titre : 'Rapport des bénéfices',
                description: description,
              );
          break;
        case TypeRapport.global:
          await ref.read(rapportProvider.notifier).genererRapportGlobal(
                dateDebut: dateDebut,
                dateFin: dateFin,
                adherentId: _selectedAdherentId,
                titre: titre.isNotEmpty ? titre : 'Rapport global',
                description: description,
              );
          break;
        case TypeRapport.adherent:
          if (_selectedAdherentId == null) {
            throw Exception('Veuillez sélectionner un adhérent');
          }
          if (_selectedAdherentId == _tousAdherentsValue) {
            // "Tous les adhérents" : même rapport agrégé que le type Cotisations,
            // simplement accessible depuis le sélecteur Adhérent.
            await ref.read(rapportProvider.notifier).genererRapportCotisations(
                  dateDebut: dateDebut,
                  dateFin: dateFin,
                  adherentId: null,
                  titre: titre.isNotEmpty ? titre : 'Rapport de tous les adhérents',
                  description: description,
                );
            break;
          }
          await ref.read(rapportProvider.notifier).genererRapportAdherent(
                adherentId: _selectedAdherentId!,
                dateDebut: dateDebut,
                dateFin: dateFin,
                titre: titre.isNotEmpty ? titre : 'Rapport adhérent',
                description: description,
              );
          break;
      }

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Rapport généré avec succès!'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erreur: $e'), backgroundColor: Colors.red),
        );
        setState(() => _isLoading = false);
      }
    }
  }
}

// =====================================================================
// FORMULAIRE : Filtrer (adhérent + période)
// =====================================================================
class _FilterSheetContent extends ConsumerStatefulWidget {
  final String? adherentFiltre;
  final DateTime? dateDebutFiltre;
  final DateTime? dateFinFiltre;
  final void Function(String?, DateTime?, DateTime?) onApply;

  const _FilterSheetContent({
    required this.adherentFiltre,
    required this.dateDebutFiltre,
    required this.dateFinFiltre,
    required this.onApply,
  });

  @override
  ConsumerState<_FilterSheetContent> createState() => _FilterSheetContentState();
}

class _FilterSheetContentState extends ConsumerState<_FilterSheetContent> {
  String? _adherentId;
  DateTime? _dateDebut;
  DateTime? _dateFin;

  @override
  void initState() {
    super.initState();
    _adherentId = widget.adherentFiltre;
    _dateDebut = widget.dateDebutFiltre;
    _dateFin = widget.dateFinFiltre;
  }

  @override
  Widget build(BuildContext context) {
    final adherentsAsync = ref.watch(adherentProvider);
    final adherents = adherentsAsync.value ?? [];

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DropdownButtonFormField<String>(
          value: _adherentId,
          isExpanded: true,
          decoration: InputDecoration(
            labelText: 'Adhérent',
            prefixIcon: Icon(Icons.person_rounded),
          ),
          items: adherents
              .map((a) => DropdownMenuItem(value: a.id, child: Text(a.nomComplet)))
              .toList(),
          onChanged: (value) => setState(() => _adherentId = value),
        ),
        SizedBox(height: 16),
        InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: _selectDateRange,
          child: InputDecorator(
            decoration: InputDecoration(
              labelText: 'Période',
              prefixIcon: Icon(Icons.calendar_today_rounded),
            ),
            child: Text(
              _dateDebut != null && _dateFin != null
                  ? '${DateFormat('dd/MM/yyyy').format(_dateDebut!)} - ${DateFormat('dd/MM/yyyy').format(_dateFin!)}'
                  : 'Sélectionner une période',
            ),
          ),
        ),
        SizedBox(height: 24),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => setState(() {
                  _adherentId = null;
                  _dateDebut = null;
                  _dateFin = null;
                }),
                child: Text('Effacer'),
              ),
            ),
            SizedBox(width: 12),
            Expanded(
              child: ElevatedButton(
                onPressed: () {
                  widget.onApply(_adherentId, _dateDebut, _dateFin);
                  Navigator.pop(context);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                ),
                child: Text('Appliquer'),
              ),
            ),
          ],
        ),
        SizedBox(height: 8),
      ],
    );
  }

  Future<void> _selectDateRange() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(Duration(days: 365)),
    );
    if (picked != null) {
      setState(() {
        _dateDebut = picked.start;
        _dateFin = picked.end;
      });
    }
  }
}

// =====================================================================
// CONTENU : Exporter
// =====================================================================
class _ExportSheetContent extends ConsumerWidget {
  final Rapport rapport;
  const _ExportSheetContent({required this.rapport});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Container(
            padding: EdgeInsets.all(8),
            decoration: BoxDecoration(
                color: Colors.red.withOpacity(0.1), borderRadius: BorderRadius.circular(10)),
            child: Icon(Icons.picture_as_pdf_rounded, color: Colors.red),
          ),
          title: Text('PDF'),
          subtitle: Text('Afficher le rapport en PDF (impression, partage)'),
          onTap: () {
            Navigator.pop(context);
            Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => RapportPdfViewerScreen(rapport: rapport)),
            );
          },
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Container(
            padding: EdgeInsets.all(8),
            decoration: BoxDecoration(
                color: AppColors.success.withOpacity(0.1),
                borderRadius: BorderRadius.circular(10)),
            child: Icon(Icons.table_chart_rounded, color: AppColors.success),
          ),
          title: Text('Excel (CSV)'),
          subtitle: Text('Format tableur pour Microsoft Excel'),
          onTap: () => _export(context, ref, 'csv'),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Container(
            padding: EdgeInsets.all(8),
            decoration: BoxDecoration(
                color: AppColors.primary.withOpacity(0.1),
                borderRadius: BorderRadius.circular(10)),
            child: Icon(Icons.code_rounded, color: AppColors.primary),
          ),
          title: Text('JSON'),
          subtitle: Text('Format de données structuré pour développeurs'),
          onTap: () => _export(context, ref, 'json'),
        ),
        SizedBox(height: 8),
      ],
    );
  }

  void _export(BuildContext context, WidgetRef ref, String format) async {
    Navigator.pop(context);

    final adherentsAsync = ref.read(adherentProvider);
    if (!adherentsAsync.hasValue) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erreur: données des adhérents non disponibles'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Exportation en cours...'), duration: Duration(seconds: 2)),
    );

    try {
      await ref
          .read(rapportProvider.notifier)
          .exporterRapport(rapport, adherentsAsync.value!, format: format);

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Rapport exporté avec succès en ${format.toUpperCase()}!'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erreur lors de l\'exportation: $error'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }
}

// =====================================================================
// CONTENU : Détails du rapport
// =====================================================================
class _RapportDetailsContent extends StatelessWidget {
  final Rapport rapport;
  final Adherent? adherent;

  const _RapportDetailsContent({required this.rapport, this.adherent});

  @override
  Widget build(BuildContext context) {
    final isDarkMode = ThemeService().isDarkMode;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        _row(isDarkMode, 'Période', rapport.periodeFormate, Icons.event_repeat_rounded),
        SizedBox(height: 14),
        _row(isDarkMode, 'Dates', rapport.periodeTexte, Icons.date_range_rounded),
        if (adherent != null) ...[
          SizedBox(height: 14),
          _row(isDarkMode, 'Adhérent', adherent!.nomComplet, Icons.person_rounded),
        ],
        SizedBox(height: 14),
        _row(
          isDarkMode,
          'Généré le',
          DateFormat('dd MMM yyyy à HH:mm', 'fr').format(rapport.dateGeneration),
          Icons.access_time_rounded,
        ),
        if (rapport.description.isNotEmpty) ...[
          SizedBox(height: 14),
          _row(isDarkMode, 'Description', rapport.description, Icons.notes_rounded),
        ],
        SizedBox(height: 20),
        Divider(),
        SizedBox(height: 8),
        Text(
          'Statistiques',
          style: TextStyle(
              fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.getTextColor(isDarkMode)),
        ),
        SizedBox(height: 12),
        if (rapport.type == TypeRapport.cotisations || rapport.type == TypeRapport.adherent) ...[
          _statRow(isDarkMode, 'Total cotisations', rapport.totalCotisationsFormate),
          _statRow(isDarkMode, 'Nombre de cotisations', '${rapport.nombreCotisations}'),
        ],
        if (rapport.type == TypeRapport.benefices) ...[
          _statRow(isDarkMode, 'Total bénéfices', rapport.totalBeneficesFormate),
          _statRow(isDarkMode, 'Nombre de bénéfices', '${rapport.donnees['nombreBenefices'] ?? 0}'),
        ],
        if (rapport.type == TypeRapport.global) ...[
          _statRow(isDarkMode, 'Total cotisations', rapport.totalCotisationsFormate),
          _statRow(isDarkMode, 'Total bénéfices', rapport.totalBeneficesFormate),
          _statRow(isDarkMode, 'Solde global', '${(rapport.donnees['solde'] ?? 0).toInt()} FCFA'),
          _statRow(isDarkMode, 'Nombre d\'adhérents', '${rapport.nombreAdherents}'),
        ],
        if (rapport.type == TypeRapport.cotisations || rapport.type == TypeRapport.adherent) ...[
          SizedBox(height: 20),
          Divider(),
          SizedBox(height: 8),
          Text(
            'Détail des cotisations (${rapport.detailsCotisations.length})',
            style: TextStyle(
                fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.getTextColor(isDarkMode)),
          ),
          SizedBox(height: 12),
          if (rapport.detailsCotisations.isEmpty)
            Text(
              'Aucune cotisation sur cette période',
              style: TextStyle(
                  color: AppColors.getTextColor(isDarkMode, type: TextType.secondary), fontSize: 13),
            )
          else
            ...rapport.detailsCotisations.map(
              (detail) => _buildCotisationDetailRow(isDarkMode, detail, rapport.adherentId == null),
            ),
        ],
        SizedBox(height: 24),
      ],
    );
  }

  Widget _buildCotisationDetailRow(bool isDarkMode, Map<String, dynamic> detail, bool showAdherentName) {
    final estSoldee = detail['estSoldee'] == true;
    final montantPaye = detail['montantPaye'] ?? 0;
    final montantTotal = detail['montantTotal'] ?? 0;
    final resteAPayer = detail['resteAPayer'] ?? 0;
    final statusColor = estSoldee
        ? AppColors.success
        : (montantPaye is num && montantPaye > 0 ? AppColors.warning : AppColors.error);

    return Container(
      margin: EdgeInsets.only(bottom: 8),
      padding: EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.getSurfaceColor(isDarkMode),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Container(
            padding: EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: statusColor.withOpacity(0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              estSoldee ? Icons.check_circle_rounded : Icons.hourglass_bottom_rounded,
              size: 16,
              color: statusColor,
            ),
          ),
          SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (showAdherentName)
                  Text(
                    detail['adherentNom'] ?? 'Adhérent',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontWeight: FontWeight.w600, fontSize: 13, color: AppColors.getTextColor(isDarkMode)),
                  ),
                Text(
                  'Année ${detail['annee'] ?? ''}',
                  style: TextStyle(
                      fontSize: 11.5, color: AppColors.getTextColor(isDarkMode, type: TextType.secondary)),
                ),
              ],
            ),
          ),
          SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '$montantPaye / $montantTotal FCFA',
                style: TextStyle(
                    fontWeight: FontWeight.bold, fontSize: 12, color: AppColors.getTextColor(isDarkMode)),
              ),
              SizedBox(height: 2),
              Text(
                estSoldee ? 'Soldée' : 'Reste $resteAPayer FCFA',
                style: TextStyle(fontSize: 11, color: statusColor, fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _row(bool isDarkMode, String label, String value, IconData icon) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: AppColors.primary.withOpacity(0.08),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 18, color: AppColors.primary),
        ),
        SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label,
                  style: TextStyle(
                      color: AppColors.getTextColor(isDarkMode, type: TextType.secondary),
                      fontSize: 12)),
              Text(value,
                  style: TextStyle(
                      color: AppColors.getTextColor(isDarkMode),
                      fontSize: 15,
                      fontWeight: FontWeight.w500)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _statRow(bool isDarkMode, String label, String value) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: TextStyle(
                  color: AppColors.getTextColor(isDarkMode, type: TextType.secondary),
                  fontSize: 13)),
          Text(value,
              style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: AppColors.getTextColor(isDarkMode),
                  fontSize: 13)),
        ],
      ),
    );
  }
}

// =====================================================================
// FORMULAIRE : Modifier un rapport
// =====================================================================
class _EditRapportForm extends ConsumerStatefulWidget {
  final Rapport rapport;
  const _EditRapportForm({required this.rapport});

  @override
  ConsumerState<_EditRapportForm> createState() => _EditRapportFormState();
}

class _EditRapportFormState extends ConsumerState<_EditRapportForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titreController;
  late final TextEditingController _descriptionController;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _titreController = TextEditingController(text: widget.rapport.titre);
    _descriptionController = TextEditingController(text: widget.rapport.description);
  }

  @override
  void dispose() {
    _titreController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextFormField(
            controller: _titreController,
            decoration:
                InputDecoration(labelText: 'Titre *', prefixIcon: Icon(Icons.title_rounded)),
            validator: (v) => v?.isEmpty == true ? 'Champ obligatoire' : null,
          ),
          SizedBox(height: 16),
          TextFormField(
            controller: _descriptionController,
            decoration: InputDecoration(
                labelText: 'Description', prefixIcon: Icon(Icons.description_rounded)),
            maxLines: 3,
          ),
          SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _isLoading ? null : _save,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                padding: EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              child: _isLoading
                  ? SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : Text('Enregistrer', style: TextStyle(fontWeight: FontWeight.w600)),
            ),
          ),
          SizedBox(height: 8),
        ],
      ),
    );
  }

  Future<void> _save() async {
    if (_formKey.currentState?.validate() != true) return;
    setState(() => _isLoading = true);

    final updatedRapport = widget.rapport.copyWith(
      titre: _titreController.text.trim(),
      description: _descriptionController.text.trim(),
    );

    try {
      await ref.read(rapportProvider.notifier).updateRapport(updatedRapport);
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Rapport modifié avec succès'), backgroundColor: Colors.green),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erreur: $e'), backgroundColor: Colors.red),
        );
        setState(() => _isLoading = false);
      }
    }
  }
}

// =====================================================================
// FORMULAIRE : Dupliquer un rapport
// =====================================================================
class _DuplicateRapportForm extends ConsumerStatefulWidget {
  final Rapport rapportOriginal;
  const _DuplicateRapportForm({required this.rapportOriginal});

  @override
  ConsumerState<_DuplicateRapportForm> createState() => _DuplicateRapportFormState();
}

class _DuplicateRapportFormState extends ConsumerState<_DuplicateRapportForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titreController;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _titreController = TextEditingController(text: '${widget.rapportOriginal.titre} (copie)');
  }

  @override
  void dispose() {
    _titreController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Ce rapport sera dupliqué avec les mêmes données mais un nouveau titre.',
            style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
          ),
          SizedBox(height: 16),
          TextFormField(
            controller: _titreController,
            decoration: InputDecoration(
                labelText: 'Titre du nouveau rapport *', prefixIcon: Icon(Icons.title_rounded)),
            validator: (v) => v?.isEmpty == true ? 'Champ obligatoire' : null,
          ),
          SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _isLoading ? null : _duplicate,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                padding: EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              child: _isLoading
                  ? SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : Text('Dupliquer', style: TextStyle(fontWeight: FontWeight.w600)),
            ),
          ),
          SizedBox(height: 8),
        ],
      ),
    );
  }

  Future<void> _duplicate() async {
    if (_formKey.currentState?.validate() != true) return;
    setState(() => _isLoading = true);

    // Nouveau Rapport (donc nouvel id auto-généré) : copyWith conserverait
    // l'id original et écraserait le document source dans Firestore.
    final original = widget.rapportOriginal;
    final duplicatedRapport = Rapport(
      titre: _titreController.text.trim(),
      type: original.type,
      periode: original.periode,
      dateDebut: original.dateDebut,
      dateFin: original.dateFin,
      adherentId: original.adherentId,
      description: original.description,
      donnees: Map<String, dynamic>.from(original.donnees),
      generePar: original.generePar,
      estModifiable: true,
    );

    try {
      await ref.read(rapportProvider.notifier).addRapport(duplicatedRapport);
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Rapport dupliqué avec succès'), backgroundColor: Colors.green),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erreur: $e'), backgroundColor: Colors.red),
        );
        setState(() => _isLoading = false);
      }
    }
  }
}
