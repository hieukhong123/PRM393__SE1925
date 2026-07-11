import 'package:flutter/material.dart';

import '../utils/app_theme.dart';
import '../widgets/pill_button.dart';
import 'login_screen.dart';
import 'register_screen.dart';

/// Màn hình đầu tiên khi mở app — bố cục giống ảnh mẫu Spotify:
/// logo giữa màn hình, tiêu đề, 2 nút "Đăng ký miễn phí" / "Đăng nhập".
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            children: [
              const Spacer(flex: 3),
              Image.asset(
                'assets/images/novamusic_logo.png',
                width: 140,
                height: 140,
              ),
              const SizedBox(height: 32),
              const Text(
                'Hàng triệu bài hát.\nMiễn phí trên NovaMusic.',
                textAlign: TextAlign.center,
                style: AppTextStyles.heading,
              ),
              const Spacer(flex: 4),
              PillButton(
                text: 'Đăng ký miễn phí',
                filled: true,
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const RegisterScreen()),
                ),
              ),
              const SizedBox(height: 16),
              PillButton(
                text: 'Đăng nhập',
                filled: false,
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const LoginScreen()),
                ),
              ),
              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }
}
