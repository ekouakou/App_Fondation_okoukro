import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import '../models/audit_log.dart';

/// Piste d'audit : trace les actions des utilisateurs dans l'application.
/// Réservée en lecture au Super Admin et à l'Administrateur (voir
/// firestore.rules), mais toute action écrit sa propre entrée.
class AuditService {
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  static const String _collection = 'audit_logs';

  /// Enregistre une action. Ne doit jamais faire échouer l'action
  /// métier qui vient de réussir : les erreurs sont avalées ici.
  static Future<void> log(String action, {String? cible}) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;

      final entry = AuditLog(
        id: '',
        uid: user.uid,
        userEmail: user.email ?? '',
        userNom: user.displayName ?? '',
        action: action,
        cible: cible,
        dateAction: DateTime.now(),
      );

      await _firestore.collection(_collection).add(entry.toFirebaseMap());
    } catch (e) {
      debugPrint('Erreur lors de l\'enregistrement de la piste d\'audit: $e');
    }
  }

  /// Charge une page de la piste d'audit, la plus récente en premier.
  /// Pagination dès le départ : cette collection grandit en continu.
  static Future<({List<AuditLog> entries, DocumentSnapshot? dernierDoc})>
      getLogs({
    int limite = 50,
    DocumentSnapshot? apres,
  }) async {
    try {
      Query query = _firestore
          .collection(_collection)
          .orderBy('dateAction', descending: true)
          .limit(limite);

      if (apres != null) {
        query = query.startAfterDocument(apres);
      }

      final snapshot = await query.get();
      final entries = snapshot.docs
          .map((doc) => AuditLog.fromFirebaseMap(
              doc.data() as Map<String, dynamic>, doc.id))
          .toList();

      return (
        entries: entries,
        dernierDoc: snapshot.docs.isNotEmpty ? snapshot.docs.last : null,
      );
    } catch (e) {
      throw Exception(
          'Erreur lors de la récupération de la piste d\'audit: $e');
    }
  }
}
