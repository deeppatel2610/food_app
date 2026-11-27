class AppStrings {
  AppStrings._();

  static const String appName = 'NutriLife';
  static const String noConnectionTitle = 'No Connection';
  static const String noConnectionMessage =
      'Please connect to the internet to continue using the NutriLife app.';
  static const String connectionFailedTitle = 'Connection Failed';
  static const String defaultNetworkError =
      'Unable to connect to the server. Please check your internet connection and try again.';
  static const String defaultUnreachableError =
      'Unable to reach backend server. Please try again.';
  static const String serverCheckTitle = 'Connecting to NutriLife';
  static const String serverCheckingMessage =
      'Verifying production server health before launch...';
  static const String serverWakingMessage =
      'Waking up production server...\nThis can take up to a minute after inactivity.';
  static const String serverUnreachableTitle = 'Server Unavailable';
  static const String serverUnreachableMessage =
      'The production server did not respond properly. Please try again.';
  static const String retryButtonLabel = 'Retry Connection';
}
