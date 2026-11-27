import '../datasources/auth_remote_datasource.dart';

class AuthRepository {
  AuthRepository._();

  static Future<String?> getStoredToken() =>
      AuthRemoteDataSource.getStoredToken();

  static Future<bool> isLoggedIn() => AuthRemoteDataSource.isLoggedIn();

  static Future<Map<String, dynamic>?> getSavedUserData() =>
      AuthRemoteDataSource.getSavedUserData();

  static Future<void> logout() => AuthRemoteDataSource.logout();

  static Future<Map<String, dynamic>> login(
          String identifier, String password) =>
      AuthRemoteDataSource.login(identifier, password);

  static Future<Map<String, dynamic>> loginWithGoogle({
    String? idToken,
    String? googleId,
    String? email,
    String? firstName,
    String? lastName,
    bool bypassVerification = false,
  }) =>
      AuthRemoteDataSource.loginWithGoogle(
        idToken: idToken,
        googleId: googleId,
        email: email,
        firstName: firstName,
        lastName: lastName,
        bypassVerification: bypassVerification,
      );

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
  }) =>
      AuthRemoteDataSource.register(
        firstName: firstName,
        lastName: lastName,
        username: username,
        email: email,
        password: password,
        age: age,
        weight: weight,
        height: height,
        bloodGroup: bloodGroup,
        healthConditions: healthConditions,
        additionalConcerns: additionalConcerns,
      );

  static Future<Map<String, dynamic>> verifyOtp({
    required String email,
    required String otp,
  }) =>
      AuthRemoteDataSource.verifyOtp(email: email, otp: otp);

  static Future<Map<String, dynamic>> resendOtp({required String email}) =>
      AuthRemoteDataSource.resendOtp(email: email);

  static Future<Map<String, dynamic>> forgotPassword(String email) =>
      AuthRemoteDataSource.forgotPassword(email);

  static Future<Map<String, dynamic>> resetPassword({
    required String email,
    required String otp,
    required String password,
  }) =>
      AuthRemoteDataSource.resetPassword(
        email: email,
        otp: otp,
        password: password,
      );
}
