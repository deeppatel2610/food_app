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
  static const String defaultBaseUrl = 'http://127.0.0.1:3000/';

  // Environment base URLs
  static String get devApiUrl => dotenv.get('DEV_BASE_URL', fallback: '');
  static String get prodApiUrl => dotenv.get(
        'PROD_BASE_URL',
        fallback: dotenv.get('PRO_BESH_URL', fallback: ''),
      );
}
