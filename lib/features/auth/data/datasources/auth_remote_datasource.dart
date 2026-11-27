import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_exceptions.dart';
import '../../../../core/services/local_storage_service.dart';
import '../../../profile/data/datasources/profile_remote_datasource.dart';
import '../models/user_model.dart';

class AuthRemoteDataSource {
  AuthRemoteDataSource._();

  static Future<String?> getStoredToken() =>
      LocalStorageService.getAccessToken();

  static Future<bool> isLoggedIn() => LocalStorageService.hasAccessToken();

  static Future<Map<String, dynamic>?> getSavedUserData() async {
    final rawUser = await LocalStorageService.getRawUserData();
    if (rawUser != null) {
      return UserModel.fromJson(rawUser).toJson();
    }
    return null;
  }

  static Future<void> logout() => LocalStorageService.clearSession();

  static Future<String> refreshToken() => ApiClient.refreshToken();

  static Future<Map<String, dynamic>> login(
      String identifier, String password) async {
    try {
      final response = await ApiClient.dio.post(
        ApiEndpoints.login,
        data: {
          'identifier': identifier,
          'password': password,
        },
      );

      final responseData = response.data is Map<String, dynamic>
          ? response.data as Map<String, dynamic>
          : {};

      if (responseData['success'] == true) {
        final data = responseData['data'] ?? {};
        final accessToken = data['accessToken'] ?? '';
        final refreshToken = data['refreshToken'] ?? '';
        final userId = data['userId'] ??
            (data['user'] != null ? data['user']['id'] : null);

        await LocalStorageService.saveTokens(
          accessToken: accessToken,
          refreshToken: refreshToken,
        );

        Map<String, dynamic> user = {};
        if (data['user'] != null && data['user'] is Map) {
          user = UserModel.fromJson(data['user']).toJson();
          await LocalStorageService.saveUserData(user);
        } else if (userId != null) {
          user = await ProfileRemoteDataSource.getUserDetails(userId);
        }

        return {
          'status': 'success',
          'token': accessToken,
          'user': user,
        };
      } else {
        final message = responseData['message'] ??
            'Login failed. Please check your credentials.';
        throw ApiException(message, response.statusCode);
      }
    } catch (e, stack) {
      ApiClient.handleError(e, stack);
    }
  }

  static Future<Map<String, dynamic>> loginWithGoogle({
    String? idToken,
    String? googleId,
    String? email,
    String? firstName,
    String? lastName,
    bool bypassVerification = false,
  }) async {
    try {
      final response = await ApiClient.dio.post(
        ApiEndpoints.googleAuth,
        data: {
          if (idToken != null) 'idToken': idToken,
          if (googleId != null) 'googleId': googleId,
          if (email != null) 'email': email,
          if (firstName != null) 'firstName': firstName,
          if (lastName != null) 'lastName': lastName,
          'bypassVerification': bypassVerification,
        },
      );

      final responseData = response.data is Map<String, dynamic>
          ? response.data as Map<String, dynamic>
          : {};

      if (responseData['success'] == true) {
        final data = responseData['data'] ?? {};
        final accessToken = data['accessToken'] ?? '';
        final refreshToken = data['refreshToken'] ?? '';
        final userId = data['userId'];

        await LocalStorageService.saveTokens(
          accessToken: accessToken,
          refreshToken: refreshToken,
        );

        Map<String, dynamic> user = {};
        if (data['user'] != null && data['user'] is Map) {
          user = UserModel.fromJson(data['user']).toJson();
          await LocalStorageService.saveUserData(user);
        } else if (userId != null) {
          user = await ProfileRemoteDataSource.getUserDetails(userId);
        }

        return {
          'status': 'success',
          'token': accessToken,
          'user': user,
          'isNewUser': data['isNewUser'] ?? false,
        };
      } else {
        final message =
            responseData['message'] ?? 'Google authentication failed.';
        throw ApiException(message, response.statusCode);
      }
    } catch (e, stack) {
      ApiClient.handleError(e, stack);
    }
  }

  static Future<Map<String, dynamic>> register({
    required String firstName,
    required String lastName,
    required String username,
    required String email,
    required String password,
    required int age,
    required double weight,
    required double height,
    required String bloodGroup,
    List<String>? healthConditions,
    String? additionalConcerns,
  }) async {
    try {
      final healthProblemList = <String>[];
      if (healthConditions != null && healthConditions.isNotEmpty) {
        healthProblemList.addAll(healthConditions);
      }
      if (additionalConcerns != null && additionalConcerns.isNotEmpty) {
        healthProblemList.add(additionalConcerns);
      }
      final healthProblem =
          healthProblemList.isNotEmpty ? healthProblemList.join(', ') : 'None';

      final response = await ApiClient.dio.post(
        ApiEndpoints.register,
        data: {
          'first_name': firstName,
          'firstName': firstName,
          'last_name': lastName,
          'lastName': lastName,
          'username': username,
          'email': email,
          'password': password,
          'age': age,
          'weight': weight,
          'height': height,
          'blood_group': bloodGroup,
          'bloodGroup': bloodGroup,
          'health_problem': healthProblem,
          'healthProblem': healthProblem,
        },
      );

      final responseData = response.data is Map<String, dynamic>
          ? response.data as Map<String, dynamic>
          : {};

      if (responseData['success'] == true) {
        return {
          'status': 'success',
          'message': responseData['message'] ??
              'OTP verification code sent to your email!',
          'email': email,
          'data': responseData['data'],
        };
      } else {
        final message = responseData['message'] ??
            'Registration failed. Please check inputs.';
        throw ApiException(message, response.statusCode);
      }
    } catch (e, stack) {
      ApiClient.handleError(e, stack);
    }
  }

  static Future<Map<String, dynamic>> verifyOtp({
    required String email,
    required String otp,
  }) async {
    try {
      final response = await ApiClient.dio.post(
        ApiEndpoints.verifyOtp,
        data: {
          'email': email,
          'otp': otp,
        },
      );

      final responseData = response.data is Map<String, dynamic>
          ? response.data as Map<String, dynamic>
          : {};

      if (responseData['success'] == true) {
        final data = responseData['data'] ?? {};
        final accessToken = data['accessToken'] ?? '';
        final refreshToken = data['refreshToken'] ?? '';
        final userId = data['userId'] ??
            (data['user'] != null ? data['user']['id'] : null);

        if (accessToken.isNotEmpty) {
          await LocalStorageService.saveAccessToken(accessToken);
        }
        if (refreshToken.isNotEmpty) {
          await LocalStorageService.saveTokens(
            accessToken: accessToken.isNotEmpty
                ? accessToken
                : (await LocalStorageService.getAccessToken() ?? ''),
            refreshToken: refreshToken,
          );
        }
        if (userId != null) {
          await LocalStorageService.saveUserId(userId.toString());
        }

        Map<String, dynamic> user = {};
        if (data['user'] != null && data['user'] is Map) {
          user = UserModel.fromJson(data['user']).toJson();
          await LocalStorageService.saveUserData(user);
        } else if (userId != null) {
          try {
            user = await ProfileRemoteDataSource.getUserDetails(userId);
          } catch (_) {
            user = {'id': userId, 'email': email};
          }
        }

        return {
          'status': 'success',
          'message': responseData['message'] ??
              'Email verified and user registered successfully.',
          'accessToken': accessToken,
          'refreshToken': refreshToken,
          'userId': userId,
          'user': user,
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

  static Future<Map<String, dynamic>> resendOtp({
    required String email,
  }) async {
    try {
      final response = await ApiClient.dio.post(
        ApiEndpoints.resendOtp,
        data: {
          'email': email,
        },
      );

      final responseData = response.data is Map<String, dynamic>
          ? response.data as Map<String, dynamic>
          : {};

      if (responseData['success'] == true) {
        return {
          'status': 'success',
          'message': responseData['message'] ??
              'A new 6-digit OTP code has been sent to your email.',
        };
      } else {
        final message = responseData['message'] ??
            'Failed to resend OTP. Please try again.';
        throw ApiException(message, response.statusCode);
      }
    } catch (e, stack) {
      ApiClient.handleError(e, stack);
    }
  }

  static Future<Map<String, dynamic>> forgotPassword(String email) async {
    try {
      final response = await ApiClient.dio.post(
        ApiEndpoints.forgotPassword,
        data: {
          'email': email.trim(),
        },
      );

      final Map<String, dynamic> responseData =
          response.data is Map<String, dynamic>
              ? response.data as Map<String, dynamic>
              : <String, dynamic>{};

      if (responseData['success'] == true) {
        return responseData;
      } else {
        final message =
            responseData['message'] ?? 'Failed to send password reset code.';
        throw ApiException(message, response.statusCode);
      }
    } catch (e, stack) {
      ApiClient.handleError(e, stack);
    }
  }

  static Future<Map<String, dynamic>> resetPassword({
    required String email,
    required String otp,
    required String password,
  }) async {
    try {
      final response = await ApiClient.dio.post(
        ApiEndpoints.resetPassword,
        data: {
          'email': email.trim(),
          'otp': otp.trim(),
          'password': password,
        },
      );

      final Map<String, dynamic> responseData =
          response.data is Map<String, dynamic>
              ? response.data as Map<String, dynamic>
              : <String, dynamic>{};

      if (responseData['success'] == true) {
        final data = responseData['data'] is Map<String, dynamic>
            ? responseData['data'] as Map<String, dynamic>
            : <String, dynamic>{};
        final accessToken = data['accessToken']?.toString() ?? '';
        final refreshToken = data['refreshToken']?.toString() ?? '';
        final userId = data['userId'] ??
            (data['user'] != null ? data['user']['id'] : null);

        if (accessToken.isNotEmpty) {
          await LocalStorageService.saveAccessToken(accessToken);
        }
        if (refreshToken.isNotEmpty) {
          await LocalStorageService.saveTokens(
            accessToken: accessToken.isNotEmpty
                ? accessToken
                : (await LocalStorageService.getAccessToken() ?? ''),
            refreshToken: refreshToken,
          );
        }
        if (userId != null) {
          await LocalStorageService.saveUserId(userId.toString());
        }

        Map<String, dynamic> user = {};
        if (data['user'] != null && data['user'] is Map) {
          user = UserModel.fromJson(data['user']).toJson();
          await LocalStorageService.saveUserData(user);
        } else if (userId != null) {
          try {
            user = await ProfileRemoteDataSource.getUserDetails(userId);
          } catch (_) {
            user = {'id': userId, 'email': email};
          }
        }

        return {
          'status': 'success',
          'message': responseData['message'] ??
              'Password has been reset successfully. You are now logged in.',
          'accessToken': accessToken,
          'refreshToken': refreshToken,
          'userId': userId,
          'user': user,
        };
      } else {
        final message =
            responseData['message'] ?? 'Failed to reset password.';
        throw ApiException(message, response.statusCode);
      }
    } catch (e, stack) {
      ApiClient.handleError(e, stack);
    }
  }
}
