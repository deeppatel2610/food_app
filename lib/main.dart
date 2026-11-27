import 'dart:ui';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:provider/provider.dart';
import 'app.dart';
import 'core/constants/asset_paths.dart';
import 'features/auth/data/models/user_model.dart';
import 'features/auth/data/repositories/auth_repository.dart';
import 'features/auth/logic/user_provider.dart';
import 'firebase_options.dart';

export 'app.dart' show MyApp;

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
    final errorString = error.toString();
    if (errorString.contains('fonts.gstatic.com') ||
        errorString.contains('SocketException') ||
        errorString.contains('Failed host lookup')) {
      debugPrint('Suppressed Google Fonts fetch exception (offline): $error');
      return true;
    }
    return false;
  };

  await dotenv.load(fileName: AssetPaths.envFile);
  final bool loggedIn = await AuthRepository.isLoggedIn();
  final Map<String, dynamic>? savedUser =
      loggedIn ? await AuthRepository.getSavedUserData() : null;

  final userProvider = UserProvider();
  if (loggedIn && savedUser != null) {
    userProvider.setUser(UserModel.fromJson(savedUser));
  }

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<UserProvider>.value(value: userProvider),
      ],
      child: MyApp(isLoggedIn: loggedIn, savedUser: savedUser),
    ),
  );
}
