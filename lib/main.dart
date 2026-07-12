import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:just_audio_background/just_audio_background.dart';

import 'firebase_options.dart'; // file đã có sẵn trong project của bạn (do flutterfire configure sinh ra)
import 'screens/welcome_screen.dart';
import 'utils/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  // Cho phép phát nhạc chạy nền + hiện media control trên notification.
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
      // Luôn mở app bằng màn hình Chào mừng/Đăng nhập trước — KHÔNG tự động
      // bỏ qua để vào thẳng Trang chủ dù trước đó đã đăng nhập (khác với
      // cách làm cũ dùng AuthGate lắng nghe authStateChanges để tự nhảy
      // thẳng vào Home nếu phiên đăng nhập Firebase còn tồn tại).
      // Chỉ khi người dùng bấm đăng nhập thành công ở LoginScreen/
      // RegisterScreen thì app mới điều hướng sang HomeScreen.
      home: const WelcomeScreen(),
    );
  }
}
