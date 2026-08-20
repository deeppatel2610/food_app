class ApiEndpoints {
  /// auth
  static const String authPrefix = 'api/auth/';
  static const String login = 'api/auth/login';
  static const String register = 'api/auth/register';
  static const String refresh = 'api/auth/refresh';
  static const String forgotPassword = 'api/auth/forgot-password';
  static const String resetPassword = 'api/auth/reset-password';
  static const String googleAuth = 'api/auth/google';

  /// user
  static const String user = 'api/user';

  /// food
  static const String foodAnalyze = 'api/food/analyze';
  static const String foodHistory = 'api/food/history';

  /// community
  static const String community = 'api/community';
  static const String myPosts = 'api/community/my-posts';

  /// workout
  static const String workoutTypes = 'api/workout/types';
  static const String workoutStart = 'api/workout/start';
  static const String workoutActive = 'api/workout/active';
  static const String workoutLocation = 'api/workout/location';
  static const String workoutStop = 'api/workout/stop';
  static const String workoutHistory = 'api/workout/history';

  static String workoutLocations(dynamic workoutId) => 'api/workout/locations/$workoutId';
  static String foodHistoryItem(dynamic id) => 'api/food/history/$id';
  static String likePost(dynamic postId) => 'api/community/$postId/like';
  static String commentPost(dynamic postId) => 'api/community/$postId/comment';
}
