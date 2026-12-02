import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/api_client.dart';
import '../core/config.dart';
import '../models/models.dart';

enum AuthStatus { initializing, signedOut, signedIn }

class AuthProvider extends ChangeNotifier {
  AuthProvider(this.api) {
    api.onUnauthorized = forceSignOut;
  }

  final ApiClient api;
  static const _storage = FlutterSecureStorage();

  AuthStatus status = AuthStatus.initializing;
  AppUser? user;
  String baseUrl = AppConfig.defaultBaseUrl;

  /// Set by main(): stops location tracking when the user signs out.
  VoidCallback? onSignedOut;

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    baseUrl = prefs.getString('base_url') ?? AppConfig.defaultBaseUrl;
    api.baseUrl = baseUrl;

    String? token;
    try {
      token = await _storage.read(key: 'token');
    } catch (_) {}

    if (token == null) {
      status = AuthStatus.signedOut;
      notifyListeners();
      return;
    }

    api.token = token;
    await prefs.setString('token', token);
    await prefs.setString('base_url', baseUrl);
    final cached = prefs.getString('user');
    if (cached != null) {
      try {
        user = AppUser.fromJson(jsonDecode(cached) as Map<String, dynamic>);
      } catch (_) {}
    }

    try {
      await refreshProfile();
      status = AuthStatus.signedIn;
    } on ApiException catch (e) {
      // Offline at startup: keep the session, the token is still valid.
      if (e.isNetwork && user != null) {
        status = AuthStatus.signedIn;
      } else {
        await _clear();
      }
    }
    notifyListeners();
  }

  Future<void> setBaseUrl(String input) async {
    baseUrl = AppConfig.normalizeBaseUrl(input);
    api.baseUrl = baseUrl;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('base_url', baseUrl);
    notifyListeners();
  }

  Future<void> login(String email, String password) async {
    final res = await api.post('login', body: {
      'email': email.trim(),
      'password': password,
      'device_name': 'Flutter ${defaultTargetPlatform.name}',
    });
    final data = res['data'] as Map<String, dynamic>;
    final token = data['token'] as String;
    api.token = token;
    user = AppUser.fromJson(data['user'] as Map<String, dynamic>);
    await _storage.write(key: 'token', value: token);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('token', token);
    await prefs.setString('base_url', baseUrl);
    await _persistUser();
    status = AuthStatus.signedIn;
    notifyListeners();
  }

  Future<void> logout({bool allDevices = false}) async {
    try {
      await api.post('logout', body: allDevices ? {'all_devices': true} : null);
    } on ApiException {
      // Even if the server is unreachable we still sign out locally.
    }
    await forceSignOut();
  }

  Future<void> forceSignOut() async {
    await _clear();
    notifyListeners();
  }

  Future<void> refreshProfile() async {
    final res = await api.get('profile');
    user = AppUser.fromJson(res['data'] as Map<String, dynamic>);
    await _persistUser();
    notifyListeners();
  }

  Future<void> updateProfile({String? name, String? email, String? phone}) async {
    final res = await api.put('profile', body: {
      if (name != null) 'name': name,
      if (email != null) 'email': email,
      if (phone != null) 'phone': phone,
    });
    user = AppUser.fromJson(res['data'] as Map<String, dynamic>);
    await _persistUser();
    notifyListeners();
  }

  Future<void> changePassword({
    required String current,
    required String password,
    required String confirmation,
  }) async {
    await api.put('profile/password', body: {
      'current_password': current,
      'password': password,
      'password_confirmation': confirmation,
    });
  }

  Future<void> _persistUser() async {
    final prefs = await SharedPreferences.getInstance();
    if (user != null) await prefs.setString('user', jsonEncode(user!.toJson()));
  }

  Future<void> _clear() async {
    api.token = null;
    user = null;
    status = AuthStatus.signedOut;
    try {
      await _storage.delete(key: 'token');
    } catch (_) {}
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('user');
    await prefs.remove('token');
    await prefs.remove('location_queue');
    onSignedOut?.call();
  }
}
