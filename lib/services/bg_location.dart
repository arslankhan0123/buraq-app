import 'dart:async';
import 'dart:convert';
import 'dart:ui';

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter_background_service/flutter_background_service.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Keeps sending the user's position to the backend even when the app is
/// closed, using an Android foreground service (persistent notification).
///
/// The UI talks to this through [LocationTracker]:
///   - prefs 'token' / 'base_url' are read here to call the API,
///   - events are sent back to the UI with service.invoke('update', ...).

const int kNotifId = 7421;
const String kChannelId = 'buraq_tracking';
const Duration kSendEvery = Duration(seconds: 5);
const String _queueKey = 'location_queue';
const int _maxQueue = 2000;

Future<FlutterBackgroundService> initBackgroundService() async {
  final service = FlutterBackgroundService();
  await service.configure(
    androidConfiguration: AndroidConfiguration(
      onStart: onStart,
      autoStart: false,
      isForegroundMode: true,
      // Don't pass a custom channel id: the plugin creates its own default
      // channel. A custom id that was never created makes startForeground crash
      // ("Bad notification for startForeground").
      initialNotificationTitle: 'Buraq',
      initialNotificationContent: 'Preparing location sharing...',
      foregroundServiceNotificationId: kNotifId,
      autoStartOnBoot: false,
    ),
    iosConfiguration: IosConfiguration(
      autoStart: false,
      onForeground: onStart,
      onBackground: onIosBackground,
    ),
  );
  return service;
}

@pragma('vm:entry-point')
Future<bool> onIosBackground(ServiceInstance service) async => true;

@pragma('vm:entry-point')
void onStart(ServiceInstance service) async {
  DartPluginRegistrant.ensureInitialized();

  Timer? timer;

  service.on('stopService').listen((event) async {
    timer?.cancel();
    await service.stopSelf();
  });

  Future<void> tick() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    final token = prefs.getString('token');
    final baseUrl = prefs.getString('base_url');
    if (token == null || token.isEmpty || baseUrl == null || baseUrl.isEmpty) {
      return; // not signed in yet
    }

    Position? pos;
    try {
      pos = await Geolocator.getCurrentPosition(
        // In debug (emulator) use the raw GPS provider so the location set in the
        // emulator's Extended controls is really used; fused can keep returning
        // a stale cached position there. Release builds keep the fused provider.
        locationSettings: AndroidSettings(
          accuracy: LocationAccuracy.high,
          forceLocationManager: kDebugMode,
        ),
      ).timeout(const Duration(seconds: 12));
    } catch (_) {
      pos = await Geolocator.getLastKnownPosition(forceAndroidLocationManager: kDebugMode);
    }
    if (pos == null) {
      service.invoke('update', {'error': 'Waiting for GPS fix...'});
      return;
    }

    // tell the UI where the phone is right now
    service.invoke('update', {
      'lat': pos.latitude,
      'lng': pos.longitude,
      'acc': pos.accuracy,
    });

    final body = _body(pos);
    final code = await _post(baseUrl, token, 'location', body);

    if (code == 1) {
      await _flush(prefs, baseUrl, token, service);
      final q = prefs.getStringList(_queueKey) ?? const [];
      service.invoke('update', {
        'sent': DateTime.now().toIso8601String(),
        'queued': q.length,
        'error': null,
      });
      if (service is AndroidServiceInstance) {
        service.setForegroundNotificationInfo(
          title: 'Buraq - on duty',
          content: 'Location shared at ${_hhmmss(DateTime.now())}',
        );
      }
    } else if (code == 0) {
      // offline / server busy -> keep it and upload later
      final q = prefs.getStringList(_queueKey) ?? <String>[];
      q.add(jsonEncode(body));
      while (q.length > _maxQueue) {
        q.removeAt(0);
      }
      await prefs.setStringList(_queueKey, q);
      service.invoke('update', {
        'queued': q.length,
        'error': 'Offline - ${q.length} point(s) will upload later.',
      });
    } else if (code == -1) {
      // token no longer valid -> stop tracking
      service.invoke('update', {'error': 'Session expired. Please sign in again.'});
      timer?.cancel();
      await service.stopSelf();
    } else {
      // other error (e.g. subscription) -> show, but keep trying
      service.invoke('update', {'error': 'Server refused the update.'});
    }
  }

  timer = Timer.periodic(kSendEvery, (_) => tick());
  tick();
}

Map<String, dynamic> _body(Position p) => {
      'latitude': p.latitude,
      'longitude': p.longitude,
      if (p.accuracy >= 0) 'accuracy': p.accuracy,
      if (p.speed >= 0) 'speed': p.speed,
      if (p.heading >= 0 && p.heading <= 360) 'heading': p.heading,
      'recorded_at': DateTime.now().toUtc().toIso8601String(),
    };

/// 1 = saved, 0 = retry later (network/5xx/429), -1 = auth error, -2 = other
Future<int> _post(String baseUrl, String token, String path, Object body) async {
  try {
    final res = await http
        .post(
          Uri.parse('$baseUrl/$path'),
          headers: {
            'Accept': 'application/json',
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $token',
          },
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 20));
    if (res.statusCode >= 200 && res.statusCode < 300) return 1;
    if (res.statusCode == 401) return -1;
    if (res.statusCode >= 500 || res.statusCode == 429) return 0;
    return -2;
  } catch (_) {
    return 0;
  }
}

Future<void> _flush(
    SharedPreferences prefs, String baseUrl, String token, ServiceInstance service) async {
  var q = prefs.getStringList(_queueKey) ?? <String>[];
  while (q.isNotEmpty) {
    final take = q.length < 200 ? q.length : 200;
    final chunk = q.take(take).map((s) => jsonDecode(s)).toList();
    final code = await _post(baseUrl, token, 'location/batch', {'locations': chunk});
    if (code == 1 || code == -2) {
      q = q.sublist(take); // saved, or permanently rejected -> drop
      await prefs.setStringList(_queueKey, q);
    } else {
      break; // network / auth -> try again next tick
    }
  }
}

String _hhmmss(DateTime t) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(t.hour)}:${two(t.minute)}:${two(t.second)}';
}
