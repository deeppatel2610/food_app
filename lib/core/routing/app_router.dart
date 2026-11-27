import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../features/auth/logic/user_provider.dart';
import '../../features/auth/presentation/screens/complete_profile_screen.dart';
import '../../features/auth/presentation/screens/forgot_password_screen.dart';
import '../../features/auth/presentation/screens/login_screen.dart';
import '../../features/auth/presentation/screens/otp_verification_screen.dart';
import '../../features/auth/presentation/screens/register_screen.dart';
import '../../features/auth/presentation/screens/reset_password_screen.dart';
import '../../features/auth/presentation/screens/welcome_screen.dart';
import '../../features/food_analysis/presentation/screens/all_scans_screen.dart';
import '../../features/food_analysis/presentation/screens/food_analysis_screen.dart';
import '../../features/home/presentation/screens/home_screen.dart';
import '../../features/profile/presentation/screens/ai_bmi_report_screen.dart';
import '../../features/profile/presentation/screens/edit_profile_screen.dart';
import '../../features/profile/presentation/screens/profile_screen.dart';
import '../../features/startup/presentation/screens/server_health_screen.dart';
import '../services/server_health_service.dart';
import 'route_names.dart';

class AppRouter {
  AppRouter._();

  static List<Route<dynamic>> onGenerateInitialRoutes({
    required String initialRouteName,
    required BuildContext context,
    required bool isLoggedIn,
    Map<String, dynamic>? savedUser,
    StartupHealthCheckRunner? healthCheckRunner,
  }) {
    return [
      onGenerateRoute(
        RouteSettings(
          name: initialRouteName,
          arguments: initialRouteName == RouteNames.home ? savedUser : null,
        ),
        context: context,
        isLoggedInFallback: isLoggedIn,
        savedUser: savedUser,
        healthCheckRunner: healthCheckRunner,
      ),
    ];
  }

  static Route<dynamic> onGenerateRoute(
    RouteSettings settings, {
    required BuildContext context,
    required bool isLoggedInFallback,
    Map<String, dynamic>? savedUser,
    StartupHealthCheckRunner? healthCheckRunner,
  }) {
    Widget builder;
    RouteSettings effectiveSettings = settings;
    final String routeName = settings.name ?? RouteNames.root;

    bool isCurrentlyLoggedIn() {
      try {
        return Provider.of<UserProvider>(context, listen: false).isLoggedIn;
      } catch (_) {
        return isLoggedInFallback;
      }
    }

    switch (routeName) {
      case RouteNames.root:
        builder = isCurrentlyLoggedIn()
            ? const HomeScreen()
            : const WelcomeScreen();
        break;
      case RouteNames.startup:
        builder = ServerHealthScreen(
          isLoggedIn: isLoggedInFallback || isCurrentlyLoggedIn(),
          savedUser: savedUser,
          healthCheckRunner: healthCheckRunner,
        );
        break;
      case RouteNames.welcome:
        builder = const WelcomeScreen();
        break;
      case RouteNames.login:
        builder = const LoginScreen();
        break;
      case RouteNames.register:
        builder = const RegisterScreen();
        break;
      case RouteNames.home:
        builder = const HomeScreen();
        if (settings.arguments == null && savedUser != null) {
          effectiveSettings =
              RouteSettings(name: RouteNames.home, arguments: savedUser);
        }
        break;
      case RouteNames.profile:
        builder = const ProfileScreen();
        break;
      case RouteNames.foodAnalysis:
        builder = const FoodAnalysisScreen();
        break;
      case RouteNames.allScans:
        builder = const AllScansScreen();
        break;
      case RouteNames.forgotPassword:
        builder = const ForgotPasswordScreen();
        break;
      case RouteNames.resetPassword:
        final email = settings.arguments as String? ?? '';
        builder = ResetPasswordScreen(email: email);
        break;
      case RouteNames.editProfile:
        builder = const EditProfileScreen();
        break;
      case RouteNames.completeProfile:
        builder = const CompleteProfileScreen();
        break;
      case RouteNames.verifyOtp:
        final email = settings.arguments as String? ?? '';
        builder = OtpVerificationScreen(email: email);
        break;
      case RouteNames.aiBmiReport:
        builder = const AiBmiReportScreen();
        break;
      default:
        builder = isCurrentlyLoggedIn()
            ? const HomeScreen()
            : const WelcomeScreen();
    }

    return PageRouteBuilder(
      settings: effectiveSettings,
      pageBuilder: (context, animation, secondaryAnimation) => builder,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        const begin = Offset(0.0, 0.05);
        const end = Offset.zero;
        const curve = Curves.easeOutCubic;
        final tween =
            Tween(begin: begin, end: end).chain(CurveTween(curve: curve));
        final offsetAnimation = animation.drive(tween);
        return FadeTransition(
          opacity: animation,
          child: SlideTransition(
            position: offsetAnimation,
            child: child,
          ),
        );
      },
      transitionDuration: const Duration(milliseconds: 350),
    );
  }
}
