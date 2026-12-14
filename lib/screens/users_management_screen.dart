import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../config/app_colors.dart';
import '../models/app_user.dart';
import '../services/auth_service.dart';
import '../utils/constants.dart';
import '../widgets/custom_sliver_app_bar.dart';
import '../widgets/rounded_content_scaffold.dart';

class UsersManagementScreen extends StatefulWidget {
  const UsersManagementScreen({super.key});

  @override
  State<UsersManagementScreen> createState() => _UsersManagementScreenState();
}

class _UsersManagementScreenState extends State<UsersManagementScreen> {
  @override
  Widget build(BuildContext context) {
    final authService = context.watch<AuthService>();
    final currentUid = authService.user?.uid;

    if (!authService.isSuperAdmin) {
      return RoundedContentScaffold(
        appBar: const CustomSliverAppBar(
          title: 'Gestion des utilisateurs',
          isSliver: false,
          useDynamicBackground: true,
        ),
        body: const Center(
          child: Text('Accès réservé au Super Admin.'),
        ),
      );
    }

    return RoundedContentScaffold(
      appBar: const CustomSliverAppBar(
        title: 'Gestion des utilisateurs',
        isSliver: false,
        useDynamicBackground: true,
      ),
      body: StreamBuilder<List<AppUser>>(
        stream: authService.streamUsers(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            final errorText = snapshot.error.toString();
            final isPermissionDenied = errorText.contains('permission-denied');
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      isPermissionDenied
                          ? Icons.lock_outline
                          : Icons.error_outline,
                      size: 48,
                      color: Colors.red,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      isPermissionDenied
                          ? 'Accès refusé par les règles Firestore'
                          : 'Erreur lors du chargement des utilisateurs',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      isPermissionDenied
                          ? 'Publiez le fichier firestore.rules dans Firebase Console → Firestore Database → Règles, puis réessayez.'
                          : errorText,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.grey.shade700),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton.icon(
                      onPressed: () => setState(() {}),
                      icon: const Icon(Icons.refresh),
                      label: const Text('Réessayer'),
                    ),
                  ],
                ),
              ),
            );
          }

          final users = snapshot.data ?? [];
          if (users.isEmpty) {
            return const Center(
              child: Text('Aucun utilisateur enregistré.'),
            );
          }

          final countSuperAdmin =
              users.where((u) => u.role == UserRole.superAdmin).length;
          final countAdministrateur =
              users.where((u) => u.role == UserRole.administrateur).length;
          final countSaisie =
              users.where((u) => u.role == UserRole.saisie).length;
          final countMembre =
              users.where((u) => u.role == UserRole.membre).length;

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Row(
                  children: [
                    _buildRoleSummaryChip(
                      'Super Admin',
                      countSuperAdmin,
                      Colors.deepPurple,
                    ),
                    const SizedBox(width: 8),
                    _buildRoleSummaryChip(
                      'Administrateur',
                      countAdministrateur,
                      Colors.indigo,
                    ),
                    const SizedBox(width: 8),
                    _buildRoleSummaryChip(
                      'Saisie',
                      countSaisie,
                      AppColors.primary,
                    ),
                    const SizedBox(width: 8),
                    _buildRoleSummaryChip(
                      'Membres',
                      countMembre,
                      Colors.teal,
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                  itemCount: users.length,
                  itemBuilder: (context, index) {
                    final user = users[index];
                    final isCurrentUser = user.uid == currentUid;
                    final isProtectedSuperAdmin =
                        AppConstants.isSuperAdminEmail(user.email);
                    final canEditUser =
                        !isCurrentUser && !isProtectedSuperAdmin;

                    return Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                CircleAvatar(
                                  backgroundColor:
                                      _roleColor(user.role).withOpacity(0.15),
                                  child: Icon(
                                    _roleIcon(user.role),
                                    color: _roleColor(user.role),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Flexible(
                                            child: Text(
                                              user.nom.isNotEmpty
                                                  ? user.nom
                                                  : user.email,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w700,
                                                fontSize: 15,
                                              ),
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                          if (isCurrentUser) ...[
                                            const SizedBox(width: 6),
                                            const Text(
                                              '(Vous)',
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: Colors.grey,
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                      if (user.nom.isNotEmpty)
                                        Text(
                                          user.email,
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            color: Colors.grey.shade600,
                                          ),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                    ],
                                  ),
                                ),
                                if (!user.actif)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.red.withOpacity(0.12),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: const Text(
                                      'Désactivé',
                                      style: TextStyle(
                                        color: Colors.red,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color:
                                        _roleColor(user.role).withOpacity(0.12),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    user.role.label,
                                    style: TextStyle(
                                      color: _roleColor(user.role),
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                if (canEditUser)
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      PopupMenuButton<UserRole>(
                                        tooltip: 'Changer le rôle',
                                        onSelected: (newRole) =>
                                            _updateRole(user, newRole),
                                        itemBuilder: (context) => UserRole
                                            .values
                                            .map(
                                              (r) => PopupMenuItem<UserRole>(
                                                value: r,
                                                child: Row(
                                                  children: [
                                                    Icon(
                                                      _roleIcon(r),
                                                      size: 18,
                                                      color: _roleColor(r),
                                                    ),
                                                    const SizedBox(width: 8),
                                                    Text(r.label),
                                                  ],
                                                ),
                                              ),
                                            )
                                            .toList(),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 6,
                                          ),
                                          decoration: BoxDecoration(
                                            border: Border.all(
                                              color: AppColors.primary
                                                  .withOpacity(0.4),
                                            ),
                                            borderRadius:
                                                BorderRadius.circular(8),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(
                                                Icons.manage_accounts_outlined,
                                                size: 16,
                                                color: AppColors.primary,
                                              ),
                                              const SizedBox(width: 4),
                                              Text(
                                                'Rôle',
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w600,
                                                  color: AppColors.primary,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      IconButton(
                                        tooltip: user.actif
                                            ? 'Désactiver le compte'
                                            : 'Activer le compte',
                                        icon: Icon(
                                          user.actif
                                              ? Icons.block
                                              : Icons.check_circle_outline,
                                          color: user.actif
                                              ? Colors.orange
                                              : Colors.green,
                                          size: 20,
                                        ),
                                        onPressed: () => _toggleActive(user),
                                      ),
                                    ],
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'users_management_fab',
        onPressed: _showCreateUserDialog,
        icon: const Icon(Icons.person_add),
        label: const Text('Créer un compte'),
      ),
    );
  }

  Widget _buildRoleSummaryChip(String label, int count, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Text(
              '$count',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: color,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  Color _roleColor(UserRole role) {
    switch (role) {
      case UserRole.superAdmin:
        return Colors.deepPurple;
      case UserRole.administrateur:
        return Colors.indigo;
      case UserRole.saisie:
        return AppColors.primary;
      case UserRole.membre:
        return Colors.teal;
    }
  }

  IconData _roleIcon(UserRole role) {
    switch (role) {
      case UserRole.superAdmin:
        return Icons.admin_panel_settings;
      case UserRole.administrateur:
        return Icons.shield_outlined;
      case UserRole.saisie:
        return Icons.edit_note;
      case UserRole.membre:
        return Icons.visibility_outlined;
    }
  }

  Future<void> _updateRole(AppUser user, UserRole newRole) async {
    if (user.role == newRole) return;
    try {
      await context.read<AuthService>().updateUserRole(user.uid, newRole);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Rôle de ${user.email} mis à jour : ${newRole.label}'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erreur: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _toggleActive(AppUser user) async {
    try {
      await context.read<AuthService>().setUserActive(user.uid, !user.actif);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            user.actif
                ? 'Compte ${user.email} désactivé'
                : 'Compte ${user.email} activé',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erreur: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _showCreateUserDialog() {
    final formKey = GlobalKey<FormState>();
    final nomController = TextEditingController();
    final emailController = TextEditingController();
    final passwordController = TextEditingController();
    UserRole selectedRole = UserRole.saisie;
    bool isSubmitting = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Créer un compte utilisateur'),
          content: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: nomController,
                    decoration: const InputDecoration(
                      labelText: 'Nom complet (optionnel)',
                      prefixIcon: Icon(Icons.person_outline),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: emailController,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'Email *',
                      prefixIcon: Icon(Icons.email_outlined),
                    ),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Email obligatoire';
                      }
                      if (!value.contains('@')) {
                        return 'Email invalide';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: passwordController,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Mot de passe *',
                      prefixIcon: Icon(Icons.lock_outline),
                    ),
                    validator: (value) {
                      if (value == null || value.length < 6) {
                        return 'Minimum 6 caractères';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<UserRole>(
                    value: selectedRole,
                    decoration: const InputDecoration(
                      labelText: 'Rôle',
                      prefixIcon: Icon(Icons.shield_outlined),
                    ),
                    items: UserRole.values
                        .map(
                          (role) => DropdownMenuItem<UserRole>(
                            value: role,
                            child: Text(role.label),
                          ),
                        )
                        .toList(),
                    onChanged: isSubmitting
                        ? null
                        : (value) {
                            if (value != null) {
                              setDialogState(() => selectedRole = value);
                            }
                          },
                  ),
                  const SizedBox(height: 8),
                  Text(
                    selectedRole.description,
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey.shade600,
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed:
                  isSubmitting ? null : () => Navigator.pop(dialogContext),
              child: const Text('Annuler'),
            ),
            ElevatedButton(
              onPressed: isSubmitting
                  ? null
                  : () async {
                      if (formKey.currentState?.validate() != true) return;
                      setDialogState(() => isSubmitting = true);
                      final navigator = Navigator.of(dialogContext);
                      final messenger = ScaffoldMessenger.of(this.context);
                      final authService = this.context.read<AuthService>();
                      final error = await authService.createUserAccountByAdmin(
                        email: emailController.text,
                        password: passwordController.text,
                        nom: nomController.text,
                        role: selectedRole,
                      );
                      if (!mounted) return;
                      if (error == null) {
                        navigator.pop();
                        messenger.showSnackBar(
                          SnackBar(
                            content: Text(
                              'Compte ${emailController.text.trim()} créé (${selectedRole.shortLabel})',
                            ),
                            backgroundColor: Colors.green,
                          ),
                        );
                      } else {
                        setDialogState(() => isSubmitting = false);
                        messenger.showSnackBar(
                          SnackBar(
                            content: Text(error),
                            backgroundColor: Colors.red,
                          ),
                        );
                      }
                    },
              child: isSubmitting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Créer'),
            ),
          ],
        ),
      ),
    );
  }
}
