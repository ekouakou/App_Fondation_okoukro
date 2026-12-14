import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';

enum ConnectivityStatus { connected, disconnected }

/// Détecte un vrai accès réseau (pas seulement "wifi associé") par une
/// connexion TCP courte vers des hôtes publics fiables, sondée en boucle.
/// Sert à piloter [ConnectivityBanner] et, plus généralement, à informer
/// l'utilisateur : les lectures/écritures Firestore elles-mêmes continuent
/// de fonctionner hors-ligne (cache local + file d'attente automatique du
/// SDK, voir la configuration de persistance dans `main.dart`) sans avoir
/// besoin de ce service — il n'existe que pour le retour visuel.
class ConnectivityService {
  ConnectivityService._internal();
  static final ConnectivityService _instance = ConnectivityService._internal();
  factory ConnectivityService() => _instance;

  bool? _isOnline;
  bool? get isOnline => _isOnline;

  ConnectivityStatus get lastStatus => _isOnline == false
      ? ConnectivityStatus.disconnected
      : ConnectivityStatus.connected;

  bool _initialized = false;
  Timer? _pollingTimer;

  final StreamController<ConnectivityStatus> _statusController =
      StreamController<ConnectivityStatus>.broadcast();

  Stream<ConnectivityStatus> get statusStream => _statusController.stream;

  final List<VoidCallback> _reconnectCallbacks = [];

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;

    _isOnline = await _hasRealInternetAccess();

    // Sondage toutes les 3 secondes : fiable sur émulateur et insensible
    // aux portails captifs, contrairement à un simple statut "wifi connecté".
    _pollingTimer = Timer.periodic(const Duration(seconds: 3), (_) async {
      final hasNet = await _hasRealInternetAccess();
      _applyState(hasNet);
    });
  }

  Future<bool> _hasRealInternetAccess() async {
    final results = await Future.wait([
      _canConnect('firestore.googleapis.com', 443),
      _canConnect('8.8.8.8', 53),
    ]);
    return results.any((reachable) => reachable);
  }

  Future<bool> _canConnect(String host, int port) async {
    try {
      final socket = await Socket.connect(
        host,
        port,
        timeout: const Duration(seconds: 2),
      );
      socket.destroy();
      return true;
    } catch (_) {
      return false;
    }
  }

  void _applyState(bool newState) {
    if (_isOnline == newState) return;

    final wasOffline = _isOnline == false;
    _isOnline = newState;

    if (newState) {
      _statusController.add(ConnectivityStatus.connected);
      if (wasOffline) {
        for (final cb in List<VoidCallback>.from(_reconnectCallbacks)) {
          try {
            cb();
          } catch (_) {}
        }
      }
    } else {
      _statusController.add(ConnectivityStatus.disconnected);
    }
  }

  void onReconnect(VoidCallback callback) => _reconnectCallbacks.add(callback);
  void removeReconnectCallback(VoidCallback callback) =>
      _reconnectCallbacks.remove(callback);

  void dispose() {
    _pollingTimer?.cancel();
    _statusController.close();
    _reconnectCallbacks.clear();
  }
}
