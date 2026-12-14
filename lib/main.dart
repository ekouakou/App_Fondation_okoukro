import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart' as provider;
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart'
    show kIsWeb, defaultTargetPlatform, TargetPlatform;
import 'package:intl/intl.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'screens/dashboard_screen.dart';
import 'screens/adherents_screen.dart';
import 'screens/cotisations_screen.dart';
import 'screens/benefices_screen.dart';
import 'screens/rapports_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/auth_screen.dart';
import 'services/firebase_service.dart';
import 'services/auth_service.dart';
import 'services/theme_service.dart';
import 'models/app_user.dart';
import 'providers/search_provider.dart';
import 'providers/rapports_ui_provider.dart';
import 'providers/rapport_provider.dart';
import 'config/app_theme.dart';
import 'utils/constants.dart';
import 'firebase_options.dart';
import 'widgets/custom_sliver_app_bar.dart';
import 'widgets/rounded_content_scaffold.dart';
import 'widgets/connectivity_banner.dart';
import 'services/connectivity_service.dart';

// Provider pour ThemeService
final themeServiceProvider = ChangeNotifierProvider((ref) => ThemeService());

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialiser le formatage des dates
  await initializeDateFormatting('fr_FR', null);

  String? firebaseInitError;
  try {
    // Initialiser Firebase avec les options spécifiques à la plateforme
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
    }
    // Persistance locale explicite (déjà la valeur par défaut sur mobile,
    // mais rendue explicite ici) : les lectures servent le cache hors-ligne
    // et les écritures (set/update/delete) sont mises en file d'attente
    // localement puis synchronisées automatiquement par le SDK dès le
    // retour du réseau — aucune file d'attente maison nécessaire.
    FirebaseFirestore.instance.settings = const Settings(
      persistenceEnabled: true,
      cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
    );
    print('Firebase initialisé avec succès pour ${defaultTargetPlatform.name}');
  } catch (e) {
    if (Firebase.apps.isEmpty) {
      firebaseInitError = e.toString();
    }
    print('Erreur lors de l\'initialisation de Firebase: $e');
  }

  // Forcer le mode portrait
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  // Démarre le sondage de connectivité (indépendant de Firebase) : utilisé
  // uniquement pour le bandeau d'information, voir ConnectivityBanner.
  unawaited(ConnectivityService().init());

  if (firebaseInitError != null) {
    runApp(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Scaffold(
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.error_outline, size: 56, color: Colors.red),
                  const SizedBox(height: 16),
                  const Text(
                    'Erreur d\'initialisation Firebase',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    firebaseInitError,
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    return;
  }

  runApp(
    provider.MultiProvider(
      providers: [
        provider.ChangeNotifierProvider(create: (_) => AuthService()),
      ],
      child: ProviderScope(
        child: MyApp(),
      ),
    ),
  );
}

class MyApp extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeService = ref.watch(themeServiceProvider);

    // Charger le thème au démarrage
    WidgetsBinding.instance.addPostFrameCallback((_) {
      themeService.loadTheme();
    });

    return MaterialApp(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: themeService.themeMode,
      // Bandeau de connectivité superposé à tous les écrans, y compris
      // l'authentification.
      builder: (context, child) => Stack(
        children: [
          if (child != null) child,
          const Positioned(
              top: 0, left: 0, right: 0, child: ConnectivityBanner()),
        ],
      ),
      home: Builder(
        builder: (context) {
          final authService = context.watch<AuthService>();
          // Afficher l'écran d'authentification si l'utilisateur n'est pas connecté
          if (!authService.isAuthenticated) {
            return const AuthScreen();
          }
          if (!authService.isProfileLoaded) {
            return const Scaffold(
              body: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 16),
                    Text('Chargement du profil...'),
                  ],
                ),
              ),
            );
          }
          if (!authService.isAccountActive) {
            return Scaffold(
              body: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.block, size: 56, color: Colors.red),
                      const SizedBox(height: 16),
                      const Text(
                        'Compte désactivé',
                        style: TextStyle(
                            fontSize: 20, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Votre compte a été désactivé par le Super Admin. Contactez un responsable de l\'association.',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 20),
                      ElevatedButton.icon(
                        onPressed: () => authService.signOut(),
                        icon: const Icon(Icons.logout),
                        label: const Text('Se déconnecter'),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }
          // Sinon afficher l'application principale
          return MainScreen();
        },
      ),
    );
  }
}

class MainScreen extends ConsumerStatefulWidget {
  @override
  ConsumerState<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends ConsumerState<MainScreen> {
  int _selectedIndex = 0;
  bool _isSearching = false;
  final TextEditingController _searchController = TextEditingController();
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  /// Active le fond dynamique (dégradé) de l'AppBar principale. Passer à
  /// `false` pour revenir au fond uni habituel.
  static const bool _useFondDynamiqueAppBar = true;

  bool get _supportsSearch =>
      _selectedIndex == 0 ||
      _selectedIndex == 1 ||
      _selectedIndex == 2 ||
      (_selectedIndex == 4 && ref.read(rapportsAdvancedModeProvider));

  StateProvider<String>? get _activeSearchProvider {
    switch (_selectedIndex) {
      case 0:
        return dashboardSearchQueryProvider;
      case 1:
        return adherentsSearchQueryProvider;
      case 2:
        return cotisationsSearchQueryProvider;
      case 4:
        return rapportsSearchQueryProvider;
      default:
        return null;
    }
  }

  String get _searchHint {
    switch (_selectedIndex) {
      case 0:
        return 'Rechercher un adhérent...';
      case 1:
        return 'Rechercher par nom, téléphone...';
      case 2:
        return 'Rechercher une cotisation...';
      case 4:
        return 'Rechercher un rapport...';
      default:
        return 'Rechercher...';
    }
  }

  final List<Widget> _screens = [
    DashboardScreen(),
    AdherentsScreen(),
    CotisationsScreen(),
    BeneficesScreen(),
    RapportsScreen(),
    SettingsScreen(),
  ];

  final List<Map<String, dynamic>> _drawerItems = [
    {
      'icon': Icons.dashboard_outlined,
      'selectedIcon': Icons.dashboard,
      'label': 'Tableau de bord',
    },
    {
      'icon': Icons.people_outline,
      'selectedIcon': Icons.people,
      'label': 'Adhérents',
    },
    {
      'icon': Icons.account_balance_outlined,
      'selectedIcon': Icons.account_balance,
      'label': 'Cotisations',
    },
    {
      'icon': Icons.trending_up_outlined,
      'selectedIcon': Icons.trending_up,
      'label': 'Bénéfices',
    },
    {
      'icon': Icons.bar_chart_outlined,
      'selectedIcon': Icons.bar_chart,
      'label': 'Rapports',
    },
    {
      'icon': Icons.settings,
      'selectedIcon': Icons.settings,
      'label': 'Paramètres',
    },
  ];

  @override
  void initState() {
    super.initState();
    // Charger les données initiales si nécessaire
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _startSearch() {
    final provider = _activeSearchProvider;
    if (provider == null) return;
    _searchController.text = ref.read(provider);
    setState(() {
      _isSearching = true;
    });
  }

  void _clearSearch() {
    _searchController.clear();
    final provider = _activeSearchProvider;
    if (provider != null) {
      ref.read(provider.notifier).state = '';
    }
    setState(() {});
  }

  void _stopSearch() {
    _clearSearch();
    setState(() {
      _isSearching = false;
    });
  }

  /// Icône générique selon l'onglet courant, affichée quand on ne recherche
  /// pas déjà. Les Rapports y ajoutent leurs actions propres (mode, filtre,
  /// rafraîchir) pour ne plus avoir leur propre AppBar imbriquée.
  List<Widget>? _buildDefaultActions() {
    if (_selectedIndex == 4) {
      final useAdvancedMode = ref.watch(rapportsAdvancedModeProvider);
      return [
        if (useAdvancedMode)
          Tooltip(
            message: 'Rechercher',
            child: AppBarIconButton(
              icon: Icons.search,
              onTap: _startSearch,
              hasCustomBg: _useFondDynamiqueAppBar,
              iconColor: _useFondDynamiqueAppBar ? Colors.white : null,
            ),
          ),
        Tooltip(
          message: useAdvancedMode ? 'Mode simple' : 'Mode avancé',
          child: AppBarIconButton(
            icon: useAdvancedMode ? Icons.view_list : Icons.dashboard,
            onTap: () {
              final notifier = ref.read(rapportsAdvancedModeProvider.notifier);
              final nextValue = !notifier.state;
              notifier.state = nextValue;
              if (!nextValue) _stopSearch();
            },
            hasCustomBg: _useFondDynamiqueAppBar,
            iconColor: _useFondDynamiqueAppBar ? Colors.white : null,
          ),
        ),
        if (useAdvancedMode) ...[
          Tooltip(
            message: 'Filtrer',
            child: AppBarIconButton(
              icon: Icons.filter_list,
              onTap: () => showRapportsFilterDialog(context, ref),
              hasCustomBg: _useFondDynamiqueAppBar,
              iconColor: _useFondDynamiqueAppBar ? Colors.white : null,
            ),
          ),
          Tooltip(
            message: 'Rafraîchir',
            child: AppBarIconButton(
              icon: Icons.refresh,
              onTap: () => ref.read(rapportProvider.notifier).loadRapports(),
              hasCustomBg: _useFondDynamiqueAppBar,
              iconColor: _useFondDynamiqueAppBar ? Colors.white : null,
            ),
          ),
        ],
      ];
    }

    if (!_supportsSearch) return null;

    return [
      Tooltip(
        message: 'Rechercher',
        child: AppBarIconButton(
          icon: Icons.search,
          onTap: _startSearch,
          hasCustomBg: _useFondDynamiqueAppBar,
          iconColor: _useFondDynamiqueAppBar ? Colors.white : null,
        ),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<String>(adherentsSearchQueryProvider, (previous, next) {
      if (_selectedIndex == 1 &&
          next.isEmpty &&
          _searchController.text.isNotEmpty) {
        _searchController.clear();
        setState(() {});
      }
    });

    final showSearchField = _isSearching && _supportsSearch;
    final authService = context.watch<AuthService>();

    return RoundedContentScaffold(
      scaffoldKey: _scaffoldKey,
      appBar: CustomSliverAppBar(
        title: _getScreenTitle(),
        useDynamicBackground: _useFondDynamiqueAppBar,
        titleWidget: showSearchField
            ? AppBarSearchField(
                controller: _searchController,
                hintText: _searchHint,
                onChanged: (value) {
                  final provider = _activeSearchProvider;
                  if (provider != null) {
                    ref.read(provider.notifier).state = value;
                  }
                  setState(() {});
                },
              )
            : null,
        isSliver: false,
        leading: showSearchField
            ? IconButton(
                icon: Icon(Icons.arrow_back,
                    color: _useFondDynamiqueAppBar ? Colors.white : null),
                tooltip: 'Fermer la recherche',
                onPressed: _stopSearch,
              )
            : IconButton(
                icon: Icon(Icons.menu,
                    color: _useFondDynamiqueAppBar ? Colors.white : null),
                onPressed: () => _scaffoldKey.currentState?.openDrawer(),
              ),
        actions: showSearchField
            ? [
                if (_searchController.text.isNotEmpty)
                  IconButton(
                    icon: Icon(Icons.clear,
                        color: _useFondDynamiqueAppBar ? Colors.white : null),
                    tooltip: 'Effacer',
                    onPressed: _clearSearch,
                  )
                else
                  IconButton(
                    icon: Icon(Icons.close,
                        color: _useFondDynamiqueAppBar ? Colors.white : null),
                    tooltip: 'Fermer',
                    onPressed: _stopSearch,
                  ),
              ]
            : _buildDefaultActions(),
      ),
      body: IndexedStack(
        index: _selectedIndex,
        children: _screens,
      ),
      drawer: Drawer(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  DrawerHeader(
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Icon(
                          Icons.account_balance,
                          size: 34,
                          color: Theme.of(context).colorScheme.onPrimary,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          AppConstants.appName,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.onPrimary,
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        if (authService.user?.email != null)
                          Text(
                            authService.user!.email!,
                            style: TextStyle(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onPrimary
                                  .withOpacity(0.85),
                              fontSize: 12,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: Theme.of(context)
                                .colorScheme
                                .onPrimary
                                .withOpacity(0.2),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            authService.userRole.label,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.onPrimary,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  ...List.generate(_drawerItems.length, (index) {
                    final item = _drawerItems[index];
                    final isSelected = _selectedIndex == index;
                    return ListTile(
                      leading: Icon(
                        isSelected ? item['selectedIcon'] : item['icon'],
                        color: isSelected
                            ? Theme.of(context).colorScheme.primary
                            : Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                      title: Text(
                        item['label'],
                        style: TextStyle(
                          color: isSelected
                              ? Theme.of(context).colorScheme.primary
                              : Theme.of(context).colorScheme.onSurface,
                          fontWeight:
                              isSelected ? FontWeight.bold : FontWeight.normal,
                        ),
                      ),
                      selected: isSelected,
                      onTap: () {
                        if (_selectedIndex != index) {
                          _stopSearch();
                          setState(() {
                            _selectedIndex = index;
                          });
                        }
                        Navigator.pop(context);
                      },
                    );
                  }),
                ],
              ),
            ),
            const Divider(height: 1),
            SafeArea(
              top: false,
              child: ListTile(
                leading: const Icon(Icons.logout, color: Colors.red),
                title: const Text(
                  'Déconnexion',
                  style: TextStyle(
                    color: Colors.red,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                onTap: () => _confirmSignOut(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _confirmSignOut(BuildContext context) {
    Navigator.pop(context);
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Déconnexion'),
        content: const Text('Êtes-vous sûr de vouloir vous déconnecter ?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(dialogContext);
              await context.read<AuthService>().signOut();
            },
            child: const Text(
              'Se déconnecter',
              style: TextStyle(color: Colors.red),
            ),
          ),
        ],
      ),
    );
  }

  String _getScreenTitle() {
    switch (_selectedIndex) {
      case 0:
        return 'Tableau de bord';
      case 1:
        return 'Adhérents';
      case 2:
        return 'Cotisations';
      case 3:
        return 'Bénéfices';
      case 4:
        return 'Rapports';
      case 5:
        return 'Paramètres';
      default:
        return '';
    }
  }
}
