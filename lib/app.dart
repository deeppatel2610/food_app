import 'package:flutter/material.dart';
import 'core/constants/app_strings.dart';
import 'core/routing/app_router.dart';
import 'core/routing/route_names.dart';
import 'core/services/server_health_service.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/connectivity_wrapper.dart';

class MyApp extends StatelessWidget {
  final bool isLoggedIn;
  final Map<String, dynamic>? savedUser;
  final bool? enableStartupHealthCheck;
  final StartupHealthCheckRunner? healthCheckRunner;

  const MyApp({
    super.key,
    required this.isLoggedIn,
    this.savedUser,
    this.enableStartupHealthCheck,
    this.healthCheckRunner,
  });

  @override
  Widget build(BuildContext context) {
    final bool shouldCheckHealth = enableStartupHealthCheck ??
        ServerHealthService.shouldCheckOnStartup();
    final String initialRoute = shouldCheckHealth
        ? RouteNames.startup
        : (isLoggedIn ? RouteNames.home : RouteNames.welcome);

    return MaterialApp(
      title: AppStrings.appName,
      theme: AppTheme.lightTheme,
      debugShowCheckedModeBanner: false,
      builder: (context, child) {
        return ConnectivityWrapper(child: child ?? const SizedBox());
      },
      initialRoute: initialRoute,
      onGenerateInitialRoutes: (initialRouteName) =>
          AppRouter.onGenerateInitialRoutes(
        initialRouteName: initialRouteName,
        context: context,
        isLoggedIn: isLoggedIn,
        savedUser: savedUser,
        healthCheckRunner: healthCheckRunner,
      ),
      onGenerateRoute: (settings) => AppRouter.onGenerateRoute(
        settings,
        context: context,
        isLoggedInFallback: isLoggedIn,
        savedUser: savedUser,
        healthCheckRunner: healthCheckRunner,
      ),
    );
  }
}
