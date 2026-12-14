import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/adherent.dart';
import '../services/firebase_service.dart';
import '../services/audit_service.dart';

class AdherentNotifier extends StateNotifier<AsyncValue<List<Adherent>>> {
  AdherentNotifier() : super(const AsyncValue.loading()) {
    // Charger les adhérents automatiquement à la création
    loadAdherents();
  }

  Future<void> loadAdherents() async {
    try {
      state = const AsyncValue.loading();
      final adherents = await FirebaseService.getAllAdherents();
      state = AsyncValue.data(adherents);
    } catch (error, stackTrace) {
      state = AsyncValue.error(error, stackTrace);
    }
  }

  Future<void> addAdherent(Adherent adherent) async {
    try {
      await FirebaseService.insertAdherent(adherent);
      await AuditService.log('Création d\'un adhérent',
          cible: adherent.nomComplet);
      final courants = state.value;
      if (courants == null) {
        await loadAdherents();
        return;
      }
      final maj = [...courants, adherent]..sort((a, b) {
          final cmp = a.nom.compareTo(b.nom);
          return cmp != 0 ? cmp : a.prenom.compareTo(b.prenom);
        });
      state = AsyncValue.data(maj);
    } catch (error, stackTrace) {
      state = AsyncValue.error(error, stackTrace);
    }
  }

  Future<void> updateAdherent(Adherent adherent) async {
    try {
      await FirebaseService.updateAdherent(adherent);
      await AuditService.log('Modification d\'un adhérent',
          cible: adherent.nomComplet);
      final courants = state.value;
      if (courants == null) {
        await loadAdherents();
        return;
      }
      state = AsyncValue.data([
        for (final a in courants) a.id == adherent.id ? adherent : a,
      ]);
    } catch (error, stackTrace) {
      state = AsyncValue.error(error, stackTrace);
    }
  }

  Future<void> deleteAdherent(String id) async {
    try {
      final nomCible = state.value
          ?.firstWhere((a) => a.id == id,
              orElse: () => Adherent(nom: id, prenom: '', telephone: ''))
          .nomComplet;
      await FirebaseService.deleteAdherent(id);
      await AuditService.log('Suppression d\'un adhérent', cible: nomCible);
      final courants = state.value;
      if (courants == null) {
        await loadAdherents();
        return;
      }
      state = AsyncValue.data(courants.where((a) => a.id != id).toList());
    } catch (error, stackTrace) {
      state = AsyncValue.error(error, stackTrace);
    }
  }

  Future<Adherent?> getAdherentById(String id) async {
    try {
      return await FirebaseService.getAdherentById(id);
    } catch (error) {
      return null;
    }
  }

  List<Adherent> getAdherentsActifs() {
    return state.value?.where((a) => a.estActif).toList() ?? [];
  }

  Future<void> clearAllData() async {
    try {
      state = const AsyncValue.loading();

      // Vider toutes les collections dans l'ordre
      await FirebaseService.clearAllFinancialData();
      await AuditService.log('Suppression de toutes les données financières');

      // Recharger la liste
      await loadAdherents();
    } catch (error, stackTrace) {
      state = AsyncValue.error(error, stackTrace);
    }
  }

  Future<void> resetWithNewAdherents(List<Adherent> newAdherents) async {
    try {
      state = const AsyncValue.loading();

      // Vider tous les adhérents existants
      await FirebaseService.clearAllAdherents();

      // Insérer les nouveaux adhérents
      await FirebaseService.insertMultipleAdherents(newAdherents);
      await AuditService.log('Réinitialisation des adhérents',
          cible: '${newAdherents.length} adhérent(s) importé(s)');

      // Recharger la liste
      await loadAdherents();
    } catch (error, stackTrace) {
      state = AsyncValue.error(error, stackTrace);
    }
  }

  List<Adherent> searchAdherents(String query) {
    if (query.isEmpty) return state.value ?? [];

    final lowerQuery = query.toLowerCase();
    return state.value
            ?.where((adherent) =>
                adherent.nom.toLowerCase().contains(lowerQuery) ||
                adherent.prenom.toLowerCase().contains(lowerQuery) ||
                adherent.telephone.contains(query) ||
                adherent.email.toLowerCase().contains(lowerQuery))
            .toList() ??
        [];
  }
}

final adherentProvider =
    StateNotifierProvider<AdherentNotifier, AsyncValue<List<Adherent>>>((ref) {
  final notifier = AdherentNotifier();
  // Charger les adhérents automatiquement au démarrage
  Future.microtask(() => notifier.loadAdherents());
  return notifier;
});

final adherentsActifsProvider = Provider<List<Adherent>>((ref) {
  return ref.watch(adherentProvider).maybeWhen(
        data: (adherents) => adherents.where((a) => a.estActif).toList(),
        orElse: () => [],
      );
});
