import 'package:flutter_dotenv/flutter_dotenv.dart';

class AppConstants {
  AppConstants._();

  // SharedPreferences keys
  static const String accessTokenKey = 'accessToken';
  static const String refreshTokenKey = 'refreshToken';
  static const String userDataKey = 'userData';
  static const String userIdKey = 'userId';

  // Network timeouts & fallbacks
  static const Duration connectTimeout = Duration(seconds: 30);
  static const Duration receiveTimeout = Duration(seconds: 30);
  static const Duration healthCheckAttemptTimeout = Duration(seconds: 25);
  static const Duration healthCheckMaxWait = Duration(seconds: 75);
  static const Duration healthCheckRetryDelay = Duration(seconds: 3);
  static const String defaultBaseUrl = 'http://127.0.0.1:3000/';
  static const String renderHostMarker = 'onrender.com';

  // Environment base URLs
  static String get devApiUrl => _safeEnv('DEV_BASE_URL');
  static String get prodApiUrl => _safeEnv(
        'PROD_BASE_URL',
        fallback: _safeEnv('PRO_BESH_URL'),
      );

  static String _safeEnv(String key, {String fallback = ''}) {
    if (!dotenv.isInitialized) return fallback;
    try {
      return dotenv.get(key, fallback: fallback);
    } catch (_) {
      return fallback;
    }
  }
}
