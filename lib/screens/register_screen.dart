import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../utils/app_theme.dart';
import '../widgets/app_text_field.dart';
import '../widgets/ban_session_watcher.dart';
import '../widgets/pill_button.dart';
import 'home_screen.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _obscurePassword = true;
  bool _isLoading = false;
  String? _errorText;

  void _goToHome() {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) => const BanSessionWatcher(child: HomeScreen()),
      ),
      (route) => false,
    );
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _handleRegister() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
      _errorText = null;
    });

    try {
      await AuthService.instance.registerWithEmail(
        email: _emailController.text,
        password: _passwordController.text,
        username: _usernameController.text,
      );
      if (mounted) _goToHome();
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
        _goToHome();
      }
    } catch (e) {
      setState(() => _errorText = 'Đăng ký bằng Google thất bại, vui lòng thử lại.');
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
                const Text('Tạo tài khoản NovaMusic', style: AppTextStyles.heading),
                const SizedBox(height: 24),

                const Text('Tên người dùng', style: AppTextStyles.label),
                const SizedBox(height: 8),
                AppTextField(
                  controller: _usernameController,
                  hintText: 'Nhập tên hiển thị',
                  validator: (value) {
                    if (value == null || value.trim().length < 3) {
                      return 'Tên người dùng phải có ít nhất 3 ký tự';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                const Text('Email', style: AppTextStyles.label),
                const SizedBox(height: 8),
                AppTextField(
                  controller: _emailController,
                  hintText: 'Nhập email của bạn',
                  keyboardType: TextInputType.emailAddress,
                  validator: (value) {
                    final email = value?.trim() ?? '';
                    final regex = RegExp(r'^[\w\.\-]+@([\w\-]+\.)+[\w\-]{2,4}$');
                    if (!regex.hasMatch(email)) return 'Email không hợp lệ';
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                const Text('Mật khẩu', style: AppTextStyles.label),
                const SizedBox(height: 8),
                AppTextField(
                  controller: _passwordController,
                  hintText: 'Tối thiểu 6 ký tự',
                  obscureText: _obscurePassword,
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscurePassword ? Icons.visibility_off : Icons.visibility,
                      color: AppColors.textSecondary,
                    ),
                    onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                  ),
                  validator: (value) {
                    if (value == null || value.length < 6) {
                      return 'Mật khẩu phải có ít nhất 6 ký tự';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                const Text('Xác nhận mật khẩu', style: AppTextStyles.label),
                const SizedBox(height: 8),
                AppTextField(
                  controller: _confirmPasswordController,
                  hintText: 'Nhập lại mật khẩu',
                  obscureText: _obscurePassword,
                  validator: (value) {
                    if (value != _passwordController.text) {
                      return 'Mật khẩu xác nhận không khớp';
                    }
                    return null;
                  },
                ),

                if (_errorText != null) ...[
                  const SizedBox(height: 12),
                  Text(_errorText!, style: const TextStyle(color: AppColors.error)),
                ],

                const SizedBox(height: 24),
                PillButton(
                  text: 'Đăng ký',
                  isLoading: _isLoading,
                  onPressed: _handleRegister,
                ),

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
                  text: 'Đăng ký với Google',
                  filled: false,
                  onPressed: _handleGoogleSignIn,
                ),
                const SizedBox(height: 24),

                Center(
                  child: GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: RichText(
                      text: const TextSpan(
                        style: AppTextStyles.subtitle,
                        children: [
                          TextSpan(text: 'Đã có tài khoản? '),
                          TextSpan(text: 'Đăng nhập', style: AppTextStyles.link),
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
