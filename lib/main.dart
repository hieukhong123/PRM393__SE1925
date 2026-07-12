import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'firebase_options.dart'; // file đã có sẵn trong project của bạn (do flutterfire configure sinh ra)
import 'screens/main_shell.dart';
import 'screens/home_screen.dart';
import 'screens/welcome_screen.dart';
import 'services/auth_service.dart';
import 'utils/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(const NovaMusicApp());
}

class NovaMusicApp extends StatelessWidget {
  const NovaMusicApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'NovaMusic',
      debugShowCheckedModeBanner: false,
      theme: buildNovaMusicTheme(),
      home: const AuthGate(),
    );
  }
}

/// Lắng nghe trạng thái đăng nhập Firebase để tự điều hướng:
/// chưa đăng nhập -> AuthScreen, đã đăng nhập -> Home (tạm thời là placeholder).
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: AuthService.instance.authStateChanges,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            backgroundColor: AppColors.background,
            body: Center(child: CircularProgressIndicator(color: AppColors.primaryGreen)),
          );
        }
        if (snapshot.hasData) {
          final user = snapshot.data!;
          return MainShell(user: user);
        }
        return const WelcomeScreen();
      },
    );
  }
}
