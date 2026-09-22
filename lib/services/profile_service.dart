import 'package:dio/dio.dart';
import 'api_service.dart';

class ProfileService {
  final Dio _dio;

  ProfileService([Dio? dio]) : _dio = dio ?? ApiService.dio;

  /// Step 1: Send updated details and trigger OTP to email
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

  /// Step 2: Submit OTP(s) to confirm and finalize updates
  /// Supports single OTP { "otp": "..." } or dual email OTP { "old_email_otp": "...", "new_email_otp": "..." }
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
