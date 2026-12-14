import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import '../firebase_options.dart';
import '../models/app_user.dart';
import '../utils/constants.dart';
import 'audit_service.dart';

class AuthService extends ChangeNotifier {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  static const String _usersCollection = 'users';

  User? _user;
  AppUser? _appUser;
  bool _isLoading = false;
  bool _isProfileLoaded = false;
  String? _errorMessage;

  StreamSubscription<User?>? _authSub;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _userDocSub;

  // Getters
  User? get user => _user;
  AppUser? get appUser => _appUser;
  bool get isLoading => _isLoading;
  bool get isProfileLoaded => _isProfileLoaded;
  String? get errorMessage => _errorMessage;
  bool get isAuthenticated => _user != null;

  UserRole get userRole {
    if (AppConstants.isSuperAdminEmail(_user?.email)) {
      return UserRole.superAdmin;
    }
    return _appUser?.role ?? UserRole.membre;
  }

  bool get isAccountActive {
    if (AppConstants.isSuperAdminEmail(_user?.email)) {
      return true;
    }
    return _appUser?.actif ?? true;
  }

  bool get canWrite => isAuthenticated && isAccountActive && userRole.canWrite;
  bool get isSuperAdmin =>
      isAuthenticated && isAccountActive && userRole.isSuperAdmin;
  bool get isReadOnly => !canWrite;
  bool get canViewAuditLog =>
      isAuthenticated && isAccountActive && userRole.canViewAuditLog;

  AuthService() {
    _authSub = _auth.authStateChanges().listen(_onAuthStateChanged);
  }

  @override
  void dispose() {
    _authSub?.cancel();
    _userDocSub?.cancel();
    super.dispose();
  }

  void _onAuthStateChanged(User? user) {
    _user = user;
    _userDocSub?.cancel();
    _userDocSub = null;

    if (user == null) {
      _appUser = null;
      _isProfileLoaded = false;
      notifyListeners();
      return;
    }

    _isProfileLoaded = false;
    notifyListeners();

    _userDocSub = _firestore
        .collection(_usersCollection)
        .doc(user.uid)
        .snapshots()
        .listen(
      (snapshot) async {
        if (!snapshot.exists) {
          await _createUserDocument(user);
          return;
        }

        final loaded = AppUser.fromFirestore(snapshot);
        if (AppConstants.isSuperAdminEmail(user.email) &&
            (loaded.role != UserRole.superAdmin || !loaded.actif)) {
          await _firestore.collection(_usersCollection).doc(user.uid).update({
            'role': UserRole.superAdmin.firestoreValue,
            'actif': true,
            'updatedAt': FieldValue.serverTimestamp(),
          });
          return;
        }

        _appUser = loaded;
        _isProfileLoaded = true;
        notifyListeners();
      },
      onError: (Object error) {
        debugPrint('Erreur écoute profil utilisateur: $error');
        final fallbackRole = AppConstants.isSuperAdminEmail(user.email)
            ? UserRole.superAdmin
            : UserRole.membre;
        _appUser = AppUser(
          uid: user.uid,
          email: user.email ?? '',
          nom: user.displayName ?? '',
          role: fallbackRole,
          actif: true,
          createdAt: DateTime.now(),
        );
        _isProfileLoaded = true;
        notifyListeners();
      },
    );
  }

  Future<void> _createUserDocument(User user) async {
    final role = AppConstants.isSuperAdminEmail(user.email)
        ? UserRole.superAdmin
        : UserRole.membre;

    try {
      await _firestore.collection(_usersCollection).doc(user.uid).set({
        'email': user.email ?? '',
        'nom': user.displayName ?? '',
        'role': role.firestoreValue,
        'actif': true,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('Erreur création profil Firestore: $e');
      _appUser = AppUser(
        uid: user.uid,
        email: user.email ?? '',
        nom: user.displayName ?? '',
        role: role,
        actif: true,
        createdAt: DateTime.now(),
      );
      _isProfileLoaded = true;
      notifyListeners();
    }
  }

  // Connexion avec email et mot de passe
  Future<bool> signInWithEmailAndPassword(String email, String password) async {
    _setLoading(true);
    _clearError();

    try {
      await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      await AuditService.log('Connexion');
      return true;
    } on FirebaseAuthException catch (e) {
      _setError(_getErrorMessage(e.code));
      return false;
    } catch (e) {
      _setError('Une erreur est survenue: ${e.toString()}');
      return false;
    } finally {
      _setLoading(false);
    }
  }

  // Création de compte publique (rôle Membre lecture seule par défaut)
  Future<bool> createUserWithEmailAndPassword(
      String email, String password) async {
    _setLoading(true);
    _clearError();

    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      if (credential.user != null) {
        await _createUserDocument(credential.user!);
      }
      return true;
    } on FirebaseAuthException catch (e) {
      _setError(_getErrorMessage(e.code));
      return false;
    } catch (e) {
      _setError('Une erreur est survenue: ${e.toString()}');
      return false;
    } finally {
      _setLoading(false);
    }
  }

  // Flux des utilisateurs (Super Admin)
  Stream<List<AppUser>> streamUsers() {
    return _firestore
        .collection(_usersCollection)
        .orderBy('email')
        .snapshots()
        .map((snapshot) => snapshot.docs.map(AppUser.fromFirestore).toList());
  }

  // Création d'un compte avec rôle choisi par le Super Admin (sans déconnecter l'admin)
  Future<String?> createUserAccountByAdmin({
    required String email,
    required String password,
    String nom = '',
    required UserRole role,
  }) async {
    if (!isSuperAdmin) {
      return 'Action réservée au Super Admin.';
    }

    FirebaseApp? secondaryApp;
    try {
      final appName = 'user_creation_${DateTime.now().millisecondsSinceEpoch}';
      secondaryApp = await Firebase.initializeApp(
        name: appName,
        options: DefaultFirebaseOptions.currentPlatform,
      );
      final secondaryAuth = FirebaseAuth.instanceFor(app: secondaryApp);
      final credential = await secondaryAuth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final newUser = credential.user;
      if (newUser != null) {
        await _firestore.collection(_usersCollection).doc(newUser.uid).set({
          'email': email.trim(),
          'nom': nom.trim(),
          'role': role.firestoreValue,
          'actif': true,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
        await secondaryAuth.signOut();
        await AuditService.log('Création de compte utilisateur',
            cible: '${email.trim()} (${role.label})');
      }
      return null;
    } on FirebaseAuthException catch (e) {
      return _getErrorMessage(e.code);
    } catch (e) {
      return 'Erreur lors de la création du compte: ${e.toString()}';
    } finally {
      if (secondaryApp != null) {
        await secondaryApp.delete();
      }
    }
  }

  // Modifier le rôle d'un utilisateur (Super Admin)
  Future<void> updateUserRole(String uid, UserRole role) async {
    if (!isSuperAdmin) return;
    await _firestore.collection(_usersCollection).doc(uid).update({
      'role': role.firestoreValue,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    await AuditService.log('Changement de rôle utilisateur',
        cible: '$uid → ${role.label}');
  }

  // Activer / désactiver un compte (Super Admin)
  Future<void> setUserActive(String uid, bool actif) async {
    if (!isSuperAdmin) return;
    await _firestore.collection(_usersCollection).doc(uid).update({
      'actif': actif,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    await AuditService.log(
        actif
            ? 'Activation de compte utilisateur'
            : 'Désactivation de compte utilisateur',
        cible: uid);
  }

  // Déconnexion
  Future<void> signOut() async {
    try {
      // Journaliser avant la déconnexion : après, il n'y a plus d'utilisateur
      // courant pour signer l'entrée.
      await AuditService.log('Déconnexion');
      await _auth.signOut();
    } catch (e) {
      _setError('Erreur lors de la déconnexion: ${e.toString()}');
    }
  }

  // Réinitialisation du mot de passe
  Future<bool> resetPassword(String email) async {
    _setLoading(true);
    _clearError();

    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
      return true;
    } on FirebaseAuthException catch (e) {
      _setError(_getErrorMessage(e.code));
      return false;
    } catch (e) {
      _setError('Une erreur est survenue: ${e.toString()}');
      return false;
    } finally {
      _setLoading(false);
    }
  }

  // Obtenir l'utilisateur actuel
  User? get currentUser => _auth.currentUser;

  // Vérifier si l'email est vérifié
  bool get isEmailVerified => _user?.emailVerified ?? false;

  // Envoyer l'email de vérification
  Future<bool> sendEmailVerification() async {
    try {
      await _user?.sendEmailVerification();
      return true;
    } catch (e) {
      _setError(
          'Erreur lors de l\'envoi de l\'email de vérification: ${e.toString()}');
      return false;
    }
  }

  // Méthodes privées pour gérer l'état
  void _setLoading(bool loading) {
    _isLoading = loading;
    notifyListeners();
  }

  void _setError(String error) {
    _errorMessage = error;
    notifyListeners();
  }

  void _clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  // Méthode publique pour effacer l'erreur
  void clearError() {
    _clearError();
  }

  // Obtenir les messages d'erreur en français
  String _getErrorMessage(String code) {
    switch (code) {
      case 'weak-password':
        return 'Le mot de passe est trop faible.';
      case 'email-already-in-use':
        return 'Cet email est déjà utilisé.';
      case 'user-not-found':
        return 'Utilisateur non trouvé.';
      case 'wrong-password':
        return 'Mot de passe incorrect.';
      case 'invalid-email':
        return 'Email invalide.';
      case 'user-disabled':
        return 'Ce compte a été désactivé.';
      case 'too-many-requests':
        return 'Trop de tentatives. Veuillez réessayer plus tard.';
      case 'operation-not-allowed':
        return 'Opération non autorisée.';
      case 'network-request-failed':
        return 'Erreur réseau. Vérifiez votre connexion.';
      default:
        return 'Une erreur est survenue: $code';
    }
  }
}
