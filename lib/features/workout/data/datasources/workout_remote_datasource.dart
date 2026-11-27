import 'package:flutter/foundation.dart';
import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_exceptions.dart';

class WorkoutRemoteDataSource {
  WorkoutRemoteDataSource._();

  static Future<List<Map<String, dynamic>>> getWorkoutTypes() async {
    try {
      final response = await ApiClient.dio.get(ApiEndpoints.workoutTypes);

      final Map<String, dynamic> responseData =
          response.data is Map<String, dynamic>
              ? response.data as Map<String, dynamic>
              : <String, dynamic>{};

      if (responseData['success'] == true) {
        final rawData = responseData['data'];
        final List<dynamic> list = rawData is List ? rawData : [];
        final List<Map<String, dynamic>> result = [];
        final String originUrl = ApiClient.dio.options.baseUrl.endsWith('/')
            ? ApiClient.dio.options.baseUrl
                .substring(0, ApiClient.dio.options.baseUrl.length - 1)
            : ApiClient.dio.options.baseUrl;

        for (var item in list) {
          if (item is Map<String, dynamic>) {
            String iconUrl = item['iconUrl']?.toString() ?? '';
            if (iconUrl.isNotEmpty && !iconUrl.startsWith('http')) {
              iconUrl = iconUrl.startsWith('/')
                  ? '$originUrl$iconUrl'
                  : '$originUrl/$iconUrl';
            }
            result.add({
              'id': item['id'],
              'name': item['name'] ?? '',
              'category': item['category'] ?? '',
              'iconUrl': iconUrl,
              'isGpsEnabled': item['isGpsEnabled'] ?? false,
            });
          }
        }
        return result;
      } else {
        final message =
            responseData['message'] ?? 'Failed to retrieve workout types.';
        throw ApiException(message, response.statusCode);
      }
    } catch (e, stack) {
      ApiClient.handleError(e, stack);
    }
  }

  static Future<Map<String, dynamic>> startWorkout(
    int workoutTypeId, {
    String status = 'in_progress',
  }) async {
    try {
      final response = await ApiClient.dio.post(
        ApiEndpoints.workoutStart,
        data: {
          'workoutTypeId': workoutTypeId,
          'status': status,
        },
      );

      final Map<String, dynamic> responseData =
          response.data is Map<String, dynamic>
              ? response.data as Map<String, dynamic>
              : <String, dynamic>{};

      if (responseData['success'] == true && responseData['data'] != null) {
        return responseData['data'] as Map<String, dynamic>;
      } else {
        final message =
            responseData['message'] ?? 'Failed to start workout session.';
        throw ApiException(message, response.statusCode);
      }
    } catch (e, stack) {
      ApiClient.handleError(e, stack);
    }
  }

  static Future<bool> saveWorkoutLocations(
    int workoutId,
    List<Map<String, dynamic>> locations,
  ) async {
    try {
      final response = await ApiClient.dio.post(
        ApiEndpoints.workoutLocation,
        data: {
          'workoutId': workoutId,
          'locations': locations,
        },
      );

      final Map<String, dynamic> responseData =
          response.data is Map<String, dynamic>
              ? response.data as Map<String, dynamic>
              : <String, dynamic>{};

      return responseData['success'] == true;
    } catch (e, stack) {
      ApiClient.handleError(e, stack);
    }
  }

  static Future<Map<String, dynamic>> finishWorkoutSession(
    int workoutId,
    Map<String, dynamic> finishData,
  ) async {
    try {
      final response = await ApiClient.dio.post(
        ApiEndpoints.workoutStop,
        data: {
          'workoutId': workoutId,
          ...finishData,
        },
      );

      final Map<String, dynamic> responseData =
          response.data is Map<String, dynamic>
              ? response.data as Map<String, dynamic>
              : <String, dynamic>{};

      if (responseData['success'] == true && responseData['data'] != null) {
        return responseData['data'] as Map<String, dynamic>;
      } else {
        final message =
            responseData['message'] ?? 'Failed to complete workout session.';
        throw ApiException(message, response.statusCode);
      }
    } catch (e, stack) {
      ApiClient.handleError(e, stack);
    }
  }

  static Future<bool> cancelWorkoutSession(int workoutId) async {
    try {
      final response = await ApiClient.dio.post(
        ApiEndpoints.workoutStop,
        data: {
          'workoutId': workoutId,
          'status': 'cancelled',
        },
      );
      final Map<String, dynamic> responseData =
          response.data is Map<String, dynamic>
              ? response.data as Map<String, dynamic>
              : <String, dynamic>{};
      return responseData['success'] == true;
    } catch (e) {
      debugPrint('Failed to cancel workout session in backend: $e');
      return false;
    }
  }

  static Future<Map<String, dynamic>> updateWorkoutStatus({
    required int workoutId,
    required String status,
    int? durationSeconds,
    double? distanceMeters,
    double? caloriesBurned,
    double? elevationGainMeters,
    double? averageSpeedMps,
    int? averagePaceSecPerKm,
    String? notes,
  }) async {
    try {
      final response = await ApiClient.dio.put(
        ApiEndpoints.workoutStatus,
        data: {
          'workoutId': workoutId,
          'status': status,
          if (durationSeconds != null) 'durationSeconds': durationSeconds,
          if (distanceMeters != null) 'distanceMeters': distanceMeters,
          if (caloriesBurned != null) 'caloriesBurned': caloriesBurned,
          if (elevationGainMeters != null)
            'elevationGainMeters': elevationGainMeters,
          if (averageSpeedMps != null) 'averageSpeedMps': averageSpeedMps,
          if (averagePaceSecPerKm != null)
            'averagePaceSecPerKm': averagePaceSecPerKm,
          if (notes != null) 'notes': notes,
        },
      );

      final Map<String, dynamic> responseData =
          response.data is Map<String, dynamic>
              ? response.data as Map<String, dynamic>
              : <String, dynamic>{};

      if (responseData['success'] == true && responseData['data'] != null) {
        return responseData['data'] as Map<String, dynamic>;
      } else {
        final message =
            responseData['message'] ?? 'Failed to update workout status.';
        throw ApiException(message, response.statusCode);
      }
    } catch (e, stack) {
      ApiClient.handleError(e, stack);
    }
  }

  static Future<Map<String, dynamic>?> getActiveWorkout() async {
    try {
      final response = await ApiClient.dio.get(ApiEndpoints.workoutActive);
      final Map<String, dynamic> responseData =
          response.data is Map<String, dynamic>
              ? response.data as Map<String, dynamic>
              : <String, dynamic>{};

      if (responseData['success'] == true && responseData['data'] != null) {
        return Map<String, dynamic>.from(
            responseData['data'] as Map<String, dynamic>);
      }
      return null;
    } catch (e) {
      debugPrint('Failed to get active workout: ');
      return null;
    }
  }

  static Future<List<Map<String, dynamic>>> getWorkoutHistory() async {
    try {
      final response = await ApiClient.dio.get(ApiEndpoints.workoutHistory);

      final Map<String, dynamic> responseData =
          response.data is Map<String, dynamic>
              ? response.data as Map<String, dynamic>
              : <String, dynamic>{};

      if (responseData['success'] == true) {
        final rawData = responseData['data'];
        final List<dynamic> list = rawData is List ? rawData : [];
        final List<Map<String, dynamic>> result = [];

        for (var item in list) {
          if (item is Map<String, dynamic>) {
            result.add(Map<String, dynamic>.from(item));
          }
        }
        return result;
      } else {
        final message =
            responseData['message'] ?? 'Failed to retrieve workout history.';
        throw ApiException(message, response.statusCode);
      }
    } catch (e, stack) {
      ApiClient.handleError(e, stack);
    }
  }

  static Future<List<Map<String, dynamic>>> getWorkoutLocations(
      int workoutId) async {
    try {
      final response =
          await ApiClient.dio.get(ApiEndpoints.workoutLocations(workoutId));
      final Map<String, dynamic> responseData =
          response.data is Map<String, dynamic>
              ? response.data as Map<String, dynamic>
              : <String, dynamic>{};

      if (responseData['success'] == true) {
        final rawData =
            responseData['data'] ?? responseData['locations'] ?? [];
        final List<dynamic> list = rawData is List
            ? rawData
            : (rawData is Map && rawData['locations'] is List
                ? rawData['locations']
                : []);
        return list
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }
      return [];
    } catch (e) {
      debugPrint('Failed to load workout locations: $e');
      return [];
    }
  }
}
