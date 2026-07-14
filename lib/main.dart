import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:just_audio_background/just_audio_background.dart';

import 'firebase_options.dart';
import 'models/app_user.dart';
import 'screens/admin/admin_shell.dart';
import 'screens/home_screen.dart';
import 'screens/welcome_screen.dart';
import 'services/auth_service.dart';
import 'utils/app_theme.dart';
import 'widgets/ban_session_watcher.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  // Cho phép phát nhạc chạy nền + media control trên notification.
  await JustAudioBackground.init(
    androidNotificationChannelId: 'com.novamusic.app.channel.audio',
    androidNotificationChannelName: 'NovaMusic Playback',
    androidNotificationOngoing: true,
  );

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
      // AuthGate: chưa login -> Welcome; đã login -> AdminShell hoặc Home
      // theo role trên Firestore (hỗ trợ restore session).
      home: const AuthGate(),
    );
  }
}

/// Chưa đăng nhập -> Welcome; đã đăng nhập -> AdminShell (role admin) hoặc Home.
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
            body: Center(
              child: CircularProgressIndicator(color: AppColors.primaryGreen),
            ),
          );
        }
        if (snapshot.hasData) {
          return _RoleRouter(firebaseUser: snapshot.data!);
        }
        return const WelcomeScreen();
      },
    );
  }
}

class _RoleRouter extends StatefulWidget {
  const _RoleRouter({required this.firebaseUser});

  final User firebaseUser;

  @override
  State<_RoleRouter> createState() => _RoleRouterState();
}

class _RoleRouterState extends State<_RoleRouter> {
  late final Future<AppUser?> _profileFuture =
      AuthService.instance.fetchAppUser(widget.firebaseUser.uid);

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<AppUser?>(
      future: _profileFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            backgroundColor: AppColors.background,
            body: Center(
              child: CircularProgressIndicator(color: AppColors.primaryGreen),
            ),
          );
        }

        final appUser = snapshot.data;
        if (appUser != null && appUser.isBanned) {
          // Banned accounts cannot use the app; kick back to welcome.
          WidgetsBinding.instance.addPostFrameCallback((_) {
            AuthService.instance.signOut();
          });
          return const Scaffold(
            backgroundColor: AppColors.background,
            body: Center(
              child: Text(
                'Tài khoản này đã bị khóa.',
                style: TextStyle(color: AppColors.textSecondary),
              ),
            ),
          );
        }
        if (appUser != null && appUser.role == 'admin') {
          return BanSessionWatcher(child: AdminShell(admin: appUser));
        }

        return const BanSessionWatcher(child: HomeScreen());
      },
    );
  }
}
