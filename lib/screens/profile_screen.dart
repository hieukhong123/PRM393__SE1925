import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../utils/app_theme.dart';
import '../widgets/app_text_field.dart';
import '../widgets/pill_button.dart';
import 'welcome_screen.dart';

/// Màn hình Tài khoản — dạng danh sách giống menu tài khoản của Spotify:
/// avatar + tên ở trên cùng, bên dưới là các mục thao tác. Ở đây chỉ giữ
/// lại đúng 3 chức năng cần thiết: Đổi tên hiển thị, Đổi mật khẩu (mỗi
/// mục mở ra 1 dialog riêng để nhập), và Đăng xuất.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final AuthService _authService = AuthService.instance;

  String get _displayName {
    final user = _authService.currentUser;
    if (user?.displayName != null && user!.displayName!.isNotEmpty) {
      return user.displayName!;
    }
    return user?.email ?? 'Người dùng';
  }

  String get _avatarLetter {
    final name = _displayName;
    return name.isNotEmpty ? name[0].toUpperCase() : '?';
  }

  Future<void> _openRenameDialog() async {
    await showDialog(
      context: context,
      builder: (_) => const _RenameDialog(),
    );
    // Sau khi dialog đóng (đổi tên thành công), refresh lại UI để hiện tên mới.
    if (mounted) setState(() {});
  }

  Future<void> _openChangePasswordDialog() async {
    await showDialog(
      context: context,
      builder: (_) => const _ChangePasswordDialog(),
    );
  }

  Future<void> _handleLogout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Đăng xuất', style: TextStyle(color: AppColors.textPrimary)),
        content: const Text(
          'Bạn có chắc muốn đăng xuất khỏi tài khoản này?',
          style: AppTextStyles.subtitle,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Huỷ', style: AppTextStyles.subtitle),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Đăng xuất', style: TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    await _authService.signOut();
    if (!mounted) return;

    // Không còn AuthGate tự động điều hướng nữa (app giờ luôn mở bằng
    // WelcomeScreen, chỉ chuyển sang Home khi đăng nhập thành công) —
    // nên khi đăng xuất phải chủ động push WelcomeScreen và xoá sạch stack.
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const WelcomeScreen()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(vertical: 8),
          children: [
            // ---- Header: avatar + tên + email ----
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 32,
                    backgroundColor: AppColors.primaryGreen,
                    child: Text(
                      _avatarLetter,
                      style: const TextStyle(
                        color: Colors.black,
                        fontWeight: FontWeight.w800,
                        fontSize: 26,
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _displayName,
                          style: AppTextStyles.heading.copyWith(fontSize: 20),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _authService.currentUser?.email ?? '',
                          style: AppTextStyles.subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const Divider(color: AppColors.surface, height: 1),

            _ProfileMenuItem(
              icon: Icons.edit_outlined,
              label: 'Đổi tên hiển thị',
              onTap: _openRenameDialog,
            ),
            _ProfileMenuItem(
              icon: Icons.lock_outline,
              label: 'Đổi mật khẩu',
              onTap: _openChangePasswordDialog,
            ),

            const SizedBox(height: 24),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: _handleLogout,
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: AppColors.error),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
                  ),
                  child: const Text(
                    'Đăng xuất',
                    style: TextStyle(color: AppColors.error, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 1 dòng trong danh sách menu tài khoản (icon tròn viền + label).
class _ProfileMenuItem extends StatelessWidget {
  const _ProfileMenuItem({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                border: Border.fromBorderSide(BorderSide(color: AppColors.textPrimary, width: 1.4)),
              ),
              child: Icon(icon, color: AppColors.textPrimary, size: 18),
            ),
            const SizedBox(width: 20),
            Expanded(
              child: Text(label, style: AppTextStyles.heading.copyWith(fontSize: 17)),
            ),
            const Icon(Icons.chevron_right, color: AppColors.textSecondary),
          ],
        ),
      ),
    );
  }
}

/// Dialog đổi tên hiển thị.
class _RenameDialog extends StatefulWidget {
  const _RenameDialog();

  @override
  State<_RenameDialog> createState() => _RenameDialogState();
}

class _RenameDialogState extends State<_RenameDialog> {
  late final TextEditingController _controller;
  bool _isLoading = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: AuthService.instance.currentUser?.displayName ?? '',
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _handleSave() async {
    setState(() {
      _isLoading = true;
      _errorText = null;
    });
    try {
      await AuthService.instance.updateDisplayName(_controller.text);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      setState(() => _errorText = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.surface,
      title: const Text('Đổi tên hiển thị', style: TextStyle(color: AppColors.textPrimary)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppTextField(controller: _controller, hintText: 'Tên hiển thị'),
          if (_errorText != null) ...[
            const SizedBox(height: 8),
            Text(_errorText!, style: const TextStyle(color: AppColors.error, fontSize: 13)),
          ],
        ],
      ),
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      actions: [
        TextButton(
          onPressed: _isLoading ? null : () => Navigator.of(context).pop(),
          child: const Text('Huỷ', style: AppTextStyles.subtitle),
        ),
        SizedBox(
          width: 120,
          child: PillButton(text: 'Lưu', isLoading: _isLoading, onPressed: _handleSave),
        ),
      ],
    );
  }
}

/// Dialog đổi mật khẩu — yêu cầu nhập mật khẩu hiện tại để xác thực lại.
class _ChangePasswordDialog extends StatefulWidget {
  const _ChangePasswordDialog();

  @override
  State<_ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends State<_ChangePasswordDialog> {
  final TextEditingController _currentPasswordController = TextEditingController();
  final TextEditingController _newPasswordController = TextEditingController();
  final TextEditingController _confirmPasswordController = TextEditingController();

  bool _isLoading = false;
  String? _errorText;

  @override
  void dispose() {
    _currentPasswordController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _handleSave() async {
    if (_newPasswordController.text != _confirmPasswordController.text) {
      setState(() => _errorText = 'Mật khẩu mới nhập lại không khớp.');
      return;
    }
    if (_newPasswordController.text.length < 6) {
      setState(() => _errorText = 'Mật khẩu mới phải có ít nhất 6 ký tự.');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorText = null;
    });
    try {
      await AuthService.instance.changePassword(
        currentPassword: _currentPasswordController.text,
        newPassword: _newPasswordController.text,
      );
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      final message = e.toString();
      setState(() {
        _errorText = message.contains('wrong-password') || message.contains('invalid-credential')
            ? 'Mật khẩu hiện tại không đúng.'
            : 'Đổi mật khẩu thất bại. Vui lòng thử lại.';
      });
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.surface,
      title: const Text('Đổi mật khẩu', style: TextStyle(color: AppColors.textPrimary)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppTextField(
            controller: _currentPasswordController,
            hintText: 'Mật khẩu hiện tại',
            obscureText: true,
          ),
          const SizedBox(height: 12),
          AppTextField(
            controller: _newPasswordController,
            hintText: 'Mật khẩu mới',
            obscureText: true,
          ),
          const SizedBox(height: 12),
          AppTextField(
            controller: _confirmPasswordController,
            hintText: 'Nhập lại mật khẩu mới',
            obscureText: true,
          ),
          if (_errorText != null) ...[
            const SizedBox(height: 8),
            Text(_errorText!, style: const TextStyle(color: AppColors.error, fontSize: 13)),
          ],
        ],
      ),
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      actions: [
        TextButton(
          onPressed: _isLoading ? null : () => Navigator.of(context).pop(),
          child: const Text('Huỷ', style: AppTextStyles.subtitle),
        ),
        SizedBox(
          width: 120,
          child: PillButton(text: 'Lưu', isLoading: _isLoading, onPressed: _handleSave),
        ),
      ],
    );
  }
}
