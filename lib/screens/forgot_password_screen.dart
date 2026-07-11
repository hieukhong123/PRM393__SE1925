import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../utils/app_theme.dart';
import '../widgets/app_text_field.dart';
import '../widgets/pill_button.dart';

/// Quên mật khẩu — dùng thẳng `sendPasswordResetEmail` có sẵn của Firebase:
/// Firebase tự gửi 1 email chứa link đặt lại mật khẩu, không cần OTP tự viết.
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _emailController = TextEditingController();
  bool _isLoading = false;
  String? _errorText;
  bool _emailSent = false;

  Future<void> _handleSendResetLink() async {
    final email = _emailController.text.trim();
    if (email.isEmpty) {
      setState(() => _errorText = 'Vui lòng nhập email.');
      return;
    }
    setState(() {
      _isLoading = true;
      _errorText = null;
    });
    try {
      await AuthService.instance.sendPasswordResetEmail(email: email);
      setState(() => _emailSent = true);
    } on FirebaseAuthException catch (e) {
      setState(() => _errorText = AuthService.instance.mapAuthErrorCode(e.code));
    } catch (e) {
      setState(() => _errorText = 'Đã có lỗi xảy ra, vui lòng thử lại.');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(backgroundColor: AppColors.background, elevation: 0),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Quên mật khẩu', style: AppTextStyles.heading),
              const SizedBox(height: 8),
              const Text(
                'Nhập email đã đăng ký, chúng tôi sẽ gửi link đặt lại mật khẩu.',
                style: AppTextStyles.subtitle,
              ),
              const SizedBox(height: 24),

              if (!_emailSent) ...[
                const Text('Email', style: AppTextStyles.label),
                const SizedBox(height: 8),
                AppTextField(
                  controller: _emailController,
                  hintText: 'Nhập email của bạn',
                  keyboardType: TextInputType.emailAddress,
                ),
                if (_errorText != null) ...[
                  const SizedBox(height: 12),
                  Text(_errorText!, style: const TextStyle(color: AppColors.error)),
                ],
                const SizedBox(height: 24),
                PillButton(
                  text: 'Gửi link đặt lại mật khẩu',
                  isLoading: _isLoading,
                  onPressed: _handleSendResetLink,
                ),
              ] else ...[
                const Icon(Icons.mark_email_read, color: AppColors.primaryGreen, size: 56),
                const SizedBox(height: 16),
                Text(
                  'Đã gửi email đặt lại mật khẩu tới ${_emailController.text.trim()}.\n'
                  'Mở email và bấm vào link để đặt mật khẩu mới, sau đó quay lại đăng nhập.',
                  style: AppTextStyles.subtitle,
                ),
                const SizedBox(height: 24),
                PillButton(
                  text: 'Quay lại đăng nhập',
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
