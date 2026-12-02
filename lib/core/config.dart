import 'package:flutter/foundation.dart';

class AppConfig {
  /// Android emulator reaches your PC through 10.0.2.2. iOS simulator / desktop
  /// use 127.0.0.1. For a real phone, change it on the login screen
  /// ("Server settings") to http://<your-pc-ip>:8000.
  static String get defaultBaseUrl {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:8000/api';
    }
    return 'http://127.0.0.1:8000/api';
  }

  static String normalizeBaseUrl(String input) {
    var url = input.trim();
    while (url.endsWith('/')) {
      url = url.substring(0, url.length - 1);
    }
    if (!url.startsWith('http://') && !url.startsWith('https://')) {
      url = 'http://$url';
    }
    if (!url.endsWith('/api')) url = '$url/api';
    return url;
  }
}
