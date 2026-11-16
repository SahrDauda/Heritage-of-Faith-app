import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';

class ConnectivityService extends ChangeNotifier {
  final Connectivity _connectivity;
  bool _isOnline = true;
  bool _isWifi = false;
  DateTime _lastOnlineTime = DateTime.now();
  StreamSubscription<List<ConnectivityResult>>? _subscription;

  ConnectivityService({Connectivity? connectivity})
      : _connectivity = connectivity ?? Connectivity() {
    _init();
  }

  bool get isOnline => _isOnline;
  bool get isWifi => _isWifi;
  DateTime get lastOnlineTime => _lastOnlineTime;

  Future<void> _init() async {
    try {
      final results = await _connectivity.checkConnectivity();
      _updateStatus(results);
    } catch (_) {
      _isOnline = true;
    }

    _subscription = _connectivity.onConnectivityChanged.listen(_updateStatus);
  }

  void _updateStatus(List<ConnectivityResult> results) {
    final hasConnection = results.any((r) => r != ConnectivityResult.none);
    final isWifiConnected = results.contains(ConnectivityResult.wifi);

    if (_isOnline != hasConnection || _isWifi != isWifiConnected) {
      _isOnline = hasConnection;
      _isWifi = isWifiConnected;
      if (hasConnection) {
        _lastOnlineTime = DateTime.now();
      }
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}

