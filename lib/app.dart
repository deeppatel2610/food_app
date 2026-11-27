import 'package:flutter/material.dart';
import 'core/constants/app_strings.dart';
import 'core/routing/app_router.dart';
import 'core/routing/route_names.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/connectivity_wrapper.dart';

class MyApp extends StatelessWidget {
  final bool isLoggedIn;
  final Map<String, dynamic>? savedUser;

  const MyApp({
    super.key,
    required this.isLoggedIn,
    this.savedUser,
  });

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppStrings.appName,
      theme: AppTheme.lightTheme,
      debugShowCheckedModeBanner: false,
      builder: (context, child) {
        return ConnectivityWrapper(child: child ?? const SizedBox());
      },
      initialRoute: isLoggedIn ? RouteNames.home : RouteNames.welcome,
      onGenerateInitialRoutes: (initialRouteName) =>
          AppRouter.onGenerateInitialRoutes(
        initialRouteName: initialRouteName,
        context: context,
        isLoggedIn: isLoggedIn,
        savedUser: savedUser,
      ),
      onGenerateRoute: (settings) => AppRouter.onGenerateRoute(
        settings,
        context: context,
        isLoggedInFallback: isLoggedIn,
        savedUser: savedUser,
      ),
    );
  }
}
