import 'package:cloud_firestore/cloud_firestore.dart';

enum UserRole {
  membre,
  saisie,
  administrateur,
  superAdmin,
}

extension UserRoleX on UserRole {
  String get firestoreValue {
    switch (this) {
      case UserRole.membre:
        return 'membre';
      case UserRole.saisie:
        return 'saisie';
      case UserRole.administrateur:
        return 'administrateur';
      case UserRole.superAdmin:
        return 'super_admin';
    }
  }

  String get label {
    switch (this) {
      case UserRole.membre:
        return 'Membre (Consultation)';
      case UserRole.saisie:
        return 'Opérateur de saisie';
      case UserRole.administrateur:
        return 'Administrateur';
      case UserRole.superAdmin:
        return 'Super Admin';
    }
  }

  String get shortLabel {
    switch (this) {
      case UserRole.membre:
        return 'Consultation';
      case UserRole.saisie:
        return 'Saisie';
      case UserRole.administrateur:
        return 'Administrateur';
      case UserRole.superAdmin:
        return 'Super Admin';
    }
  }

  String get description {
    switch (this) {
      case UserRole.membre:
        return 'Consultation uniquement : aucune création, modification, paiement ou suppression.';
      case UserRole.saisie:
        return 'Peut ajouter, modifier et enregistrer des paiements (sans suppression ni gestion des comptes).';
      case UserRole.administrateur:
        return 'Mêmes droits que l\'opérateur de saisie, avec en plus la consultation de la piste d\'audit.';
      case UserRole.superAdmin:
        return 'Accès complet : saisie, suppression, gestion des données et gestion des utilisateurs.';
    }
  }

  bool get canWrite =>
      this == UserRole.saisie ||
      this == UserRole.administrateur ||
      this == UserRole.superAdmin;
  bool get isSuperAdmin => this == UserRole.superAdmin;
  bool get isReadOnly => this == UserRole.membre;
  bool get canViewAuditLog =>
      this == UserRole.administrateur || this == UserRole.superAdmin;

  static UserRole fromString(String? value) {
    switch (value) {
      case 'super_admin':
        return UserRole.superAdmin;
      case 'administrateur':
        return UserRole.administrateur;
      case 'saisie':
        return UserRole.saisie;
      case 'membre':
      default:
        return UserRole.membre;
    }
  }
}

class AppUser {
  final String uid;
  final String email;
  final String nom;
  final UserRole role;
  final bool actif;
  final DateTime createdAt;
  final DateTime? updatedAt;

  const AppUser({
    required this.uid,
    required this.email,
    this.nom = '',
    required this.role,
    this.actif = true,
    required this.createdAt,
    this.updatedAt,
  });

  factory AppUser.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? <String, dynamic>{};
    return AppUser.fromMap(doc.id, data);
  }

  factory AppUser.fromMap(String uid, Map<String, dynamic> data) {
    final createdTs = data['createdAt'];
    final updatedTs = data['updatedAt'];

    return AppUser(
      uid: uid,
      email: (data['email'] as String?) ?? '',
      nom: (data['nom'] as String?) ?? '',
      role: UserRoleX.fromString(data['role'] as String?),
      actif: (data['actif'] as bool?) ?? true,
      createdAt: createdTs is Timestamp ? createdTs.toDate() : DateTime.now(),
      updatedAt: updatedTs is Timestamp ? updatedTs.toDate() : null,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'email': email,
      'nom': nom,
      'role': role.firestoreValue,
      'actif': actif,
      'createdAt': Timestamp.fromDate(createdAt),
      if (updatedAt != null) 'updatedAt': Timestamp.fromDate(updatedAt!),
    };
  }

  AppUser copyWith({
    String? email,
    String? nom,
    UserRole? role,
    bool? actif,
    DateTime? updatedAt,
  }) {
    return AppUser(
      uid: uid,
      email: email ?? this.email,
      nom: nom ?? this.nom,
      role: role ?? this.role,
      actif: actif ?? this.actif,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
