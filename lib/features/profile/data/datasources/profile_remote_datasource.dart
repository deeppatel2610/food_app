import 'package:dio/dio.dart';
import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_exceptions.dart';
import '../../../../core/services/local_storage_service.dart';
import '../../../auth/data/models/user_model.dart';
import '../models/ai_bmi_report.dart';

class ProfileRemoteDataSource {
  static final Dio _dio = ApiClient.dio;

  static Future<Map<String, dynamic>> getUserDetails(dynamic id,
      [String? token]) async {
    try {
      final response = await _dio.get(ApiEndpoints.user);
      final responseData = response.data is Map<String, dynamic>
          ? response.data as Map<String, dynamic>
          : {};

      if (responseData['success'] == true) {
        final rawUser = responseData['data'] ?? {};
        final user = UserModel.fromJson(rawUser).toJson();
        await LocalStorageService.saveUserData(user);
        return user;
      } else {
        final message =
            responseData['message'] ?? 'Failed to fetch user details.';
        throw ApiException(message, response.statusCode);
      }
    } catch (e, stack) {
      ApiClient.handleError(e, stack);
    }
  }

  static Future<AiBmiReport> getAiBmiReport({bool refresh = false}) async {
    try {
      final response = await _dio.get(
        ApiEndpoints.aiBmiReport,
        queryParameters: refresh ? {'refresh': 'true'} : null,
      );

      final responseData = response.data is Map<String, dynamic>
          ? response.data as Map<String, dynamic>
          : {};

      if (responseData['success'] == true && responseData['data'] != null) {
        return AiBmiReport.fromJson(
            responseData['data'] as Map<String, dynamic>);
      } else {
        final message =
            responseData['message'] ?? 'Failed to fetch AI BMI health report.';
        throw ApiException(message, response.statusCode);
      }
    } catch (e, stack) {
      ApiClient.handleError(e, stack);
    }
  }

  static Future<Map<String, dynamic>> requestProfileUpdate({
    required Map<String, dynamic> updateData,
    String? token,
  }) async {
    try {
      final options = token != null && token.isNotEmpty
          ? Options(headers: {'Authorization': 'Bearer $token'})
          : null;
      final response = await _dio.put(
        ApiEndpoints.user,
        data: updateData,
        options: options,
      );

      final Map<String, dynamic> responseData =
          response.data is Map<String, dynamic>
              ? response.data as Map<String, dynamic>
              : (response.data is Map
                  ? Map<String, dynamic>.from(response.data as Map)
                  : <String, dynamic>{});

      if (responseData['success'] == true) {
        return responseData;
      } else {
        final message =
            responseData['message'] ?? 'Failed to request profile update.';
        throw ApiException(message, response.statusCode);
      }
    } catch (e, stack) {
      ApiClient.handleError(e, stack);
    }
  }

  static Future<Map<String, dynamic>> verifyProfileUpdateOtp({
    String? otp,
    Map<String, dynamic>? payload,
    String? token,
  }) async {
    try {
      final options = token != null && token.isNotEmpty
          ? Options(headers: {'Authorization': 'Bearer $token'})
          : null;
      final body = payload ?? {'otp': (otp ?? '').trim()};
      final response = await _dio.put(
        ApiEndpoints.user,
        data: body,
        options: options,
      );

      final Map<String, dynamic> responseData =
          response.data is Map<String, dynamic>
              ? response.data as Map<String, dynamic>
              : (response.data is Map
                  ? Map<String, dynamic>.from(response.data as Map)
                  : <String, dynamic>{});

      if (responseData['success'] == true) {
        final rawUser = responseData['data'] ?? {};
        final user = UserModel.fromJson(rawUser).toJson();
        await LocalStorageService.saveUserData(user);

        return {
          'success': true,
          'message':
              responseData['message'] ?? 'User profile updated successfully.',
          'user': user,
          'data': rawUser,
        };
      } else {
        final message =
            responseData['message'] ?? 'Invalid or expired OTP code.';
        throw ApiException(message, response.statusCode);
      }
    } catch (e, stack) {
      ApiClient.handleError(e, stack);
    }
  }

  static Future<Map<String, dynamic>> editUserProfile({
    required String firstName,
    required String lastName,
    required String username,
    required String email,
    required int age,
    required double weight,
    required double height,
    required String bloodGroup,
    required String healthConditions,
    String? token,
  }) async {
    try {
      final response = await _dio.put(
        ApiEndpoints.user,
        data: {
          'first_name': firstName,
          'firstName': firstName,
          'last_name': lastName,
          'lastName': lastName,
          'username': username,
          'email': email,
          'age': age,
          'weight': weight,
          'height': height,
          'blood_group': bloodGroup,
          'bloodGroup': bloodGroup,
          'health_problem': healthConditions,
          'healthProblem': healthConditions,
        },
      );

      final responseData = response.data is Map<String, dynamic>
          ? response.data as Map<String, dynamic>
          : {};

      if (responseData['success'] == true) {
        final rawUser = responseData['data'] ?? {};
        final user = UserModel.fromJson(rawUser).toJson();
        await LocalStorageService.saveUserData(user);
        return user;
      } else {
        final message =
            responseData['message'] ?? 'Failed to update user profile.';
        throw ApiException(message, response.statusCode);
      }
    } catch (e, stack) {
      ApiClient.handleError(e, stack);
    }
  }
}

/// Preserves direct ProfileService PUT calls used by EditProfileScreen.
class ProfileService {
  final Dio _dio;

  ProfileService([Dio? dio]) : _dio = dio ?? ApiClient.dio;

  Future<Map<String, dynamic>> requestProfileUpdate({
    required String token,
    required Map<String, dynamic> updateData,
  }) async {
    final response = await _dio.put(
      '/api/user',
      data: updateData,
      options: Options(
        headers: {
          if (token.isNotEmpty) 'Authorization': 'Bearer $token',
        },
      ),
    );
    if (response.data is Map<String, dynamic>) {
      return response.data as Map<String, dynamic>;
    }
    return Map<String, dynamic>.from(response.data as Map);
  }

  Future<Map<String, dynamic>> verifyProfileUpdateOtp({
    required String token,
    String? otp,
    Map<String, dynamic>? payload,
  }) async {
    final body = payload ?? {'otp': (otp ?? '').trim()};
    final response = await _dio.put(
      '/api/user',
      data: body,
      options: Options(
        headers: {
          if (token.isNotEmpty) 'Authorization': 'Bearer $token',
        },
      ),
    );
    if (response.data is Map<String, dynamic>) {
      return response.data as Map<String, dynamic>;
    }
    return Map<String, dynamic>.from(response.data as Map);
  }
}
