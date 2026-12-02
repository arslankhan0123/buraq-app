import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/api_client.dart';
import '../models/models.dart';

/// Sends the user's position to POST /location every ~15 s while on duty.
/// Points that cannot be sent (no internet) are stored and uploaded later
/// with POST /location/batch (max 200 per request).
class LocationTracker extends ChangeNotifier {
  LocationTracker(this.api);

  final ApiClient api;

  static const interval = Duration(seconds: 15);
  static const _queueKey = 'location_queue';
  static const _maxQueue = 2000;

  StreamSubscription<Position>? _sub;
  DateTime _lastAttempt = DateTime.fromMillisecondsSinceEpoch(0);
  bool _sending = false;

  bool onDuty = false;
  DateTime? lastSent;
  Position? lastPosition;
  String? error;
  int queued = 0;

  LocationSettings _settings() {
    if (defaultTargetPlatform == TargetPlatform.android) {
      return AndroidSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 0,
        intervalDuration: interval,
        foregroundNotificationConfig: const ForegroundNotificationConfig(
          notificationTitle: 'Buraq - on duty',
          notificationText: 'Sharing your live location',
          enableWakeLock: true,
        ),
      );
    }
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      return AppleSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 0,
        pauseLocationUpdatesAutomatically: false,
        showBackgroundLocationIndicator: true,
        allowBackgroundLocationUpdates: true,
      );
    }
    return const LocationSettings(accuracy: LocationAccuracy.high);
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
    if (perm == LocationPermission.denied ||
        perm == LocationPermission.deniedForever) {
      error = 'Location permission denied. Allow it in the phone settings.';
      notifyListeners();
      return;
    }

    await _sub?.cancel();
    _sub = Geolocator.getPositionStream(locationSettings: _settings()).listen(
      _onPosition,
      onError: (Object e) {
        error = e.toString();
        notifyListeners();
      },
    );
    onDuty = true;
    queued = (await _readQueue()).length;
    notifyListeners();
  }

  Future<void> stop() async {
    await _sub?.cancel();
    _sub = null;
    if (onDuty) {
      onDuty = false;
      notifyListeners();
    }
  }

  Future<void> _onPosition(Position p) async {
    lastPosition = p;
    final now = DateTime.now();
    if (now.difference(_lastAttempt) < interval || _sending) {
      notifyListeners();
      return;
    }
    _lastAttempt = now;
    await _send(LocationPoint(
      latitude: p.latitude,
      longitude: p.longitude,
      accuracy: p.accuracy,
      speed: p.speed,
      heading: p.heading,
      recordedAt: p.timestamp,
    ));
  }

  Future<void> _send(LocationPoint point) async {
    _sending = true;
    try {
      await api.post('location', body: point.toJson());
      lastSent = DateTime.now();
      error = null;
      await _flushQueue();
    } on ApiException catch (e) {
      if (e.isNetwork || e.status >= 500 || e.status == 429) {
        await _enqueue(point);
        error = 'No connection - $queued point(s) will upload later.';
      } else {
        error = e.message;
      }
    } finally {
      _sending = false;
      notifyListeners();
    }
  }

  Future<List<Map<String, dynamic>>> _readQueue() async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getStringList(_queueKey) ?? const [])
        .map((s) => jsonDecode(s) as Map<String, dynamic>)
        .toList();
  }

  Future<void> _writeQueue(List<Map<String, dynamic>> q) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_queueKey, q.map(jsonEncode).toList());
    queued = q.length;
  }

  Future<void> _enqueue(LocationPoint p) async {
    final q = await _readQueue();
    q.add(p.toJson());
    while (q.length > _maxQueue) {
      q.removeAt(0);
    }
    await _writeQueue(q);
  }

  Future<void> _flushQueue() async {
    var q = await _readQueue();
    while (q.isNotEmpty) {
      final chunk = q.take(200).toList();
      try {
        await api.post('location/batch', body: {'locations': chunk});
      } on ApiException {
        break; // try again with the next ping
      }
      q = q.sublist(chunk.length);
      await _writeQueue(q);
    }
    queued = q.length;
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
