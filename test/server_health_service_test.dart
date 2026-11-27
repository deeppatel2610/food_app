import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_app/core/constants/api_endpoints.dart';
import 'package:food_app/core/network/api_client.dart';
import 'package:food_app/core/services/server_health_service.dart';

class _FakeHttpClientAdapter implements HttpClientAdapter {
  final Future<ResponseBody> Function(RequestOptions options) onFetch;

  _FakeHttpClientAdapter(this.onFetch);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) =>
      onFetch(options);

  @override
  void close({bool force = false}) {}
}

ResponseBody _jsonResponse(int statusCode, Map<String, dynamic> body) {
  return ResponseBody.fromString(
    jsonEncode(body),
    statusCode,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

void main() {
  tearDown(() {
    ApiClient.resetForTesting();
  });

  group('ApiClient environment detection', () {
    test('detects dev ngrok as non-prod and Render/release as prod', () {
      dotenv.loadFromString(
        envString:
            'DEV_BASE_URL=https://reputably-mowing-province.ngrok-free.dev/api/\n'
            'PROD_BASE_URL=https://food-app-backend-foel.onrender.com\n',
      );
      expect(ServerHealthService.shouldCheckOnStartup(), isFalse);
      expect(
        ServerHealthService.shouldCheckOnStartup(releaseModeOverride: true),
        isTrue,
      );
      expect(
        ApiClient.resolveBaseUrl(releaseModeOverride: true),
        'https://food-app-backend-foel.onrender.com/',
      );
    });

    test('detects Render URL when configured in DEV_BASE_URL', () {
      dotenv.loadFromString(
        envString:
            'DEV_BASE_URL=https://food-app-backend-foel.onrender.com/api/\n'
            'PROD_BASE_URL=https://food-app-backend-foel.onrender.com\n',
      );
      expect(ServerHealthService.shouldCheckOnStartup(), isTrue);
      expect(
        ApiClient.resolveBaseUrl(),
        'https://food-app-backend-foel.onrender.com/',
      );
    });

    test('falls back to PROD_BASE_URL when DEV_BASE_URL is empty', () {
      dotenv.loadFromString(
        envString: 'PROD_BASE_URL=https://food-app-backend-foel.onrender.com\n',
      );
      expect(ServerHealthService.shouldCheckOnStartup(), isTrue);
    });
  });

  group('ServerHealthService.ensureServerHealthy', () {
    test('succeeds immediately when /api/health returns 200', () async {
      final requestedPaths = <String>[];
      final dio = Dio(BaseOptions(baseUrl: 'https://food-app-backend-foel.onrender.com/'));
      dio.httpClientAdapter = _FakeHttpClientAdapter((options) async {
        requestedPaths.add(options.path);
        return _jsonResponse(200, {'success': true, 'status': 'ok'});
      });

      final result = await ServerHealthService.ensureServerHealthy(
        dio: dio,
        delayFn: (_) async {},
      );

      expect(result.isHealthy, isTrue);
      expect(result.activeEndpoint, ApiEndpoints.apiHealth);
      expect(result.attempts, 1);
      expect(requestedPaths, [ApiEndpoints.apiHealth]);
    });

    test('falls back to /health when /api/health returns 404', () async {
      final requestedPaths = <String>[];
      final dio = Dio(BaseOptions(baseUrl: 'https://food-app-backend-foel.onrender.com/'));
      dio.httpClientAdapter = _FakeHttpClientAdapter((options) async {
        requestedPaths.add(options.path);
        if (options.path == ApiEndpoints.apiHealth) {
          return _jsonResponse(404, {'message': 'Not Found'});
        }
        return _jsonResponse(200, {'status': 'ok'});
      });

      final result = await ServerHealthService.ensureServerHealthy(
        dio: dio,
        delayFn: (_) async {},
      );

      expect(result.isHealthy, isTrue);
      expect(result.activeEndpoint, ApiEndpoints.health);
      expect(result.attempts, 1);
      expect(
        requestedPaths,
        [ApiEndpoints.apiHealth, ApiEndpoints.health],
      );
    });

    test('retries through 503 and timeout during cold start until 200', () async {
      var callCount = 0;
      final states = <ServerHealthState>[];
      final dio = Dio(BaseOptions(baseUrl: 'https://food-app-backend-foel.onrender.com/'));
      dio.httpClientAdapter = _FakeHttpClientAdapter((options) async {
        callCount += 1;
        if (callCount == 1) {
          return _jsonResponse(503, {'message': 'Starting up'});
        }
        if (callCount == 2) {
          throw DioException.receiveTimeout(
            timeout: const Duration(seconds: 25),
            requestOptions: options,
          );
        }
        return _jsonResponse(200, {'success': true});
      });

      var fakeNow = DateTime(2026, 11, 27, 18, 0, 0);
      final result = await ServerHealthService.ensureServerHealthy(
        dio: dio,
        maxWait: const Duration(seconds: 75),
        retryDelay: const Duration(seconds: 3),
        delayFn: (d) async {
          fakeNow = fakeNow.add(d);
        },
        nowFn: () {
          fakeNow = fakeNow.add(const Duration(seconds: 2));
          return fakeNow;
        },
        onProgress: (p) => states.add(p.state),
      );

      expect(result.isHealthy, isTrue);
      expect(result.attempts, 3);
      expect(states, contains(ServerHealthState.checking));
      expect(states, contains(ServerHealthState.wakingUp));
      expect(states.last, ServerHealthState.healthy);
    });

    test('stops promptly if both /api/health and /health return 404', () async {
      final dio = Dio(BaseOptions(baseUrl: 'https://food-app-backend-foel.onrender.com/'));
      dio.httpClientAdapter = _FakeHttpClientAdapter((_) async {
        return _jsonResponse(404, {'message': 'Not Found'});
      });

      final result = await ServerHealthService.ensureServerHealthy(
        dio: dio,
        delayFn: (_) async {},
      );

      expect(result.isHealthy, isFalse);
      expect(result.attempts, 1);
      expect(result.statusCode, 404);
    });

    test('fails when backend returns unhealthy payload with 200 status', () async {
      var fakeNow = DateTime(2026, 11, 27, 18, 0, 0);
      final dio = Dio(BaseOptions(baseUrl: 'https://food-app-backend-foel.onrender.com/'));
      dio.httpClientAdapter = _FakeHttpClientAdapter((_) async {
        return _jsonResponse(200, {
          'success': false,
          'status': 'unhealthy',
          'message': 'Database connection unavailable',
        });
      });

      final result = await ServerHealthService.ensureServerHealthy(
        dio: dio,
        maxWait: const Duration(seconds: 10),
        retryDelay: const Duration(seconds: 5),
        delayFn: (d) async {
          fakeNow = fakeNow.add(d);
        },
        nowFn: () {
          fakeNow = fakeNow.add(const Duration(seconds: 4));
          return fakeNow;
        },
      );

      expect(result.isHealthy, isFalse);
      expect(result.message, contains('Database connection unavailable'));
    });
  });
}
