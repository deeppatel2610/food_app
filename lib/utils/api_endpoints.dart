class ApiEndpoints {
  /// food
  static const String authPrefix = 'food/auth/';
  static const String login = 'food/auth/login';
  static const String register = 'food/auth/register';
  static const String refresh = 'food/auth/refresh';
  static const String forgotPassword = 'food/auth/forgot-password';
  static const String resetPassword = 'food/auth/reset-password';
  static const String googleAuth = 'food/auth/google';
  static const String user = 'food/user';
  static const String foodAnalyze = 'food/food/analyze';
  static const String foodHistory = 'food/food/history';
  static const String community = 'food/community';
  static const String myPosts = 'food/community/my-posts';

  /// fitness
  static const String workoutTypes = 'fitness/workout/types';
  static const String workoutStart = 'fitness/workout/start';
  static const String workoutLocation = 'fitness/workout/location';
  static const String workoutStop = 'fitness/workout/stop';
  static const String workoutHistory = 'fitness/workout/history';

  static String foodHistoryItem(dynamic id) => 'food/food/history/$id';
  static String likePost(dynamic postId) => 'food/community/$postId/like';
  static String commentPost(dynamic postId) => 'food/community/$postId/comment';
}
