import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../providers/paiement_provider.dart';
import '../providers/adherent_provider.dart';
import '../models/paiement.dart';
import '../models/adherent.dart';
import '../config/app_colors.dart';
import '../config/app_dimensions.dart';
import '../services/theme_service.dart';
import '../widgets/searchable_adherent_dropdown.dart';
import '../widgets/searchable_year_dropdown.dart';
import '../widgets/custom_tab_bar.dart';
import '../widgets/bottom_sheets/reusable_bottom_sheet.dart';
import '../widgets/loading_widget.dart';
import '../widgets/empty_state_widget.dart';

class ListePaiementsScreen extends ConsumerStatefulWidget {
  @override
  ConsumerState<ListePaiementsScreen> createState() => _ListePaiementsScreenState();
}

class _ListePaiementsScreenState extends ConsumerState<ListePaiementsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController; // 0 = Tous, 1 = Année, 2 = Adhérent
  final ThemeService _themeService = ThemeService();
  int? _selectedAnnee;
  String? _selectedAdherentId;
  List<Adherent> _adherents = [];
  final Set<String> _expandedCards = <String>{};

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadData());
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    await ref.read(paiementProvider.notifier).loadPaiements();
    await ref.read(adherentProvider.notifier).loadAdherents();

    final adherentsAsync = ref.read(adherentProvider);
    if (adherentsAsync.hasValue) {
      setState(() => _adherents = adherentsAsync.value!);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = _themeService.isDarkMode;
    final paiementsAsync = ref.watch(paiementProvider);

    return Scaffold(
      backgroundColor: isDarkMode ? const Color(0xFF0F1115) : Colors.white,
      body: RefreshIndicator(
        onRefresh: _loadData,
        color: AppColors.primary,
        child: CustomScrollView(
          physics: AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildHeader(),
                  AnimatedBuilder(
                    animation: _tabController,
                    builder: (context, _) => Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildOverviewCard(paiementsAsync),
                        SizedBox(height: 14),
                        _buildMiniStatsRow(paiementsAsync),
                        SizedBox(height: 24),
                        _buildFilterSection(),
                        SizedBox(height: 12),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: _buildListSection(paiementsAsync),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: 100),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------
  // HEADER
  // ---------------------------------------------------------------------
  Widget _buildHeader() {
    final isDarkMode = _themeService.isDarkMode;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Historique des paiements',
            style: TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.bold,
              color: AppColors.getTextColor(isDarkMode),
              letterSpacing: -0.3,
            ),
          ),
          SizedBox(height: 2),
          Text(
            'Tous les paiements enregistrés',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: AppColors.getTextColor(isDarkMode, type: TextType.secondary),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------
  // HERO CARD (total collecté)
  // ---------------------------------------------------------------------
  Widget _buildOverviewCard(AsyncValue<List<Paiement>> paiementsAsync) {
    final paiements =
        paiementsAsync.maybeWhen(data: (p) => p, orElse: () => <Paiement>[]);
    final filtres = _filterPaiements(paiements);
    final total = filtres.fold<int>(0, (sum, p) => sum + p.montantVerse);
    final moyenne = filtres.isNotEmpty ? (total / filtres.length).round() : 0;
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
          onTap: () => _showOverviewDetailSheet(filtres, total, moyenne),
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
                      'Total collecté${_filterLabelSuffix()}',
                      style: TextStyle(
                          color: Colors.white.withOpacity(0.85),
                          fontSize: 13,
                          fontWeight: FontWeight.w500),
                    ),
                    Icon(Icons.chevron_right_rounded,
                        size: 18, color: Colors.white.withOpacity(0.85)),
                  ],
                ),
                SizedBox(height: 6),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    formatCurrency.format(total),
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 30,
                      fontWeight: FontWeight.bold,
                      letterSpacing: -0.5,
                    ),
                  ),
                ),
                SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: _buildHeroStat(
                        'Paiements',
                        '${filtres.length}',
                        Icons.receipt_long_rounded,
                      ),
                    ),
                    Container(
                        width: 1,
                        height: 30,
                        color: Colors.white.withOpacity(0.2)),
                    Expanded(
                      child: _buildHeroStat(
                        'Moyenne',
                        formatCurrency.format(moyenne),
                        Icons.calculate_rounded,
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

  String _filterLabelSuffix() {
    switch (_tabController.index) {
      case 1:
        return _selectedAnnee != null ? ' ($_selectedAnnee)' : '';
      case 2:
        return _selectedAdherentId != null ? ' (1 adhérent)' : '';
      default:
        return '';
    }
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

  void _showOverviewDetailSheet(List<Paiement> filtres, int total, int moyenne) {
    final isDarkMode = _themeService.isDarkMode;
    final formatCurrency = NumberFormat.currency(
        locale: 'fr_FR', symbol: 'FCFA', decimalDigits: 0);

    final parMethode = <String, int>{};
    for (var p in filtres) {
      parMethode[p.methodeFormate] = (parMethode[p.methodeFormate] ?? 0) + p.montantVerse;
    }

    ReusableBottomSheet.show(
      context: context,
      title: 'Vue d\'ensemble',
      subtitle: '${filtres.length} paiement${filtres.length > 1 ? 's' : ''}',
      icon: Icons.bar_chart_rounded,
      iconColor: AppColors.primary,
      iconBackgroundColor: AppColors.primary.withOpacity(0.1),
      initialChildSize: 0.5,
      minChildSize: 0.35,
      maxChildSize: 0.8,
      content: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildDetailRow(isDarkMode, 'Total collecté',
                formatCurrency.format(total), Icons.payments_rounded,
                isBold: true),
            SizedBox(height: 16),
            _buildDetailRow(isDarkMode, 'Nombre de paiements',
                '${filtres.length}', Icons.receipt_long_rounded),
            SizedBox(height: 16),
            _buildDetailRow(isDarkMode, 'Montant moyen',
                formatCurrency.format(moyenne), Icons.calculate_rounded),
            if (parMethode.isNotEmpty) ...[
              Divider(height: 32),
              Text(
                'Par méthode de paiement',
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.getTextColor(isDarkMode, type: TextType.secondary)),
              ),
              SizedBox(height: 12),
              ...parMethode.entries.map((e) => Padding(
                    padding: EdgeInsets.only(bottom: 10),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(e.key,
                            style: TextStyle(
                                color: AppColors.getTextColor(isDarkMode), fontSize: 14)),
                        Text(formatCurrency.format(e.value),
                            style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: AppColors.getTextColor(isDarkMode),
                                fontSize: 14)),
                      ],
                    ),
                  )),
            ],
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
                  color: AppColors.getTextColor(isDarkMode, type: TextType.secondary),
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
  // MINI STATS
  // ---------------------------------------------------------------------
  Widget _buildMiniStatsRow(AsyncValue<List<Paiement>> paiementsAsync) {
    final paiements =
        paiementsAsync.maybeWhen(data: (p) => p, orElse: () => <Paiement>[]);
    final filtres = _filterPaiements(paiements);
    final complets = filtres.where((p) => p.statut == StatutPaiement.complete).length;
    final attentionRequise = filtres
        .where((p) => p.statut == StatutPaiement.enAttente || p.statut == StatutPaiement.retard)
        .length;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          Expanded(
            child: _buildMiniStatCard(
              icon: Icons.check_circle_rounded,
              iconColor: AppColors.success,
              label: 'Complets',
              value: '$complets',
            ),
          ),
          SizedBox(width: 10),
          Expanded(
            child: _buildMiniStatCard(
              icon: Icons.warning_amber_rounded,
              iconColor: AppColors.error,
              label: 'Attente / retard',
              value: '$attentionRequise',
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
  }) {
    final isDarkMode = _themeService.isDarkMode;
    return Container(
      decoration: BoxDecoration(
        color: AppColors.getSurfaceColor(isDarkMode),
        borderRadius: BorderRadius.circular(18),
        boxShadow: AppDimensions.getBottomSheetShadow(context),
      ),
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
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      color: AppColors.getTextColor(isDarkMode, type: TextType.secondary),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------
  // FILTRES (tabs segmentés + sélecteur contextuel)
  // ---------------------------------------------------------------------
  Widget _buildFilterSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: _buildFilterTabs(),
        ),
        if (_tabController.index == 1) ...[
          SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: _buildAnneeFilter(),
          ),
        ],
        if (_tabController.index == 2) ...[
          SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: _buildAdherentFilter(),
          ),
        ],
      ],
    );
  }

  Widget _buildFilterTabs() {
    final isDarkMode = _themeService.isDarkMode;
    return Container(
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
          TabItem(title: 'Tous', icon: Icons.list_alt_rounded),
          TabItem(
            title: 'Année',
            icon: Icons.calendar_today_rounded,
            badge: _selectedAnnee != null ? '$_selectedAnnee' : null,
          ),
          TabItem(
            title: 'Adhérent',
            icon: Icons.person_rounded,
            badge: _selectedAdherentId != null ? '1' : null,
          ),
        ],
      ),
    );
  }

  Widget _buildAnneeFilter() {
    final isDarkMode = _themeService.isDarkMode;
    return Container(
      padding: EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.getSurfaceColor(isDarkMode),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.getBorderColor(isDarkMode)),
      ),
      child: SearchableYearDropdown(
        label: 'Rechercher une année',
        selectedYear: _selectedAnnee,
        years: _getAnnees(),
        onChanged: (value) => setState(() => _selectedAnnee = value),
      ),
    );
  }

  Widget _buildAdherentFilter() {
    final isDarkMode = _themeService.isDarkMode;
    final selectedAdherent = _selectedAdherentId != null
        ? _adherents.firstWhere(
            (a) => a.id == _selectedAdherentId,
            orElse: () => Adherent(nom: '', prenom: '', telephone: ''),
          )
        : null;

    return Container(
      padding: EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.getSurfaceColor(isDarkMode),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.getBorderColor(isDarkMode)),
      ),
      child: SearchableAdherentDropdown(
        label: 'Rechercher un adhérent',
        selectedAdherent: selectedAdherent,
        adherents: _adherents,
        onChanged: (value) => setState(() => _selectedAdherentId = value?.id),
      ),
    );
  }

  // ---------------------------------------------------------------------
  // LISTE DES PAIEMENTS
  // ---------------------------------------------------------------------
  Widget _buildListSection(AsyncValue<List<Paiement>> paiementsAsync) {
    return paiementsAsync.when(
      loading: () => Padding(
        padding: EdgeInsets.symmetric(vertical: 40),
        child: LoadingWidget(message: 'Chargement des paiements...'),
      ),
      error: (error, stack) => _buildInlineError('$error', _loadData),
      data: (paiements) => _buildDataState(paiements),
    );
  }

  Widget _buildInlineError(String message, Future<void> Function() onRetry) {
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
              'Erreur de chargement des paiements',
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

  Widget _buildDataState(List<Paiement> paiements) {
    final filtres = _filterPaiements(paiements);

    if (filtres.isEmpty) {
      return Padding(
        padding: EdgeInsets.symmetric(vertical: 20),
        child: EmptyStateWidget(
          icon: Icons.payment_outlined,
          title: 'Aucun paiement trouvé',
          subtitle: _tabController.index != 0
              ? 'Aucun paiement ne correspond à ce filtre'
              : 'Effectuez des paiements pour voir l\'historique',
        ),
      );
    }

    final adherentMap = {for (var a in _adherents) a.id: a};
    final defaultAdherent = Adherent(
      nom: 'Adhérent',
      prenom: 'inconnu',
      telephone: '',
      montantAnnuelContribution: 0,
    );

    final tries = List<Paiement>.from(filtres)
      ..sort((a, b) => b.datePaiement.compareTo(a.datePaiement));

    return Column(
      children: tries
          .map((p) => _buildPaiementCard(p, adherentMap[p.adherentId] ?? defaultAdherent))
          .toList(),
    );
  }

  List<Paiement> _filterPaiements(List<Paiement> paiements) {
    switch (_tabController.index) {
      case 1:
        if (_selectedAnnee == null) return paiements;
        return paiements.where((p) => p.annee == _selectedAnnee).toList();
      case 2:
        if (_selectedAdherentId == null) return paiements;
        return paiements.where((p) => p.adherentId == _selectedAdherentId).toList();
      default:
        return paiements;
    }
  }

  Widget _buildPaiementCard(Paiement paiement, Adherent adherent) {
    final isDarkMode = _themeService.isDarkMode;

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
          onTap: () => _toggleCardExpansion(paiement.id),
          child: Padding(
            padding: EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: _getStatutColor(paiement.statut).withOpacity(0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        _getStatutIcon(paiement.statut),
                        color: _getStatutColor(paiement.statut),
                        size: 18,
                      ),
                    ),
                    SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            adherent.nomComplet.isNotEmpty
                                ? adherent.nomComplet
                                : 'Adhérent inconnu',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14.5,
                              color: AppColors.getTextColor(isDarkMode),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          SizedBox(height: 3),
                          Row(
                            children: [
                              Container(
                                padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: AppColors.primary.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  '${paiement.annee}',
                                  style: TextStyle(
                                    color: AppColors.primary,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              SizedBox(width: 6),
                              Text(
                                DateFormat('dd MMM yyyy', 'fr').format(paiement.datePaiement),
                                style: TextStyle(
                                  color: AppColors.getTextColor(isDarkMode, type: TextType.secondary),
                                  fontSize: 11.5,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Container(
                          padding: EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            gradient: AppColors.successGradient,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            paiement.montantFormate,
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        SizedBox(height: 4),
                        Icon(
                          _expandedCards.contains(paiement.id)
                              ? Icons.keyboard_arrow_up_rounded
                              : Icons.keyboard_arrow_down_rounded,
                          color: Colors.grey.shade500,
                          size: 20,
                        ),
                      ],
                    ),
                  ],
                ),
                if (_expandedCards.contains(paiement.id)) ...[
                  SizedBox(height: 12),
                  Divider(height: 1, color: AppColors.getBorderColor(isDarkMode)),
                  SizedBox(height: 12),
                  _buildExpandedDetails(paiement, isDarkMode),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _toggleCardExpansion(String paiementId) {
    setState(() {
      if (_expandedCards.contains(paiementId)) {
        _expandedCards.remove(paiementId);
      } else {
        _expandedCards.add(paiementId);
      }
    });
  }

  Widget _buildExpandedDetails(Paiement paiement, bool isDarkMode) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _buildDetailItem(
              Icons.payment_rounded,
              paiement.methodeFormate,
              'Méthode de paiement',
              isDarkMode,
            ),
            SizedBox(width: 16),
            _buildDetailItem(
              Icons.info_outline_rounded,
              paiement.statutFormate,
              'Statut',
              isDarkMode,
              color: _getStatutColor(paiement.statut),
            ),
          ],
        ),
        if (paiement.referenceTransaction != null &&
            paiement.referenceTransaction!.isNotEmpty) ...[
          SizedBox(height: 12),
          _buildDetailItem(
            Icons.receipt_long_rounded,
            paiement.referenceTransaction!,
            'Référence de transaction',
            isDarkMode,
          ),
        ],
        if (paiement.notes != null && paiement.notes!.isNotEmpty) ...[
          SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.getSurfaceColor(isDarkMode),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.note_alt_outlined,
                        size: 16,
                        color: AppColors.getTextColor(isDarkMode, type: TextType.secondary)),
                    SizedBox(width: 6),
                    Text(
                      'Notes',
                      style: TextStyle(
                        color: AppColors.getTextColor(isDarkMode, type: TextType.secondary),
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 6),
                Text(
                  paiement.notes!,
                  style: TextStyle(
                    color: AppColors.getTextColor(isDarkMode),
                    fontSize: 14,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildDetailItem(IconData icon, String value, String label, bool isDarkMode,
      {Color? color}) {
    return Expanded(
      child: Row(
        children: [
          Container(
            padding: EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: (color ?? AppColors.primary).withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, size: 16, color: color ?? AppColors.primary),
          ),
          SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    color: AppColors.getTextColor(isDarkMode, type: TextType.tertiary),
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  value,
                  style: TextStyle(
                    color: color ?? AppColors.getTextColor(isDarkMode),
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Color _getStatutColor(StatutPaiement statut) {
    switch (statut) {
      case StatutPaiement.complete:
        return AppColors.success;
      case StatutPaiement.enAttente:
        return AppColors.warning;
      case StatutPaiement.partiel:
        return AppColors.warning;
      case StatutPaiement.retard:
        return AppColors.error;
    }
  }

  IconData _getStatutIcon(StatutPaiement statut) {
    switch (statut) {
      case StatutPaiement.complete:
        return Icons.check_circle_rounded;
      case StatutPaiement.enAttente:
        return Icons.pending_rounded;
      case StatutPaiement.partiel:
        return Icons.pie_chart_rounded;
      case StatutPaiement.retard:
        return Icons.warning_rounded;
    }
  }

  List<int> _getAnnees() {
    final paiementState = ref.read(paiementProvider);
    final paiements = paiementState.maybeWhen(
      data: (paiements) => paiements,
      orElse: () => <Paiement>[],
    );

    final annees = paiements.map((p) => p.annee).toSet().toList();
    annees.sort((a, b) => b.compareTo(a));
    return annees.isEmpty ? [DateTime.now().year] : annees;
  }
}
