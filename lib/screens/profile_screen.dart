import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../models/admin_artist.dart';
import '../screens/admin/admin_shell.dart';
import '../services/admin_artist_service.dart';
import '../services/auth_service.dart';
import '../utils/app_theme.dart';
import '../utils/profile_validators.dart';
import '../widgets/app_text_field.dart';
import '../widgets/pill_button.dart';
import 'my_artist_profile_screen.dart';
import 'welcome_screen.dart';

/// Màn hình Tài khoản — chỉnh sửa thông tin, đổi mật khẩu, đăng xuất.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final AuthService _authService = AuthService.instance;
  final AdminArtistService _artistService = AdminArtistService.instance;
  bool _isAdmin = false;
  bool _isArtistRole = false;
  String? _photoUrl;
  AdminArtist? _artistApplication;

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

  @override
  void initState() {
    super.initState();
    _loadMeta();
  }

  Future<void> _loadMeta() async {
    final appUser = await _authService.fetchAppUser();
    final uid = _authService.currentUser?.uid;
    AdminArtist? application;
    if (uid != null) {
      application = await _artistService.getApplicationForLinkedUser(uid);
    }
    if (!mounted) return;
    setState(() {
      _isAdmin = appUser?.role == 'admin';
      _isArtistRole = appUser?.role == 'artist';
      _photoUrl = appUser?.photoUrl ?? _authService.currentUser?.photoURL;
      _artistApplication = application;
    });
  }

  Future<void> _openEditProfileDialog() async {
    await showDialog(
      context: context,
      builder: (_) => const _EditProfileDialog(),
    );
    if (mounted) {
      await _loadMeta();
      setState(() {});
    }
  }

  void _openChangePasswordDialog() async {
    await showDialog(
      context: context,
      builder: (_) => const _ChangePasswordDialog(),
    );
  }

  Future<void> _openMyArtistProfile() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const MyArtistProfileScreen()),
    );
    if (mounted) await _loadMeta();
  }

  Future<void> _onArtistMenuTap() async {
    final app = _artistApplication;
    if (_isArtistRole ||
        (app != null && app.status == ArtistApprovalStatus.approved)) {
      await _openMyArtistProfile();
      return;
    }
    if (app != null && app.status == ArtistApprovalStatus.pending) {
      await _openMyArtistProfile();
      return;
    }
    await _openArtistApplyDialog();
  }

  Future<void> _openArtistApplyDialog() async {
    final submitted = await showDialog<bool>(
      context: context,
      builder: (_) => const _ApplyArtistDialog(),
    );
    if (!mounted) return;
    if (submitted == true) {
      await _loadMeta();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Đã gửi hồ sơ. Chờ admin duyệt trong MusicAdmin → Nghệ sĩ.',
          ),
        ),
      );
    }
  }

  String get _artistMenuLabel {
    final app = _artistApplication;
    if (_isArtistRole || app?.status == ArtistApprovalStatus.approved) {
      return 'Hồ sơ nghệ sĩ';
    }
    if (app?.status == ArtistApprovalStatus.pending) {
      return 'Hồ sơ nghệ sĩ: chờ duyệt';
    }
    if (app?.status == ArtistApprovalStatus.rejected) {
      return 'Đăng ký lại làm nghệ sĩ';
    }
    return 'Đăng ký làm nghệ sĩ';
  }

  IconData get _artistMenuIcon {
    final app = _artistApplication;
    if (_isArtistRole || app?.status == ArtistApprovalStatus.approved) {
      return Icons.verified_outlined;
    }
    if (app?.status == ArtistApprovalStatus.pending) {
      return Icons.hourglass_top_outlined;
    }
    return Icons.mic_none_outlined;
  }

  bool get _showArtistChip =>
      _isArtistRole ||
      _artistApplication?.status == ArtistApprovalStatus.approved;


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

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const WelcomeScreen()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final photoUrl = _photoUrl ?? _authService.currentUser?.photoURL;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.textPrimary),
        title: const Text(
          'Tài khoản',
          style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w700),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(vertical: 8),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 32,
                    backgroundColor: AppColors.primaryGreen,
                    backgroundImage:
                        photoUrl != null && photoUrl.isNotEmpty
                            ? NetworkImage(photoUrl)
                            : null,
                    child: photoUrl == null || photoUrl.isEmpty
                        ? Text(
                            _avatarLetter,
                            style: const TextStyle(
                              color: Colors.black,
                              fontWeight: FontWeight.w800,
                              fontSize: 26,
                            ),
                          )
                        : null,
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                _displayName,
                                style:
                                    AppTextStyles.heading.copyWith(fontSize: 20),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (_showArtistChip) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.spotifyGreen
                                      .withValues(alpha: 0.18),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Text(
                                  'Nghệ sĩ',
                                  style: TextStyle(
                                    color: AppColors.spotifyGreen,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ],
                          ],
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
            if (!_isAdmin && _artistApplication != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                child: _ArtistStatusCard(
                  artist: _artistApplication!,
                  onView: _openMyArtistProfile,
                  onReapply: _artistApplication!.isRejected
                      ? _openArtistApplyDialog
                      : null,
                ),
              ),
            const Divider(color: AppColors.surface, height: 1),

            _ProfileMenuItem(
              icon: Icons.manage_accounts_outlined,
              label: 'Chỉnh sửa thông tin',
              onTap: _openEditProfileDialog,
            ),
            _ProfileMenuItem(
              icon: Icons.lock_outline,
              label: 'Đổi mật khẩu',
              onTap: _openChangePasswordDialog,
            ),
            if (!_isAdmin)
              _ProfileMenuItem(
                icon: _artistMenuIcon,
                label: _artistMenuLabel,
                onTap: _onArtistMenuTap,
              ),
            if (_isAdmin)
              _ProfileMenuItem(
                icon: Icons.admin_panel_settings_outlined,
                label: 'Quay lại MusicAdmin',
                onTap: () {
                  final scope = AdminShellScope.maybeOf(context);
                  scope?.exitListenMode();
                  Navigator.of(context).popUntil((route) => route.isFirst);
                },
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
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(28),
                    ),
                  ),
                  child: const Text(
                    'Đăng xuất',
                    style: TextStyle(
                      color: AppColors.error,
                      fontWeight: FontWeight.w700,
                    ),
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

/// Card trạng thái hồ sơ nghệ sĩ trên Profile.
class _ArtistStatusCard extends StatelessWidget {
  const _ArtistStatusCard({
    required this.artist,
    required this.onView,
    this.onReapply,
  });

  final AdminArtist artist;
  final VoidCallback onView;
  final VoidCallback? onReapply;

  @override
  Widget build(BuildContext context) {
    final Color accent;
    final String title;
    final String subtitle;

    switch (artist.status) {
      case ArtistApprovalStatus.pending:
        accent = AppColors.pendingOrange;
        title = 'Hồ sơ đang chờ duyệt';
        subtitle = 'Nghệ danh: ${artist.stageName}';
      case ArtistApprovalStatus.approved:
        accent = AppColors.spotifyGreen;
        title = 'Bạn đã là nghệ sĩ';
        subtitle = 'Nghệ danh: ${artist.stageName}';
      case ArtistApprovalStatus.rejected:
        accent = AppColors.banRed;
        title = 'Hồ sơ bị từ chối';
        subtitle = (artist.rejectionReason?.trim().isNotEmpty ?? false)
            ? artist.rejectionReason!.trim()
            : 'Nghệ danh: ${artist.stageName}';
    }

    return Material(
      color: accent.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onView,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(Icons.mic_outlined, color: accent, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      title,
                      style: TextStyle(
                        color: accent,
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right,
                    color: AppColors.textSecondary,
                    size: 20,
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                subtitle,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 13,
                  height: 1.35,
                ),
              ),
              if (onReapply != null) ...[
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed: onReapply,
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.spotifyGreen,
                      padding: EdgeInsets.zero,
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: const Text(
                      'Đăng ký lại',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// 1 dòng trong danh sách menu tài khoản (icon tròn viền + label).
class _ProfileMenuItem extends StatelessWidget {
  const _ProfileMenuItem({
    required this.icon,
    required this.label,
    required this.onTap,
  });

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
                border: Border.fromBorderSide(
                  BorderSide(color: AppColors.textPrimary, width: 1.4),
                ),
              ),
              child: Icon(icon, color: AppColors.textPrimary, size: 18),
            ),
            const SizedBox(width: 20),
            Expanded(
              child: Text(
                label,
                style: AppTextStyles.heading.copyWith(fontSize: 17),
              ),
            ),
            const Icon(Icons.chevron_right, color: AppColors.textSecondary),
          ],
        ),
      ),
    );
  }
}

/// Form gộp: avatar + tên + PII.
class _EditProfileDialog extends StatefulWidget {
  const _EditProfileDialog();

  @override
  State<_EditProfileDialog> createState() => _EditProfileDialogState();
}

class _EditProfileDialogState extends State<_EditProfileDialog> {
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _countryController = TextEditingController();

  String? _gender;
  DateTime? _dateOfBirth;
  String? _photoUrl;
  File? _pickedAvatar;

  String? _pickedMimeType;

  bool _loadingProfile = true;
  bool _isSaving = false;
  String? _nameError;
  String? _genderError;
  String? _phoneError;
  String? _dobError;
  String? _countryError;
  String? _avatarError;
  String? _formError;

  final _dateFormat = DateFormat('dd/MM/yyyy');

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    try {
      final auth = AuthService.instance.currentUser;
      _nameController.text = auth?.displayName ?? '';
      _photoUrl = auth?.photoURL;

      final user = await AuthService.instance.fetchAppUser();
      if (!mounted) return;
      if (user != null) {
        _nameController.text =
            user.username.isNotEmpty ? user.username : _nameController.text;
        _gender = ProfileValidators.allowedGenders.contains(user.gender)
            ? user.gender
            : null;
        _phoneController.text = user.phone ?? '';
        _countryController.text = user.country ?? '';
        _dateOfBirth = user.dateOfBirth;
        _photoUrl = user.photoUrl ?? _photoUrl;
      }
    } finally {
      if (mounted) setState(() => _loadingProfile = false);
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _countryController.dispose();
    super.dispose();
  }

  Future<void> _pickAvatar() async {
    final picker = ImagePicker();
    final xfile = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1024,
      maxHeight: 1024,
      imageQuality: 85,
    );
    if (xfile == null || !mounted) return;

    final file = File(xfile.path);
    final size = await file.length();
    final err = ProfileValidators.validateAvatar(
      path: file.path,
      sizeBytes: size,
      mimeType: xfile.mimeType,
    );
    setState(() {
      _avatarError = err?.message;
      if (err == null) {
        _pickedAvatar = file;
        _pickedMimeType = xfile.mimeType;
      }
    });
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final initial =
        _dateOfBirth ?? DateTime(now.year - 18, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial.isAfter(now) ? now : initial,
      firstDate: DateTime(now.year - 120),
      lastDate: now,
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.dark(
              primary: AppColors.primaryGreen,
              onPrimary: Colors.black,
              surface: AppColors.surface,
              onSurface: AppColors.textPrimary,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null && mounted) {
      setState(() {
        _dateOfBirth = picked;
        _dobError = null;
      });
    }
  }

  Future<void> _handleSave() async {
    final errors = ProfileValidators.validate(
      displayName: _nameController.text,
      gender: _gender,
      phone: _phoneController.text,
      dateOfBirth: _dateOfBirth,
      country: _countryController.text,
      requireDisplayName: true,
    );

    setState(() {
      _nameError = null;
      _genderError = null;
      _phoneError = null;
      _dobError = null;
      _countryError = null;
      _formError = null;
      for (final e in errors) {
        switch (e.fieldKey) {
          case 'displayName':
            _nameError = e.message;
          case 'gender':
            _genderError = e.message;
          case 'phone':
            _phoneError = e.message;
          case 'dateOfBirth':
            _dobError = e.message;
          case 'country':
            _countryError = e.message;
        }
      }
    });

    if (errors.isNotEmpty || _avatarError != null) return;

    setState(() => _isSaving = true);
    try {
      // Lưu thông tin trước — không để lỗi Storage chặn cả form.
      await AuthService.instance.updateProfile(
        displayName: _nameController.text,
        gender: _gender,
        phone: _phoneController.text,
        dateOfBirth: _dateOfBirth,
        country: _countryController.text,
      );

      if (_pickedAvatar != null) {
        await AuthService.instance.updateAvatar(
          _pickedAvatar!,
          mimeType: _pickedMimeType,
        );
      }
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        setState(() {
          _formError = e.toString().replaceFirst('Exception: ', '');
        });
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Widget _fieldError(String? text) {
    if (text == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Text(
          text,
          style: const TextStyle(color: AppColors.error, fontSize: 12),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final letter = _nameController.text.isNotEmpty
        ? _nameController.text[0].toUpperCase()
        : '?';

    return AlertDialog(
      backgroundColor: AppColors.surface,
      title: const Text(
        'Chỉnh sửa thông tin',
        style: TextStyle(color: AppColors.textPrimary),
      ),
      content: _loadingProfile
          ? const SizedBox(
              height: 120,
              child: Center(
                child: CircularProgressIndicator(color: AppColors.primaryGreen),
              ),
            )
          : SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  GestureDetector(
                    onTap: _pickAvatar,
                    child: Stack(
                      alignment: Alignment.bottomRight,
                      children: [
                        CircleAvatar(
                          radius: 40,
                          backgroundColor: AppColors.primaryGreen,
                          backgroundImage: _pickedAvatar != null
                              ? FileImage(_pickedAvatar!) as ImageProvider
                              : (_photoUrl != null && _photoUrl!.isNotEmpty
                                  ? NetworkImage(_photoUrl!)
                                  : null),
                          child: _pickedAvatar == null &&
                                  (_photoUrl == null || _photoUrl!.isEmpty)
                              ? Text(
                                  letter,
                                  style: const TextStyle(
                                    color: Colors.black,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 28,
                                  ),
                                )
                              : null,
                        ),
                        Container(
                          padding: const EdgeInsets.all(4),
                          decoration: const BoxDecoration(
                            color: AppColors.primaryGreen,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.camera_alt,
                            size: 14,
                            color: Colors.black,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Đổi ảnh đại diện',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                  _fieldError(_avatarError),
                  const SizedBox(height: 16),
                  AppTextField(
                    controller: _nameController,
                    hintText: 'Tên hiển thị',
                  ),
                  _fieldError(_nameError),
                  const SizedBox(height: 12),
                  InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'Giới tính',
                      labelStyle: TextStyle(color: AppColors.textSecondary),
                      enabledBorder: UnderlineInputBorder(
                        borderSide: BorderSide(color: AppColors.textSecondary),
                      ),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String?>(
                        isExpanded: true,
                        value: _gender,
                        dropdownColor: AppColors.surface,
                        style: const TextStyle(color: AppColors.textPrimary),
                        items: const [
                          DropdownMenuItem<String?>(
                            value: null,
                            child: Text('— Không chọn —'),
                          ),
                          DropdownMenuItem(value: 'Nam', child: Text('Nam')),
                          DropdownMenuItem(value: 'Nữ', child: Text('Nữ')),
                          DropdownMenuItem(value: 'Khác', child: Text('Khác')),
                        ],
                        onChanged: (v) => setState(() {
                          _gender = v;
                          _genderError = null;
                        }),
                      ),
                    ),
                  ),
                  _fieldError(_genderError),
                  const SizedBox(height: 12),
                  AppTextField(
                    controller: _phoneController,
                    hintText: 'Số điện thoại',
                    keyboardType: TextInputType.phone,
                  ),
                  _fieldError(_phoneError),
                  const SizedBox(height: 12),
                  InkWell(
                    onTap: _pickDate,
                    child: InputDecorator(
                      decoration: const InputDecoration(
                        labelText: 'Ngày sinh',
                        labelStyle: TextStyle(color: AppColors.textSecondary),
                        enabledBorder: UnderlineInputBorder(
                          borderSide:
                              BorderSide(color: AppColors.textSecondary),
                        ),
                        suffixIcon:
                            Icon(Icons.calendar_today_outlined, size: 18),
                      ),
                      child: Text(
                        _dateOfBirth == null
                            ? 'Chọn ngày'
                            : _dateFormat.format(_dateOfBirth!),
                        style: TextStyle(
                          color: _dateOfBirth == null
                              ? AppColors.textSecondary
                              : AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ),
                  if (_dateOfBirth != null)
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: () => setState(() {
                          _dateOfBirth = null;
                          _dobError = null;
                        }),
                        child: const Text(
                          'Xoá ngày sinh',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    ),
                  _fieldError(_dobError),
                  const SizedBox(height: 12),
                  AppTextField(
                    controller: _countryController,
                    hintText: 'Quốc gia',
                  ),
                  _fieldError(_countryError),
                  if (_formError != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      _formError!,
                      style: const TextStyle(
                        color: AppColors.error,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ],
              ),
            ),
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      actions: [
        TextButton(
          onPressed: _isSaving ? null : () => Navigator.of(context).pop(),
          child: const Text('Huỷ', style: AppTextStyles.subtitle),
        ),
        SizedBox(
          width: 120,
          child: PillButton(
            text: 'Lưu',
            isLoading: _isSaving,
            onPressed: _loadingProfile ? null : _handleSave,
          ),
        ),
      ],
    );
  }
}

class _ChangePasswordDialog extends StatefulWidget {
  const _ChangePasswordDialog();

  @override
  State<_ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends State<_ChangePasswordDialog> {
  final TextEditingController _currentPasswordController =
      TextEditingController();
  final TextEditingController _newPasswordController = TextEditingController();
  final TextEditingController _confirmPasswordController =
      TextEditingController();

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
        _errorText =
            message.contains('wrong-password') ||
                    message.contains('invalid-credential')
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
      title: const Text(
        'Đổi mật khẩu',
        style: TextStyle(color: AppColors.textPrimary),
      ),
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
            Text(
              _errorText!,
              style: const TextStyle(color: AppColors.error, fontSize: 13),
            ),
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
          child: PillButton(
            text: 'Lưu',
            isLoading: _isLoading,
            onPressed: _handleSave,
          ),
        ),
      ],
    );
  }
}

/// Dialog đăng ký làm nghệ sĩ (nộp hồ sơ pending).
class _ApplyArtistDialog extends StatefulWidget {
  const _ApplyArtistDialog();

  @override
  State<_ApplyArtistDialog> createState() => _ApplyArtistDialogState();
}

class _ApplyArtistDialogState extends State<_ApplyArtistDialog> {
  final _artistService = AdminArtistService.instance;
  final _imagePicker = ImagePicker();
  final _stageNameCtrl = TextEditingController();
  final _bioCtrl = TextEditingController();
  File? _avatarFile;
  File? _bannerFile;
  bool _isLoading = false;
  String? _error;

  @override
  void dispose() {
    _stageNameCtrl.dispose();
    _bioCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickAvatar() async {
    final picked = await _imagePicker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
      maxWidth: 1200,
    );
    if (picked == null || !mounted) return;
    setState(() => _avatarFile = File(picked.path));
  }

  Future<void> _pickBanner() async {
    final picked = await _imagePicker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
      maxWidth: 1600,
    );
    if (picked == null || !mounted) return;
    setState(() => _bannerFile = File(picked.path));
  }

  Future<void> _submit() async {
    if (_isLoading) return;
    setState(() {
      _isLoading = true;
      _error = null;
    });

    final result = await _artistService.submitSelfApplication(
      stageName: _stageNameCtrl.text.trim(),
      biography: _bioCtrl.text,
      avatarFile: _avatarFile,
      bannerFile: _bannerFile,
    );

    if (!mounted) return;

    if (result.artist != null) {
      Navigator.of(context).pop(true);
      return;
    }

    setState(() {
      _isLoading = false;
      _error = result.errors.isNotEmpty
          ? result.errors.first.message
          : 'Không gửi được hồ sơ.';
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.surface,
      title: const Text(
        'Đăng ký làm nghệ sĩ',
        style: TextStyle(color: AppColors.textPrimary),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Admin sẽ duyệt hồ sơ trong mục Nghệ sĩ. Sau khi duyệt, tài khoản của bạn được gán vai trò nghệ sĩ.',
              style: AppTextStyles.subtitle,
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _stageNameCtrl,
              style: const TextStyle(color: AppColors.textPrimary),
              decoration: InputDecoration(
                labelText: 'Nghệ danh',
                labelStyle: const TextStyle(color: AppColors.textSecondary),
                hintText: 'VD: Nova Star',
                hintStyle: const TextStyle(color: AppColors.textSecondary),
                filled: true,
                fillColor: AppColors.background,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _bioCtrl,
              maxLines: 3,
              style: const TextStyle(color: AppColors.textPrimary),
              decoration: InputDecoration(
                labelText: 'Tiểu sử (tuỳ chọn)',
                labelStyle: const TextStyle(color: AppColors.textSecondary),
                hintText: 'Giới thiệu ngắn…',
                hintStyle: const TextStyle(color: AppColors.textSecondary),
                filled: true,
                fillColor: AppColors.background,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _isLoading ? null : _pickAvatar,
              icon: const Icon(Icons.person_outline, size: 18),
              label: Text(
                _avatarFile != null
                    ? 'Đã chọn ảnh đại diện'
                    : 'Chọn ảnh đại diện (tuỳ chọn)',
              ),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _isLoading ? null : _pickBanner,
              icon: const Icon(Icons.image_outlined, size: 18),
              label: Text(
                _bannerFile != null
                    ? 'Đã chọn banner'
                    : 'Chọn banner (tuỳ chọn)',
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                style: const TextStyle(color: AppColors.error, fontSize: 13),
              ),
            ],
          ],
        ),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      actions: [
        TextButton(
          onPressed: _isLoading ? null : () => Navigator.of(context).pop(false),
          child: const Text('Huỷ', style: AppTextStyles.subtitle),
        ),
        SizedBox(
          width: 140,
          child: PillButton(
            text: 'Gửi hồ sơ',
            isLoading: _isLoading,
            onPressed: _submit,
          ),
        ),
      ],
    );
  }
}
