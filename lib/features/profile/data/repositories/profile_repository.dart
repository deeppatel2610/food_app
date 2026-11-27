import '../datasources/profile_remote_datasource.dart';
import '../models/ai_bmi_report.dart';

class ProfileRepository {
  ProfileRepository._();

  static Future<Map<String, dynamic>> getUserDetails(dynamic id,
          [String? token]) =>
      ProfileRemoteDataSource.getUserDetails(id, token);

  static Future<AiBmiReport> getAiBmiReport({bool refresh = false}) =>
      ProfileRemoteDataSource.getAiBmiReport(refresh: refresh);

  static Future<Map<String, dynamic>> requestProfileUpdate({
    required Map<String, dynamic> updateData,
    String? token,
  }) =>
      ProfileRemoteDataSource.requestProfileUpdate(
        updateData: updateData,
        token: token,
      );

  static Future<Map<String, dynamic>> verifyProfileUpdateOtp({
    String? otp,
    Map<String, dynamic>? payload,
    String? token,
  }) =>
      ProfileRemoteDataSource.verifyProfileUpdateOtp(
        otp: otp,
        payload: payload,
        token: token,
      );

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
  }) =>
      ProfileRemoteDataSource.editUserProfile(
        firstName: firstName,
        lastName: lastName,
        username: username,
        email: email,
        age: age,
        weight: weight,
        height: height,
        bloodGroup: bloodGroup,
        healthConditions: healthConditions,
        token: token,
      );
}
