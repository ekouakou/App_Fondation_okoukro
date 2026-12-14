import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/rapport.dart';

/// État de l'interface de l'écran Rapports, partagé avec l'AppBar globale
/// (voir main.dart) qui héberge désormais la recherche et les actions
/// (mode avancé/simple, filtre, rafraîchir) de cet écran.
final rapportsSearchQueryProvider = StateProvider<String>((ref) => '');
final rapportsAdvancedModeProvider = StateProvider<bool>((ref) => true);
final rapportsTypeFiltreProvider = StateProvider<TypeRapport?>((ref) => null);
final rapportsAdherentFiltreProvider = StateProvider<String?>((ref) => null);
final rapportsDateDebutFiltreProvider = StateProvider<DateTime?>((ref) => null);
final rapportsDateFinFiltreProvider = StateProvider<DateTime?>((ref) => null);
