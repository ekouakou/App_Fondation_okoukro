import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/audit_log.dart';
import '../services/audit_service.dart';
import '../config/app_colors.dart';
import '../services/theme_service.dart';
import '../widgets/custom_sliver_app_bar.dart';
import '../widgets/rounded_content_scaffold.dart';

/// Piste d'audit : historique des actions des utilisateurs dans l'application.
/// Accessible uniquement à l'Administrateur et au Super Admin
/// (voir AuthService.canViewAuditLog et firestore.rules).
class AuditLogScreen extends StatefulWidget {
  const AuditLogScreen({super.key});

  @override
  State<AuditLogScreen> createState() => _AuditLogScreenState();
}

class _AuditLogScreenState extends State<AuditLogScreen> {
  final ThemeService _themeService = ThemeService();
  final List<AuditLog> _entries = [];
  DocumentSnapshot? _dernierDoc;
  bool _isLoading = true;
  bool _isLoadingMore = false;
  bool _hasMore = true;
  String? _erreur;

  @override
  void initState() {
    super.initState();
    _chargerPremierePage();
  }

  Future<void> _chargerPremierePage() async {
    setState(() {
      _isLoading = true;
      _erreur = null;
    });
    try {
      final resultat = await AuditService.getLogs();
      if (!mounted) return;
      setState(() {
        _entries
          ..clear()
          ..addAll(resultat.entries);
        _dernierDoc = resultat.dernierDoc;
        _hasMore = resultat.entries.length >= 50;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _erreur = e.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _chargerPageSuivante() async {
    if (_isLoadingMore || !_hasMore || _dernierDoc == null) return;
    setState(() => _isLoadingMore = true);
    try {
      final resultat = await AuditService.getLogs(apres: _dernierDoc);
      if (!mounted) return;
      setState(() {
        _entries.addAll(resultat.entries);
        _dernierDoc = resultat.dernierDoc;
        _hasMore = resultat.entries.length >= 50;
        _isLoadingMore = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoadingMore = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erreur: $e'), backgroundColor: Colors.red),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = _themeService.isDarkMode;

    return RoundedContentScaffold(
      appBar: CustomSliverAppBar(
        title: 'Piste d\'audit',
        isSliver: false,
        useDynamicBackground: true,
        actions: [
          AppBarIconButton(
            icon: Icons.refresh,
            iconColor: Colors.white,
            hasCustomBg: true,
            onTap: _chargerPremierePage,
          ),
        ],
      ),
      body: _buildBody(isDarkMode),
    );
  }

  Widget _buildBody(bool isDarkMode) {
    if (_isLoading) {
      return Center(child: CircularProgressIndicator());
    }

    if (_erreur != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.error_outline, size: 48, color: Colors.red),
              SizedBox(height: 12),
              Text('Erreur: $_erreur', textAlign: TextAlign.center),
              SizedBox(height: 16),
              ElevatedButton(
                onPressed: _chargerPremierePage,
                child: Text('Réessayer'),
              ),
            ],
          ),
        ),
      );
    }

    if (_entries.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.history, size: 48, color: Colors.grey),
              SizedBox(height: 12),
              Text('Aucune action enregistrée pour le moment.'),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _chargerPremierePage,
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: _entries.length + 1,
        separatorBuilder: (_, __) => SizedBox(height: 8),
        itemBuilder: (context, index) {
          if (index == _entries.length) {
            return _buildPiedDeListe();
          }
          return _buildEntreeCard(_entries[index], isDarkMode);
        },
      ),
    );
  }

  Widget _buildPiedDeListe() {
    if (!_hasMore) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Center(
          child: Text(
            'Fin de l\'historique',
            style: TextStyle(color: Colors.grey, fontSize: 12.5),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Center(
        child: _isLoadingMore
            ? SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : OutlinedButton(
                onPressed: _chargerPageSuivante,
                child: Text('Charger plus'),
              ),
      ),
    );
  }

  Widget _buildEntreeCard(AuditLog entree, bool isDarkMode) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.getSurfaceColor(isDarkMode),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.getBorderColor(isDarkMode)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.primary.withOpacity(0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child:
                Icon(Icons.history_rounded, size: 16, color: AppColors.primary),
          ),
          SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entree.action,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13.5,
                    color: AppColors.getTextColor(isDarkMode),
                  ),
                ),
                if (entree.cible != null && entree.cible!.isNotEmpty) ...[
                  SizedBox(height: 2),
                  Text(
                    entree.cible!,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: AppColors.getTextColor(isDarkMode,
                          type: TextType.secondary),
                    ),
                  ),
                ],
                SizedBox(height: 6),
                Text(
                  '${entree.auteurFormate} · ${DateFormat('dd/MM/yyyy à HH:mm').format(entree.dateAction)}',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: AppColors.getTextColor(isDarkMode,
                        type: TextType.tertiary),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
