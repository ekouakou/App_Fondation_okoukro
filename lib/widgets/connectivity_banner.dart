import 'dart:async';
import 'package:flutter/material.dart';
import '../config/app_colors.dart';
import '../services/connectivity_service.dart';

/// Bandeau flash (3s) affiché lors d'un changement de connectivité, posé en
/// overlay par [MyApp] au-dessus de tout écran. Rassure sur ce qui se passe
/// hors-ligne : les enregistrements continuent (cache Firestore local) et
/// se synchronisent seuls au retour du réseau.
class ConnectivityBanner extends StatefulWidget {
  const ConnectivityBanner({super.key});

  @override
  State<ConnectivityBanner> createState() => _ConnectivityBannerState();
}

class _ConnectivityBannerState extends State<ConnectivityBanner>
    with SingleTickerProviderStateMixin {
  StreamSubscription<ConnectivityStatus>? _sub;

  bool? _showConnected; // null = caché, false = hors-ligne, true = en ligne
  late AnimationController _slideController;
  late Animation<Offset> _slideAnimation;
  Timer? _autoDismissTimer;

  @override
  void initState() {
    super.initState();
    _slideController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 350),
    );
    _slideAnimation =
        Tween<Offset>(begin: const Offset(0, -1), end: Offset.zero).animate(
      CurvedAnimation(
        parent: _slideController,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      ),
    );

    _sub = ConnectivityService().statusStream.listen(_onConnectivityChanged);
  }

  void _onConnectivityChanged(ConnectivityStatus status) {
    _autoDismissTimer?.cancel();

    setState(() => _showConnected = status == ConnectivityStatus.connected);
    _slideController.forward();

    _autoDismissTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) {
        _slideController.reverse().then((_) {
          if (mounted) setState(() => _showConnected = null);
        });
      }
    });
  }

  @override
  void dispose() {
    _autoDismissTimer?.cancel();
    _sub?.cancel();
    _slideController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_showConnected == null) return const SizedBox.shrink();

    final isOnline = _showConnected == true;
    final bgColor = isOnline ? AppColors.success : AppColors.error;
    final icon = isOnline ? Icons.wifi_rounded : Icons.wifi_off_rounded;
    final text = isOnline
        ? 'Connexion rétablie — synchronisation en cours...'
        : 'Hors connexion — vos modifications seront enregistrées et synchronisées automatiquement';

    return SlideTransition(
      position: _slideAnimation,
      child: Material(
        elevation: 6,
        color: bgColor,
        child: SafeArea(
          bottom: false,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: Colors.white, size: 16),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    text,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      letterSpacing: 0.2,
                    ),
                    textAlign: TextAlign.center,
                    overflow: TextOverflow.ellipsis,
                    maxLines: 2,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
