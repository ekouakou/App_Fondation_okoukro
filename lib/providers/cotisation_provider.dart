import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/cotisation.dart';
import '../services/firebase_service.dart';
import '../services/audit_service.dart';

class CotisationNotifier extends StateNotifier<AsyncValue<List<Cotisation>>> {
  CotisationNotifier() : super(const AsyncValue.loading()) {
    // Charger les cotisations automatiquement à la création
    loadCotisations();
  }

  Future<void> loadCotisations() async {
    try {
      state = const AsyncValue.loading();
      final cotisations = await FirebaseService.getAllCotisations();
      state = AsyncValue.data(cotisations);
    } catch (error, stackTrace) {
      state = AsyncValue.error(error, stackTrace);
    }
  }

  Future<void> addCotisation(Cotisation cotisation) async {
    try {
      await FirebaseService.insertCotisation(cotisation);
      await AuditService.log('Création d\'une cotisation',
          cible: 'adhérent ${cotisation.adherentId} · ${cotisation.annee}');
      final courantes = state.value;
      if (courantes == null) {
        await loadCotisations();
        return;
      }
      final maj = [...courantes, cotisation]
        ..sort((a, b) => b.annee.compareTo(a.annee));
      state = AsyncValue.data(maj);
    } catch (error, stackTrace) {
      state = AsyncValue.error(error, stackTrace);
    }
  }

  Future<void> updateCotisation(Cotisation cotisation) async {
    try {
      await FirebaseService.updateCotisation(cotisation);
      await AuditService.log('Modification d\'une cotisation',
          cible: 'adhérent ${cotisation.adherentId} · ${cotisation.annee}');
      final courantes = state.value;
      if (courantes == null) {
        await loadCotisations();
        return;
      }
      state = AsyncValue.data([
        for (final c in courantes) c.id == cotisation.id ? cotisation : c,
      ]);
    } catch (error, stackTrace) {
      state = AsyncValue.error(error, stackTrace);
    }
  }

  Future<void> deleteCotisation(String cotisationId) async {
    try {
      final courantesAvant = state.value ?? [];
      Cotisation? cotisationCible;
      for (final c in courantesAvant) {
        if (c.id == cotisationId) {
          cotisationCible = c;
          break;
        }
      }
      await FirebaseService.deleteCotisation(cotisationId);
      await AuditService.log(
        'Annulation d\'une cotisation',
        cible: cotisationCible != null
            ? 'adhérent ${cotisationCible.adherentId} · ${cotisationCible.annee}'
            : null,
      );
      final courantes = state.value;
      if (courantes == null) {
        await loadCotisations();
        return;
      }
      state = AsyncValue.data(
          courantes.where((c) => c.id != cotisationId).toList());
    } catch (error, stackTrace) {
      state = AsyncValue.error(error, stackTrace);
    }
  }

  Future<Cotisation?> getCotisationByAdherentAnnee(
      String adherentId, int annee) async {
    try {
      return await FirebaseService.getCotisationByAdherentAnnee(
          adherentId, annee);
    } catch (error) {
      return null;
    }
  }

  Future<List<Cotisation>> getCotisationsByAdherent(String adherentId) async {
    try {
      return await FirebaseService.getCotisationsByAdherent(adherentId);
    } catch (error) {
      return [];
    }
  }

  List<Cotisation> getCotisationsByAnnee(int annee) {
    return state.value?.where((c) => c.annee == annee).toList() ?? [];
  }

  List<Cotisation> getCotisationsByAdherentSync(String adherentId) {
    return state.value?.where((c) => c.adherentId == adherentId).toList() ?? [];
  }

  Future<void> augmenterCotisation({
    required String adherentId,
    required int annee,
    required int nouveauMontant,
    String? motif,
  }) async {
    try {
      final cotisationExistante =
          await getCotisationByAdherentAnnee(adherentId, annee);

      if (cotisationExistante != null) {
        final cotisationMaj = cotisationExistante.copyWith(
          montantAnnuel: nouveauMontant,
          dateModification: DateTime.now(),
          motifModification: motif ?? 'Augmentation de cotisation',
        );
        await updateCotisation(cotisationMaj);
      } else {
        final nouvelleCotisation = Cotisation(
          adherentId: adherentId,
          montantAnnuel: nouveauMontant,
          annee: annee,
          motifModification: motif ?? 'Nouvelle cotisation',
        );
        await addCotisation(nouvelleCotisation);
      }
    } catch (error, stackTrace) {
      state = AsyncValue.error(error, stackTrace);
    }
  }

  Map<int, int> getTotalCotisationsParAnnee() {
    final Map<int, int> totaux = {};
    for (var cotisation in state.value ?? []) {
      totaux[cotisation.annee] =
          (totaux[cotisation.annee] ?? 0) + cotisation.montantAnnuel as int;
    }
    return totaux;
  }

  Future<void> ajouterCotisationGlobale(int annee,
      {int? montantPersonnalise}) async {
    try {
      // Récupérer tous les adhérents
      final adherents = await FirebaseService.getAllAdherents();

      // Récupérer toutes les cotisations existantes pour cette année
      final cotisationsExistantes = await FirebaseService.getAllCotisations();
      final cotisationsAnnee =
          cotisationsExistantes.where((c) => c.annee == annee).toList();

      // Créer un Set des adherentId qui ont déjà une cotisation pour cette année
      final adherentIdsAvecCotisation =
          cotisationsAnnee.map((c) => c.adherentId).toSet();

      // Filtrer les adhérents actifs qui n'ont pas encore de cotisation pour
      // cette année (pas de cotisation créée pour un compte désactivé).
      final adherentsSansCotisation = adherents
          .where((a) => a.estActif && !adherentIdsAvecCotisation.contains(a.id))
          .toList();

      if (adherentsSansCotisation.isEmpty) {
        throw Exception(
            'Tous les adhérents ont déjà une cotisation pour l\'année $annee');
      }

      // Créer les cotisations pour les adhérents concernés
      final nouvellesCotisations = adherentsSansCotisation.map((adherent) {
        return Cotisation(
          adherentId: adherent.id,
          montantAnnuel:
              montantPersonnalise ?? adherent.montantAnnuelContribution,
          annee: annee,
          motifModification: 'Cotisation globale - $annee',
        );
      }).toList();

      // Insérer toutes les cotisations en batch
      await FirebaseService.insertMultipleCotisations(nouvellesCotisations);
      await AuditService.log('Création globale de cotisations',
          cible: '$annee · ${nouvellesCotisations.length} adhérent(s)');

      // Recharger les cotisations
      await loadCotisations();
    } catch (error, stackTrace) {
      state = AsyncValue.error(error, stackTrace);
    }
  }

  /// Annule (supprime) en masse toutes les cotisations non payées d'une
  /// année donnée. Comme pour l'annulation individuelle, une cotisation
  /// ayant déjà un paiement enregistré n'est jamais touchée.
  /// Retourne le nombre de cotisations annulées et le nombre ignorées
  /// (car déjà payées, au moins partiellement).
  Future<({int annulees, int ignorees})> annulerCotisationsGlobales(
      int annee) async {
    final courantes = state.value ?? await _attendreChargement();
    final cotisationsAnnee = courantes.where((c) => c.annee == annee).toList();
    final aAnnuler = cotisationsAnnee.where((c) => c.montantPaye == 0).toList();
    final ignorees = cotisationsAnnee.length - aAnnuler.length;

    if (aAnnuler.isEmpty) {
      return (annulees: 0, ignorees: ignorees);
    }

    await Future.wait(
      aAnnuler.map((c) => FirebaseService.deleteCotisation(c.id)),
    );
    await AuditService.log('Annulation globale de cotisations',
        cible: '$annee · ${aAnnuler.length} annulée(s), $ignorees ignorée(s)');

    final idsSupprimes = aAnnuler.map((c) => c.id).toSet();
    final apresSuppression = state.value;
    if (apresSuppression != null) {
      state = AsyncValue.data(
        apresSuppression.where((c) => !idsSupprimes.contains(c.id)).toList(),
      );
    } else {
      await loadCotisations();
    }

    return (annulees: aAnnuler.length, ignorees: ignorees);
  }

  Future<List<Cotisation>> _attendreChargement() async {
    await loadCotisations();
    return state.value ?? [];
  }

  Future<void> clearAllCotisations() async {
    try {
      state = const AsyncValue.loading();
      await FirebaseService.clearAllCotisations();
      await loadCotisations();
    } catch (error, stackTrace) {
      state = AsyncValue.error(error, stackTrace);
    }
  }

  int getTotalCotisationsAnnee(int annee) {
    return getCotisationsByAnnee(annee)
        .fold(0, (sum, cotisation) => sum + cotisation.montantAnnuel as int);
  }
}

final cotisationProvider =
    StateNotifierProvider<CotisationNotifier, AsyncValue<List<Cotisation>>>(
        (ref) {
  final notifier = CotisationNotifier();
  // Charger les cotisations automatiquement au démarrage
  Future.microtask(() => notifier.loadCotisations());
  return notifier;
});

final cotisationsAnneeProvider = Provider.family<int, int>((ref, annee) {
  return ref.watch(cotisationProvider).maybeWhen(
        data: (cotisations) => cotisations
            .where((c) => c.annee == annee)
            .fold(0, (sum, c) => sum + c.montantAnnuel),
        orElse: () => 0,
      );
});
