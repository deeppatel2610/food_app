import 'dart:async';
import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../constants/api_endpoints.dart';
import '../constants/app_constants.dart';
import '../services/local_storage_service.dart';
import 'api_exceptions.dart';

class ApiClient {
  ApiClient._();

  static Dio? _dioInstance;
  static Future<String>? _refreshFuture;

  /// Normalizes a configured base URL by stripping trailing `/api` and
  /// ensuring a single trailing slash.
  static String normalizeBaseUrl(String rawUrl) {
    var baseUrl = rawUrl.trim();
    if (baseUrl.endsWith('/api/')) {
      baseUrl = baseUrl.substring(0, baseUrl.length - 5);
    } else if (baseUrl.endsWith('/api')) {
      baseUrl = baseUrl.substring(0, baseUrl.length - 4);
    }
    if (baseUrl.isEmpty) {
      baseUrl = AppConstants.defaultBaseUrl;
    }
    if (!baseUrl.endsWith('/')) {
      baseUrl = '$baseUrl/';
    }
    return baseUrl;
  }

  /// Resolves the active backend base URL for the current build mode.
  static String resolveBaseUrl({bool? releaseModeOverride}) {
    final isRelease = releaseModeOverride ?? kReleaseMode;
    final String rawUrl;
    if (isRelease) {
      rawUrl = AppConstants.prodApiUrl.isNotEmpty
          ? AppConstants.prodApiUrl
          : AppConstants.devApiUrl;
    } else {
      rawUrl = AppConstants.devApiUrl.isNotEmpty
          ? AppConstants.devApiUrl
          : AppConstants.prodApiUrl;
    }
    return normalizeBaseUrl(rawUrl);
  }

  /// Returns true for release builds or whenever the resolved URL targets prod/Render.
  static bool isProdServerActive({bool? releaseModeOverride}) {
    if (releaseModeOverride ?? kReleaseMode) {
      return true;
    }
    final resolved = resolveBaseUrl(releaseModeOverride: false);
    if (resolved.toLowerCase().contains(AppConstants.renderHostMarker)) {
      return true;
    }
    final prodRaw = AppConstants.prodApiUrl.trim();
    if (prodRaw.isNotEmpty) {
      return resolved == normalizeBaseUrl(prodRaw);
    }
    return false;
  }

  /// Creates an isolated Dio instance configured for startup health probes.
  static Dio createHealthCheckDio({
    Duration timeout = AppConstants.healthCheckAttemptTimeout,
  }) {
    return Dio(
      BaseOptions(
        baseUrl: resolveBaseUrl(),
        connectTimeout: timeout,
        receiveTimeout: timeout,
        sendTimeout: timeout,
        headers: {'Content-Type': 'application/json'},
      ),
    );
  }

  @visibleForTesting
  static void resetForTesting() {
    _dioInstance = null;
    _refreshFuture = null;
  }

  static Dio get dio {
    if (_dioInstance == null) {
      final baseUrl = resolveBaseUrl();

      _dioInstance = Dio(
        BaseOptions(
          baseUrl: baseUrl,
          connectTimeout: AppConstants.connectTimeout,
          receiveTimeout: AppConstants.receiveTimeout,
          headers: {'Content-Type': 'application/json'},
        ),
      );

      _dioInstance!.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) async {
            final skipAuth = options.extra['skipAuth'] == true ||
                options.path.startsWith(ApiEndpoints.authPrefix) ||
                ApiEndpoints.healthCheckCandidates.contains(options.path);
            if (!skipAuth) {
              final token = await LocalStorageService.getAccessToken();
              if (token != null && token.isNotEmpty) {
                options.headers['Authorization'] = 'Bearer $token';
              }
            }
            return handler.next(options);
          },
          onError: (DioException e, handler) async {
            final skipAuth = e.requestOptions.extra['skipAuth'] == true ||
                ApiEndpoints.healthCheckCandidates
                    .contains(e.requestOptions.path);
            if (e.response?.statusCode == 401 && !skipAuth) {
              if (e.requestOptions.path != ApiEndpoints.refresh) {
                try {
                  final newToken = await refreshToken();
                  e.requestOptions.headers['Authorization'] =
                      'Bearer $newToken';
                  final response = await _dioInstance!.fetch(e.requestOptions);
                  return handler.resolve(response);
                } catch (refreshError) {
                  return handler.next(DioException(
                    requestOptions: e.requestOptions,
                    error: refreshError,
                    response: e.response,
                    type: e.type,
                  ));
                }
              }
            }
            return handler.next(e);
          },
        ),
      );
    }
    return _dioInstance!;
  }

  static Future<String> refreshToken() async {
    if (_refreshFuture != null) {
      return _refreshFuture!;
    }

    final future = () async {
      final savedRefreshToken = await LocalStorageService.getRefreshToken();

      if (savedRefreshToken == null || savedRefreshToken.isEmpty) {
        await LocalStorageService.clearSession();
        throw AuthException('No refresh token found. Please log in again.');
      }

      try {
        final response = await dio.post(
          ApiEndpoints.refresh,
          data: {
            'refreshToken': savedRefreshToken,
          },
        );

        final responseData = response.data is Map<String, dynamic>
            ? response.data as Map<String, dynamic>
            : {};

        if (response.statusCode == 200 && responseData['success'] == true) {
          final data = responseData['data'] ?? {};
          final newAccessToken = data['accessToken']?.toString() ?? '';

          if (newAccessToken.isNotEmpty) {
            await LocalStorageService.saveAccessToken(newAccessToken);
            return newAccessToken;
          } else {
            throw AuthException('Invalid access token returned from server.');
          }
        } else {
          await LocalStorageService.clearSession();
          final message = responseData['message'] ??
              'Session expired. Please log in again.';
          throw AuthException(message);
        }
      } on DioException catch (e) {
        if (e.response != null) {
          if (e.response?.statusCode == 403 || e.response?.statusCode == 401) {
            await LocalStorageService.clearSession();
            throw AuthException(
                'Refresh token expired or invalid. Please log in again.');
          }
          final msg = extractErrorMessage(e.response);
          throw ApiException(
            msg ?? 'Session refresh failed.',
            e.response?.statusCode,
          );
        } else {
          throw ApiException(
            'Unable to refresh session. Please check your connection.',
            503,
          );
        }
      } catch (e) {
        if (e is AuthException) rethrow;
        throw ApiException('Unexpected error while refreshing token: $e');
      }
    }();

    _refreshFuture = future;
    try {
      return await future;
    } finally {
      _refreshFuture = null;
    }
  }

  static String? extractErrorMessage(Response? response) {
    if (response == null) return null;
    dynamic data = response.data;
    if (data is String) {
      try {
        data = jsonDecode(data);
      } catch (_) {}
    }
    if (data is Map) {
      final msg = data['message'] ?? data['msg'] ?? data['detail'];
      if (msg != null && msg.toString().trim().isNotEmpty) {
        return msg.toString().trim();
      }
      final err = data['error'];
      if (err != null) {
        if (err is String && err.trim().isNotEmpty) return err.trim();
        if (err is Map) {
          final nested = err['message'] ?? err['msg'] ?? err['detail'];
          if (nested != null && nested.toString().trim().isNotEmpty) {
            return nested.toString().trim();
          }
        }
      }
      final errors = data['errors'];
      if (errors is List && errors.isNotEmpty) {
        final first = errors.first;
        if (first is String && first.trim().isNotEmpty) return first.trim();
        if (first is Map && first['msg'] != null) {
          return first['msg'].toString().trim();
        }
        if (first is Map && first['message'] != null) {
          return first['message'].toString().trim();
        }
      }
    } else if (data is String && data.trim().isNotEmpty) {
      if (!data.trim().startsWith('<')) {
        return data.trim();
      }
    }
    return null;
  }

  static Never handleError(Object error, StackTrace stackTrace) {
    if (error is ApiException) {
      throw error;
    }
    if (error is DioException) {
      final response = error.response;
      if (response != null) {
        final message = extractErrorMessage(response);
        final status = response.statusCode;
        final finalMessage = (message != null && message.isNotEmpty)
            ? message
            : (status != null
                ? 'Request failed with status $status'
                : 'Server error occurred.');

        if (status == 400) {
          throw ValidationException(finalMessage);
        } else if (status == 401 || status == 403) {
          throw AuthException(finalMessage);
        } else {
          throw ApiException(finalMessage, status);
        }
      }

      if (error.error is ApiException) {
        throw error.error as ApiException;
      }

      if (error.type == DioExceptionType.connectionError ||
          (error.error != null &&
              error.error.toString().contains('SocketException'))) {
        throw NetworkException(
            'Unable to connect to backend server. Please check your network connection.');
      } else if (error.type == DioExceptionType.connectionTimeout) {
        throw NetworkException(
            'Connection to backend server timed out. Please check your network connection.');
      } else if (error.type == DioExceptionType.sendTimeout ||
          error.type == DioExceptionType.receiveTimeout) {
        throw ApiException(
            'Server request timed out. Please try again.', 408);
      }

      final errorMsg = error.message;
      if (errorMsg != null &&
          errorMsg.isNotEmpty &&
          !errorMsg.toLowerCase().contains('null')) {
        throw ApiException(errorMsg);
      }
      throw ApiException(
          'Unable to communicate with server. Please try again.');
    }
    throw ApiException('An unexpected error occurred: $error');
  }
}
