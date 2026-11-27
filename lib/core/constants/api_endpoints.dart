class ApiEndpoints {
  ApiEndpoints._();

  /// Health
  static const String apiHealth = 'api/health';
  static const String health = 'health';
  static const List<String> healthCheckCandidates = [apiHealth, health];

  /// Auth
  static const String authPrefix = 'api/auth/';
  static const String login = 'api/auth/login';
  static const String register = 'api/auth/register';
  static const String refresh = 'api/auth/refresh';
  static const String forgotPassword = 'api/auth/forgot-password';
  static const String resetPassword = 'api/auth/reset-password';
  static const String verifyOtp = 'api/auth/verify-otp';
  static const String resendOtp = 'api/auth/resend-otp';
  static const String googleAuth = 'api/auth/google';

  /// User
  static const String user = 'api/user';
  static const String aiBmiReport = 'api/user/ai-bmi-report';

  /// Food
  static const String foodAnalyze = 'api/food/analyze';
  static const String foodHistory = 'api/food/history';

  /// Workout
  static const String workoutTypes = 'api/workout/types';
  static const String workoutStart = 'api/workout/start';
  static const String workoutActive = 'api/workout/active';
  static const String workoutLocation = 'api/workout/location';
  static const String workoutStop = 'api/workout/stop';
  static const String workoutHistory = 'api/workout/history';
  static const String workoutStatus = 'api/workout/status';

  static String workoutStatusWithId(dynamic workoutId) =>
      'api/workout/status/$workoutId';
  static String workoutLocations(dynamic workoutId) =>
      'api/workout/locations/$workoutId';
  static String foodHistoryItem(dynamic id) => 'api/food/history/$id';
}
