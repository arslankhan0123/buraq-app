import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_background_service/flutter_background_service.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/api_client.dart';
import '../models/models.dart';

/// Lightweight position shown on the Duty screen ("This phone").
class LivePosition {
  const LivePosition(this.latitude, this.longitude, this.accuracy);
  final double latitude;
  final double longitude;
  final double accuracy;
}

/// Starts / stops the background location service and mirrors its state so the
/// Duty screen can show it. The actual sending happens in bg_location.dart,
/// which keeps running even when the app is closed.
class LocationTracker extends ChangeNotifier {
  LocationTracker(this.api) {
    _init();
  }

  final ApiClient api;
  final FlutterBackgroundService _service = FlutterBackgroundService();

  bool onDuty = false;
  LivePosition? lastPosition;
  DateTime? lastSent;
  String? error;
  int queued = 0;

  StreamSubscription<Map<String, dynamic>?>? _sub;

  Future<void> _init() async {
    try {
      onDuty = await _service.isRunning();
    } catch (_) {}
    _sub = _service.on('update').listen((data) {
      if (data == null) return;
      if (data['lat'] != null && data['lng'] != null) {
        lastPosition = LivePosition(
          (data['lat'] as num).toDouble(),
          (data['lng'] as num).toDouble(),
          (data['acc'] as num?)?.toDouble() ?? 0,
        );
      }
      if (data.containsKey('sent') && data['sent'] != null) {
        lastSent = DateTime.tryParse(data['sent'] as String);
      }
      if (data.containsKey('queued')) {
        queued = (data['queued'] as num?)?.toInt() ?? queued;
      }
      if (data.containsKey('error')) {
        error = data['error'] as String?;
      }
      notifyListeners();
    });
    notifyListeners();
  }

  Future<void> start() async {
    error = null;

    if (!await Geolocator.isLocationServiceEnabled()) {
      error = 'Location (GPS) is turned off on this phone.';
      notifyListeners();
      return;
    }

    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
    }
    if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
      error = 'Location permission denied. Allow it in the phone settings.';
      notifyListeners();
      return;
    }

    // Hand the background isolate what it needs to call the API.
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('base_url', api.baseUrl);
    if (api.token != null) await prefs.setString('token', api.token!);

    await _service.startService();
    onDuty = true;
    notifyListeners();
  }

  Future<void> stop() async {
    try {
      final running = await _service.isRunning();
      if (running) _service.invoke('stopService');
    } catch (_) {}
    onDuty = false;
    notifyListeners();
  }

  /// The signed-in user's last position stored on the server (GET /location/latest).
  Future<LocationPoint?> fetchLatest() async {
    final res = await api.get('location/latest');
    final d = res['data'];
    return d is Map<String, dynamic> ? LocationPoint.fromJson(d) : null;
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
