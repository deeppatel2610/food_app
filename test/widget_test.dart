import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:food_app/app.dart';
import 'package:food_app/core/constants/app_strings.dart';
import 'package:food_app/core/services/server_health_service.dart';
import 'package:food_app/features/auth/logic/user_provider.dart';
import 'package:food_app/features/home/presentation/screens/home_screen.dart';
import 'package:food_app/features/startup/presentation/screens/server_health_screen.dart';

void main() {
  testWidgets('App landing and login navigation test',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 1.0;

    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final userProvider = UserProvider();

    await tester.pumpWidget(
      ChangeNotifierProvider<UserProvider>.value(
        value: userProvider,
        child: const MyApp(isLoggedIn: false),
      ),
    );

    expect(find.text('NutriLife'), findsOneWidget);
    expect(find.text('Get Started'), findsOneWidget);

    final signInButton = find.text('Sign In');
    expect(signInButton, findsOneWidget);
    await tester.tap(signInButton);
    await tester.pumpAndSettle();

    expect(find.text('Welcome Back'), findsOneWidget);
  });

  testWidgets(
      'Logged-in startup pushes only one HomeScreen route (no duplicate back target)',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 1.0;

    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    dotenv.loadFromString(envString: 'DEV_BASE_URL=http://127.0.0.1:3000/api/\n');
    final userProvider = UserProvider();

    await tester.pumpWidget(
      ChangeNotifierProvider<UserProvider>.value(
        value: userProvider,
        child: const MyApp(isLoggedIn: true),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(HomeScreen), findsOneWidget);
    final navigator = Navigator.of(tester.element(find.byType(HomeScreen)));
    expect(navigator.canPop(), isFalse);
  });

  testWidgets(
      'Prod startup runs ServerHealthScreen before opening HomeScreen',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 1.0;

    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    dotenv.loadFromString(
      envString:
          'DEV_BASE_URL=https://food-app-backend-foel.onrender.com\n'
          'PROD_BASE_URL=https://food-app-backend-foel.onrender.com\n',
    );
    final userProvider = UserProvider();
    final completer = Completer<ServerHealthResult>();

    await tester.pumpWidget(
      ChangeNotifierProvider<UserProvider>.value(
        value: userProvider,
        child: MyApp(
          isLoggedIn: true,
          healthCheckRunner: ({onProgress}) => completer.future,
        ),
      ),
    );
    await tester.pump();

    expect(find.byType(ServerHealthScreen), findsOneWidget);
    expect(find.byType(HomeScreen), findsNothing);

    completer.complete(
      const ServerHealthResult(
        isHealthy: true,
        activeEndpoint: 'api/health',
        statusCode: 200,
        message: 'Server is online',
        attempts: 1,
        elapsed: Duration(milliseconds: 50),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));

    expect(find.byType(ServerHealthScreen), findsNothing);
    expect(find.byType(HomeScreen), findsOneWidget);
    final navigator = Navigator.of(tester.element(find.byType(HomeScreen)));
    expect(navigator.canPop(), isFalse);
  });

  testWidgets(
      'Prod startup shows retry UI when health check fails and recovers on retry',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 1.0;

    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    dotenv.loadFromString(
      envString:
          'DEV_BASE_URL=https://food-app-backend-foel.onrender.com\n'
          'PROD_BASE_URL=https://food-app-backend-foel.onrender.com\n',
    );
    final userProvider = UserProvider();
    var attempt = 0;

    await tester.pumpWidget(
      ChangeNotifierProvider<UserProvider>.value(
        value: userProvider,
        child: MyApp(
          isLoggedIn: false,
          healthCheckRunner: ({onProgress}) async {
            attempt += 1;
            if (attempt == 1) {
              return const ServerHealthResult(
                isHealthy: false,
                statusCode: 503,
                message: 'Server is still waking up',
                attempts: 3,
                elapsed: Duration(seconds: 75),
              );
            }
            return const ServerHealthResult(
              isHealthy: true,
              activeEndpoint: 'api/health',
              statusCode: 200,
              message: 'Server is online',
              attempts: 1,
              elapsed: Duration(milliseconds: 80),
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(AppStrings.serverUnreachableTitle), findsOneWidget);
    expect(find.text('Server is still waking up'), findsOneWidget);
    expect(find.text('Get Started'), findsNothing);

    await tester.tap(find.text(AppStrings.retryButtonLabel));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));

    expect(attempt, 2);
    expect(find.byType(ServerHealthScreen), findsNothing);
    expect(find.text('Get Started'), findsOneWidget);
  });
}
