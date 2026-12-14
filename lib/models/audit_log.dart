import 'package:cloud_firestore/cloud_firestore.dart';

/// Une entrée de la piste d'audit : qui a fait quoi, et quand.
class AuditLog {
  final String id;
  final String uid;
  final String userEmail;
  final String userNom;
  final String action;
  final String? cible;
  final DateTime dateAction;

  const AuditLog({
    required this.id,
    required this.uid,
    required this.userEmail,
    this.userNom = '',
    required this.action,
    this.cible,
    required this.dateAction,
  });

  String get auteurFormate => userNom.isNotEmpty ? userNom : userEmail;

  Map<String, dynamic> toFirebaseMap() {
    return {
      'uid': uid,
      'userEmail': userEmail,
      'userNom': userNom,
      'action': action,
      'cible': cible,
      'dateAction': Timestamp.fromDate(dateAction),
    };
  }

  factory AuditLog.fromFirebaseMap(
      Map<String, dynamic> map, String documentId) {
    final dateRaw = map['dateAction'];
    return AuditLog(
      id: documentId,
      uid: (map['uid'] as String?) ?? '',
      userEmail: (map['userEmail'] as String?) ?? '',
      userNom: (map['userNom'] as String?) ?? '',
      action: (map['action'] as String?) ?? '',
      cible: map['cible'] as String?,
      dateAction: dateRaw is Timestamp ? dateRaw.toDate() : DateTime.now(),
    );
  }
}
