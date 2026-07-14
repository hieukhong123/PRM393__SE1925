import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../utils/app_theme.dart';
import '../widgets/app_text_field.dart';
import '../widgets/ban_session_watcher.dart';
import '../widgets/pill_button.dart';
import 'admin/admin_shell.dart';
import 'forgot_password_screen.dart';
import 'home_screen.dart';
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _obscurePassword = true;
  bool _isLoading = false;
  String? _errorText;

  /// Xoá stack Welcome/Login rồi vào AdminShell hoặc Home theo role Firestore.
  Future<void> _goAfterLogin() async {
    final profile = await AuthService.instance.fetchAppUser();
    if (!mounted) return;
    if (profile != null && profile.isBanned) {
      await AuthService.instance.signOut();
      if (!mounted) return;
      setState(() => _errorText = 'Tài khoản này đã bị khóa.');
      return;
    }
    final next = BanSessionWatcher(
      child: profile != null && profile.role == 'admin'
          ? AdminShell(admin: profile)
          : const HomeScreen(),
    );
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => next),
      (route) => false,
    );
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
      _errorText = null;
    });

    try {
      await AuthService.instance.loginWithEmail(
        email: _emailController.text,
        password: _passwordController.text,
      );
      if (mounted) await _goAfterLogin();
    } on FirebaseAuthException catch (e) {
      setState(() => _errorText = AuthService.instance.mapAuthErrorCode(e.code));
    } catch (e) {
      setState(() => _errorText = 'Đã có lỗi xảy ra, vui lòng thử lại.');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _handleGoogleSignIn() async {
    setState(() {
      _isLoading = true;
      _errorText = null;
    });
    try {
      final result = await AuthService.instance.signInWithGoogle();
      if (result != null && mounted) {
        await _goAfterLogin();
      }
    } catch (e) {
      setState(() => _errorText = 'Đăng nhập Google thất bại, vui lòng thử lại.');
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
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Image.asset(
                    'assets/images/novamusic_logo.png',
                    width: 80,
                    height: 80,
                  ),
                ),
                const SizedBox(height: 24),
                const Text('Đăng nhập vào NovaMusic', style: AppTextStyles.heading),
                const SizedBox(height: 24),

                const Text('Email', style: AppTextStyles.label),
                const SizedBox(height: 8),
                AppTextField(
                  controller: _emailController,
                  hintText: 'Nhập email của bạn',
                  keyboardType: TextInputType.emailAddress,
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Vui lòng nhập email';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                const Text('Mật khẩu', style: AppTextStyles.label),
                const SizedBox(height: 8),
                AppTextField(
                  controller: _passwordController,
                  hintText: 'Nhập mật khẩu',
                  obscureText: _obscurePassword,
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscurePassword ? Icons.visibility_off : Icons.visibility,
                      color: AppColors.textSecondary,
                    ),
                    onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                  ),
                  validator: (value) {
                    if (value == null || value.isEmpty) return 'Vui lòng nhập mật khẩu';
                    return null;
                  },
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const ForgotPasswordScreen()),
                    ),
                    child: const Text('Quên mật khẩu?', style: AppTextStyles.link),
                  ),
                ),

                if (_errorText != null) ...[
                  Text(_errorText!, style: const TextStyle(color: AppColors.error)),
                  const SizedBox(height: 8),
                ],

                const SizedBox(height: 8),
                PillButton(text: 'Đăng nhập', isLoading: _isLoading, onPressed: _handleLogin),

                const SizedBox(height: 20),
                Row(
                  children: const [
                    Expanded(child: Divider(color: AppColors.border)),
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: 12),
                      child: Text('hoặc', style: AppTextStyles.subtitle),
                    ),
                    Expanded(child: Divider(color: AppColors.border)),
                  ],
                ),
                const SizedBox(height: 20),
                PillButton(
                  text: 'Tiếp tục với Google',
                  filled: false,
                  onPressed: _handleGoogleSignIn,
                ),
                const SizedBox(height: 24),

                Center(
                  child: GestureDetector(
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const RegisterScreen()),
                    ),
                    child: RichText(
                      text: const TextSpan(
                        style: AppTextStyles.subtitle,
                        children: [
                          TextSpan(text: 'Chưa có tài khoản? '),
                          TextSpan(text: 'Đăng ký ngay', style: AppTextStyles.link),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
