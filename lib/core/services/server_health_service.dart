import 'dart:convert';
import 'package:dio/dio.dart';
import '../constants/api_endpoints.dart';
import '../constants/app_constants.dart';
import '../constants/app_strings.dart';
import '../network/api_client.dart';

enum ServerHealthState {
  checking,
  wakingUp,
  healthy,
  unhealthy,
}

class ServerHealthProgress {
  final int attempt;
  final Duration elapsed;
  final Duration maxWait;
  final ServerHealthState state;
  final String message;

  const ServerHealthProgress({
    required this.attempt,
    required this.elapsed,
    required this.maxWait,
    required this.state,
    required this.message,
  });
}

class ServerHealthResult {
  final bool isHealthy;
  final String? activeEndpoint;
  final int? statusCode;
  final String message;
  final int attempts;
  final Duration elapsed;

  const ServerHealthResult({
    required this.isHealthy,
    required this.message,
    required this.attempts,
    required this.elapsed,
    this.activeEndpoint,
    this.statusCode,
  });
}

typedef StartupHealthCheckRunner = Future<ServerHealthResult> Function({
  void Function(ServerHealthProgress progress)? onProgress,
});

/// Verifies backend availability before entering production screens, retrying
/// through Render cold starts using `/api/health` and `/health`.
class ServerHealthService {
  ServerHealthService._();

  static bool shouldCheckOnStartup({bool? releaseModeOverride}) {
    return ApiClient.isProdServerActive(
      releaseModeOverride: releaseModeOverride,
    );
  }

  /// Calls health check endpoints with cold-start retry backoff until the
  /// backend responds cleanly or [maxWait] is exhausted.
  static Future<ServerHealthResult> ensureServerHealthy({
    Dio? dio,
    Duration maxWait = AppConstants.healthCheckMaxWait,
    Duration attemptTimeout = AppConstants.healthCheckAttemptTimeout,
    Duration retryDelay = AppConstants.healthCheckRetryDelay,
    Future<void> Function(Duration)? delayFn,
    DateTime Function()? nowFn,
    void Function(ServerHealthProgress progress)? onProgress,
  }) async {
    final clock = nowFn ?? DateTime.now;
    final delay = delayFn ?? Future<void>.delayed;
    final client = dio ?? ApiClient.createHealthCheckDio(timeout: attemptTimeout);
    final startedAt = clock();

    var attempt = 0;
    String lastErrorMessage = AppStrings.serverUnreachableMessage;
    int? lastStatusCode;

    while (true) {
      attempt += 1;
      final elapsedBeforeAttempt = clock().difference(startedAt);
      final isFirstAttempt = attempt == 1;

      onProgress?.call(
        ServerHealthProgress(
          attempt: attempt,
          elapsed: elapsedBeforeAttempt,
          maxWait: maxWait,
          state: isFirstAttempt
              ? ServerHealthState.checking
              : ServerHealthState.wakingUp,
          message: isFirstAttempt
              ? AppStrings.serverCheckingMessage
              : AppStrings.serverWakingMessage,
        ),
      );

      final outcome = await _probeCandidates(
        client: client,
        attemptTimeout: attemptTimeout,
      );

      final elapsedAfterAttempt = clock().difference(startedAt);

      if (outcome.isHealthy) {
        onProgress?.call(
          ServerHealthProgress(
            attempt: attempt,
            elapsed: elapsedAfterAttempt,
            maxWait: maxWait,
            state: ServerHealthState.healthy,
            message: outcome.message,
          ),
        );
        return ServerHealthResult(
          isHealthy: true,
          activeEndpoint: outcome.endpoint,
          statusCode: outcome.statusCode,
          message: outcome.message,
          attempts: attempt,
          elapsed: elapsedAfterAttempt,
        );
      }

      lastErrorMessage = outcome.message;
      lastStatusCode = outcome.statusCode;

      if (outcome.allNotFound) {
        break;
      }

      final remaining = maxWait - elapsedAfterAttempt;
      if (remaining <= Duration.zero) {
        break;
      }

      final waitDuration = remaining < retryDelay ? remaining : retryDelay;
      onProgress?.call(
        ServerHealthProgress(
          attempt: attempt,
          elapsed: elapsedAfterAttempt,
          maxWait: maxWait,
          state: ServerHealthState.wakingUp,
          message: AppStrings.serverWakingMessage,
        ),
      );
      await delay(waitDuration);
    }

    final totalElapsed = clock().difference(startedAt);
    onProgress?.call(
      ServerHealthProgress(
        attempt: attempt,
        elapsed: totalElapsed,
        maxWait: maxWait,
        state: ServerHealthState.unhealthy,
        message: lastErrorMessage,
      ),
    );
    return ServerHealthResult(
      isHealthy: false,
      statusCode: lastStatusCode,
      message: lastErrorMessage,
      attempts: attempt,
      elapsed: totalElapsed,
    );
  }

  static Future<_ProbeOutcome> _probeCandidates({
    required Dio client,
    required Duration attemptTimeout,
  }) async {
    int notFoundCount = 0;
    String lastError = AppStrings.serverUnreachableMessage;
    int? lastStatusCode;

    for (final endpoint in ApiEndpoints.healthCheckCandidates) {
      try {
        final response = await client.get(
          endpoint,
          options: Options(
            sendTimeout: attemptTimeout,
            receiveTimeout: attemptTimeout,
            extra: const {'skipAuth': true},
          ),
        );

        final statusCode = response.statusCode ?? 200;
        if (statusCode >= 200 && statusCode < 300) {
          if (_isHealthyPayload(response.data)) {
            return _ProbeOutcome(
              isHealthy: true,
              endpoint: endpoint,
              statusCode: statusCode,
              message: 'Server is online',
            );
          }
          lastStatusCode = statusCode;
          lastError = ApiClient.extractErrorMessage(response) ??
              'Server reported an unhealthy status.';
          // Server responded cleanly with unhealthy JSON; no need to treat as 404.
          return _ProbeOutcome(
            isHealthy: false,
            endpoint: endpoint,
            statusCode: lastStatusCode,
            message: lastError,
          );
        }
      } on DioException catch (e) {
        final status = e.response?.statusCode;
        lastStatusCode = status;

        if (status == 404) {
          notFoundCount += 1;
          lastError = 'Health endpoint not found (404).';
          continue;
        }

        lastError = _describeDioFailure(e);
        // On timeouts, connection errors, or 5xx while Render boots, end this
        // attempt and let the retry loop back off before probing again.
        return _ProbeOutcome(
          isHealthy: false,
          endpoint: endpoint,
          statusCode: status,
          message: lastError,
        );
      } catch (e) {
        lastError = 'Unexpected health check error: $e';
        return _ProbeOutcome(
          isHealthy: false,
          endpoint: endpoint,
          message: lastError,
        );
      }
    }

    final allNotFound =
        notFoundCount == ApiEndpoints.healthCheckCandidates.length;
    return _ProbeOutcome(
      isHealthy: false,
      allNotFound: allNotFound,
      statusCode: lastStatusCode,
      message: allNotFound
          ? 'Health endpoint not found on server (checked /api/health and /health).'
          : lastError,
    );
  }

  static bool _isHealthyPayload(dynamic data) {
    dynamic normalized = data;
    if (normalized is String) {
      final trimmed = normalized.trim();
      if (trimmed.isEmpty) return true;
      if (trimmed.startsWith('{') || trimmed.startsWith('[')) {
        try {
          normalized = jsonDecode(trimmed);
        } catch (_) {
          return true;
        }
      } else {
        return true;
      }
    }

    if (normalized is Map) {
      if (normalized['success'] == false || normalized['ok'] == false) {
        return false;
      }
      final status = normalized['status']?.toString().toLowerCase().trim();
      if (status != null &&
          const {'error', 'fail', 'failed', 'unhealthy', 'down'}
              .contains(status)) {
        return false;
      }
    }

    return true;
  }

  static String _describeDioFailure(DioException e) {
    final status = e.response?.statusCode;
    final extracted = ApiClient.extractErrorMessage(e.response);
    if (status != null) {
      if (status == 502 || status == 503 || status == 504) {
        return 'Production server is waking up (HTTP $status).';
      }
      return extracted ?? 'Server health check failed (HTTP $status).';
    }
    if (e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.receiveTimeout ||
        e.type == DioExceptionType.sendTimeout) {
      return 'Server is taking longer to wake up (connection timed out).';
    }
    if (e.type == DioExceptionType.connectionError) {
      return AppStrings.defaultNetworkError;
    }
    return e.message ?? AppStrings.serverUnreachableMessage;
  }
}

class _ProbeOutcome {
  final bool isHealthy;
  final bool allNotFound;
  final String? endpoint;
  final int? statusCode;
  final String message;

  const _ProbeOutcome({
    required this.isHealthy,
    required this.message,
    this.allNotFound = false,
    this.endpoint,
    this.statusCode,
  });
}
