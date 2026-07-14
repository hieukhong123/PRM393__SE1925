import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../models/admin_artist.dart';
import '../../models/content_item.dart';
import '../../services/admin_artist_service.dart';
import '../../utils/admin_artist_guards.dart';
import '../../utils/app_theme.dart';
import '../../widgets/admin/artist_status_badge.dart';
import '../../widgets/admin/artist_review_dialogs.dart';
import 'content_form_screen.dart';

/// UC-16 — Chi tiết nghệ sĩ / duyệt / sửa hồ sơ.
class ArtistDetailScreen extends StatefulWidget {
  const ArtistDetailScreen({super.key, required this.artistId});

  final String artistId;

  @override
  State<ArtistDetailScreen> createState() => _ArtistDetailScreenState();
}

class _ArtistDetailScreenState extends State<ArtistDetailScreen> {
  final _service = AdminArtistService.instance;
  final _imagePicker = ImagePicker();
  final _stageNameCtrl = TextEditingController();
  final _bioCtrl = TextEditingController();
  final _avatarUrlCtrl = TextEditingController();
  final _bannerUrlCtrl = TextEditingController();

  AdminArtist? _artist;
  List<ContentItem> _releases = const [];
  bool _loading = true;
  bool _saving = false;
  bool _isVerified = false;
  bool _allowUploads = false;
  String? _stageNameError;
  String? _bioError;
  String? _avatarError;
  String? _bannerError;
  File? _avatarFile;
  File? _bannerFile;


  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _stageNameCtrl.dispose();
    _bioCtrl.dispose();
    _avatarUrlCtrl.dispose();
    _bannerUrlCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final artist = await _service.getById(widget.artistId);
    if (artist == null) {
      if (!mounted) return;
      setState(() {
        _artist = null;
        _loading = false;
      });
      return;
    }
    final releases = await _service.listReleases(artist.id);
    if (!mounted) return;
    _applyArtist(artist, releases);
  }

  Future<void> _refresh() async {
    final artist = await _service.getById(widget.artistId);
    if (artist == null || !mounted) return;
    final releases = await _service.listReleases(artist.id);
    if (!mounted) return;
    _applyArtist(artist, releases);
  }

  void _applyArtist(AdminArtist artist, List<ContentItem> releases) {
    setState(() {
      _artist = artist;
      _releases = releases;
      _stageNameCtrl.text = artist.stageName;
      _bioCtrl.text = artist.biography;
      _avatarUrlCtrl.text = artist.avatarUrl ?? '';
      _bannerUrlCtrl.text = artist.bannerUrl ?? '';
      _avatarFile = null;
      _bannerFile = null;
      _isVerified = artist.isVerified;
      _allowUploads = artist.allowUploads;
      _stageNameError = null;
      _bioError = null;
      _avatarError = null;
      _bannerError = null;
      _loading = false;
    });
  }

  Future<void> _pickAvatar() async {
    final picked = await _imagePicker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
      maxWidth: 1200,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _avatarFile = File(picked.path);
      _avatarError = null;
    });
  }

  Future<void> _pickBanner() async {
    final picked = await _imagePicker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
      maxWidth: 1600,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _bannerFile = File(picked.path);
      _bannerError = null;
    });
  }

  Future<void> _save() async {
    final artist = _artist;
    if (artist == null || _saving) return;
    if (!artist.isEditableByAdmin) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Chỉ được chỉnh sửa hồ sơ nghệ sĩ đã duyệt.'),
        ),
      );
      return;
    }
    setState(() {
      _saving = true;
      _stageNameError = null;
      _bioError = null;
      _avatarError = null;
      _bannerError = null;
    });

    final avatar = _avatarUrlCtrl.text.trim();
    final banner = _bannerUrlCtrl.text.trim();

    final draft = artist.copyWith(
      stageName: _stageNameCtrl.text.trim(),
      biography: _bioCtrl.text,
      isVerified: _isVerified,
      allowUploads: _allowUploads,
      avatarUrl: avatar.isEmpty ? null : avatar,
      bannerUrl: banner.isEmpty ? null : banner,
      clearAvatar: avatar.isEmpty && _avatarFile == null,
      clearBanner: banner.isEmpty && _bannerFile == null,
    );

    final result = await _service.saveProfile(
      draft,
      avatarFile: _avatarFile,
      bannerFile: _bannerFile,
    );
    if (!mounted) return;
    setState(() {
      _saving = false;
      for (final e in result.errors) {
        switch (e.fieldKey) {
          case 'stageName':
            _stageNameError = e.message;
          case 'biography':
            _bioError = e.message;
          case 'avatar':
            _avatarError = e.message;
          case 'banner':
            _bannerError = e.message;
        }
      }
    });

    if (!result.ok) {
      if (result.errors.any(
        (e) => e.fieldKey == 'verified' || e.fieldKey == 'uploads',
      )) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(result.errors.first.message)),
        );
      }
      return;
    }

    setState(() {
      _artist = result.artist;
      _avatarFile = null;
      _bannerFile = null;
      if (result.artist != null) {
        _avatarUrlCtrl.text = result.artist!.avatarUrl ?? '';
        _bannerUrlCtrl.text = result.artist!.bannerUrl ?? '';
      }
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Đã lưu hồ sơ nghệ sĩ.')),
    );
  }

  Future<void> _approve() async {
    final artist = _artist;
    if (artist == null) return;
    final confirmed = await ArtistReviewDialogs.confirmApprove(context, artist);
    if (!confirmed || !mounted) return;

    final result = await _service.approve(artist.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.ok
              ? 'Đã duyệt ${artist.stageName}.'
              : (result.error ?? 'Duyệt thất bại.'),
        ),
      ),
    );
    if (result.ok) await _refresh();
  }

  Future<void> _reject() async {
    final artist = _artist;
    if (artist == null) return;
    final reason = await ArtistReviewDialogs.confirmReject(context, artist);
    if (reason == null || !mounted) return;

    final result = await _service.reject(artist.id, reason: reason);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.ok
              ? 'Đã từ chối ${artist.stageName}.'
              : (result.error ?? 'Từ chối thất bại.'),
        ),
      ),
    );
    if (result.ok) await _refresh();
  }

  void _onVerifiedChanged(bool value) {
    final artist = _artist;
    if (artist == null) return;
    if (value) {
      final blocked = AdminArtistGuards.privilegeToggleBlockedReason(
        artist: artist,
      );
      if (blocked != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(blocked)),
        );
        return;
      }
    }
    setState(() => _isVerified = value);
  }

  void _onUploadsChanged(bool value) {
    final artist = _artist;
    if (artist == null) return;
    if (value) {
      final blocked = AdminArtistGuards.privilegeToggleBlockedReason(
        artist: artist,
      );
      if (blocked != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(blocked)),
        );
        return;
      }
    }
    setState(() => _allowUploads = value);
  }

  Future<void> _openRelease(ContentItem item) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ContentFormScreen(
          mode: ContentFormMode.edit,
          contentId: item.id,
        ),
      ),
    );
    if (!mounted) return;
    await _refresh();
  }

  Widget _networkPreview(String url, {double height = 140, bool circle = false}) {
    if (url.trim().isEmpty ||
        !(url.startsWith('http://') || url.startsWith('https://'))) {
      return const SizedBox.shrink();
    }
    final image = CachedNetworkImage(
      imageUrl: url.trim(),
      width: circle ? height : double.infinity,
      height: height,
      fit: BoxFit.cover,
      errorWidget: (_, __, ___) => Icon(
        Icons.broken_image_outlined,
        color: AppColors.textSecondary,
        size: height * 0.3,
      ),
    );
    if (circle) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: image,
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: image,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.textPrimary),
        title: const Text(
          'Chi tiết nghệ sĩ',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
        actions: [
          if (_artist?.isEditableByAdmin == true)
            TextButton(
              onPressed: _saving || _artist == null ? null : _save,
              child: Text(
                _saving ? 'Đang lưu…' : 'LƯU',
                style: const TextStyle(
                  color: AppColors.spotifyGreen,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.spotifyGreen),
      );
    }
    final artist = _artist;
    if (artist == null) {
      return const Center(
        child: Text(
          'Không tìm thấy nghệ sĩ',
          style: TextStyle(color: AppColors.textSecondary),
        ),
      );
    }

    final togglesEnabled = artist.isApproved;
    final avatarUrl = _avatarUrlCtrl.text.trim();
    final bannerUrl = _bannerUrlCtrl.text.trim();

    if (!artist.isEditableByAdmin) {
      return _buildReviewOnlyBody(artist, avatarUrl: avatarUrl, bannerUrl: bannerUrl);
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
      children: [
        _buildHeader(
          avatarUrl: avatarUrl,
          bannerUrl: bannerUrl,
          avatarFile: _avatarFile,
          bannerFile: _bannerFile,
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _saving ? null : _pickBanner,
                icon: const Icon(Icons.image_outlined, size: 18),
                label: Text(
                  _bannerFile != null ? 'Đã chọn banner' : 'Chọn banner',
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.textPrimary,
                  side: const BorderSide(color: AppColors.surface),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _saving ? null : _pickAvatar,
                icon: const Icon(Icons.person_outline, size: 18),
                label: Text(
                  _avatarFile != null ? 'Đã chọn ảnh' : 'Chọn ảnh đại diện',
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.textPrimary,
                  side: const BorderSide(color: AppColors.surface),
                ),
              ),
            ),
          ],
        ),
        if (_bannerError != null) ...[
          const SizedBox(height: 6),
          Text(
            _bannerError!,
            style: const TextStyle(color: AppColors.error, fontSize: 12),
          ),
        ],
        if (_avatarError != null) ...[
          const SizedBox(height: 6),
          Text(
            _avatarError!,
            style: const TextStyle(color: AppColors.error, fontSize: 12),
          ),
        ],
        const SizedBox(height: 12),
        const Text(
          'URL BANNER (tuỳ chọn nếu đã chọn ảnh)',
          style: TextStyle(
            color: AppColors.textSecondary,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: _bannerUrlCtrl,
          style: const TextStyle(color: AppColors.textPrimary),
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: 'https://…',
            hintStyle: const TextStyle(color: AppColors.textSecondary),
            filled: true,
            fillColor: AppColors.surface,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        const SizedBox(height: 12),
        const Text(
          'URL ẢNH ĐẠI DIỆN (tuỳ chọn nếu đã chọn ảnh)',
          style: TextStyle(
            color: AppColors.textSecondary,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: _avatarUrlCtrl,
          style: const TextStyle(color: AppColors.textPrimary),
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: 'https://…',
            hintStyle: const TextStyle(color: AppColors.textSecondary),
            filled: true,
            fillColor: AppColors.surface,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        const SizedBox(height: 16),
        const Text(
          'NGHỆ DANH',
          style: TextStyle(
            color: AppColors.textSecondary,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: _stageNameCtrl,
          style: const TextStyle(color: AppColors.textPrimary),
          decoration: InputDecoration(
            errorText: _stageNameError,
            filled: true,
            fillColor: AppColors.surface,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.link,
                      size: 16,
                      color: AppColors.textSecondary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Liên kết: ${artist.linkedEmail}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            ArtistStatusBadge(status: artist.status),
          ],
        ),
        if (artist.isPending) ...[
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Duyệt sẽ gán vai trò nghệ sĩ cho tài khoản liên kết',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _reject,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.banRed,
                          side: const BorderSide(color: AppColors.banRed),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        child: const Text(
                          'Từ chối',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: _approve,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.spotifyGreen,
                          foregroundColor: Colors.black,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        child: const Text(
                          'Duyệt',
                          style: TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            children: [
              SwitchListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                secondary: Icon(
                  Icons.verified_user_outlined,
                  color: togglesEnabled
                      ? AppColors.spotifyGreen
                      : AppColors.textSecondary,
                ),
                title: const Text(
                  'Huy hiệu đã xác minh',
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                subtitle: const Text(
                  'Hiện dấu tích trên hồ sơ.',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                  ),
                ),
                value: _isVerified,
                activeThumbColor: AppColors.spotifyGreen,
                onChanged: togglesEnabled ? _onVerifiedChanged : null,
              ),
              const Divider(height: 1, color: AppColors.border),
              SwitchListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                secondary: Icon(
                  Icons.cloud_upload_outlined,
                  color: togglesEnabled
                      ? AppColors.spotifyGreen
                      : AppColors.textSecondary,
                ),
                title: const Text(
                  'Cho phép tải lên',
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                subtitle: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Nghệ sĩ có thể gửi bài mới.',
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: _allowUploads
                            ? AppColors.spotifyGreen.withValues(alpha: 0.18)
                            : AppColors.border.withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        _allowUploads ? 'UPLOAD BẬT' : 'UPLOAD TẮT',
                        style: TextStyle(
                          color: _allowUploads
                              ? AppColors.spotifyGreen
                              : AppColors.textSecondary,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                value: _allowUploads,
                activeThumbColor: AppColors.spotifyGreen,
                onChanged: togglesEnabled ? _onUploadsChanged : null,
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        const Text(
          'TIỂU SỬ',
          style: TextStyle(
            color: AppColors.textSecondary,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: _bioCtrl,
          minLines: 4,
          maxLines: 8,
          style: const TextStyle(color: AppColors.textPrimary),
          decoration: InputDecoration(
            hintText: 'Tiểu sử nghệ sĩ',
            hintStyle: const TextStyle(color: AppColors.textSecondary),
            errorText: _bioError,
            filled: true,
            fillColor: AppColors.surface,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        const SizedBox(height: 20),
        Text(
          'PHÁT HÀNH (${_releases.length})',
          style: const TextStyle(
            color: AppColors.textSecondary,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        if (_releases.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 28),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
            ),
            child: const Column(
              children: [
                Icon(Icons.album_outlined, color: AppColors.textSecondary),
                SizedBox(height: 8),
                Text(
                  'Chưa có bản phát hành',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              ],
            ),
          )
        else
          ..._releases.map(_buildReleaseRow),
      ],
    );
  }

  Widget _buildReviewOnlyBody(
    AdminArtist artist, {
    required String avatarUrl,
    required String bannerUrl,
  }) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
      children: [
        _buildHeader(avatarUrl: avatarUrl, bannerUrl: bannerUrl),
        Row(
          children: [
            Expanded(
              child: Text(
                artist.stageName,
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            ArtistStatusBadge(status: artist.status),
          ],
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            children: [
              const Icon(Icons.link, size: 16, color: AppColors.textSecondary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Liên kết: ${artist.linkedEmail}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (artist.isRejected &&
            (artist.rejectionReason?.trim().isNotEmpty ?? false)) ...[
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.banRed.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.banRed.withValues(alpha: 0.4)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Lý do từ chối',
                  style: TextStyle(
                    color: AppColors.banRed,
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  artist.rejectionReason!,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ),
        ],
        if (artist.isPending) ...[
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Chỉ xem hồ sơ — duyệt sẽ gán vai trò nghệ sĩ cho tài khoản liên kết. Không thể sửa thông tin khi đang chờ duyệt.',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _reject,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.banRed,
                          side: const BorderSide(color: AppColors.banRed),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        child: const Text(
                          'Từ chối',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: _approve,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.spotifyGreen,
                          foregroundColor: Colors.black,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        child: const Text(
                          'Duyệt',
                          style: TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 20),
        const Text(
          'TIỂU SỬ',
          style: TextStyle(
            color: AppColors.textSecondary,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          artist.biography.trim().isEmpty
              ? 'Chưa có tiểu sử.'
              : artist.biography,
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontSize: 14,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 20),
        Text(
          'PHÁT HÀNH (${_releases.length})',
          style: const TextStyle(
            color: AppColors.textSecondary,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        if (_releases.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 28),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
            ),
            child: const Column(
              children: [
                Icon(Icons.album_outlined, color: AppColors.textSecondary),
                SizedBox(height: 8),
                Text(
                  'Chưa có bản phát hành',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              ],
            ),
          )
        else
          ..._releases.map(_buildReleaseRow),
      ],
    );
  }

  Widget _buildHeader({
    required String avatarUrl,
    required String bannerUrl,
    File? avatarFile,
    File? bannerFile,
  }) {
    Widget bannerChild;
    if (bannerFile != null) {
      bannerChild = Image.file(bannerFile, fit: BoxFit.cover, width: double.infinity, height: 140);
    } else if (bannerUrl.isNotEmpty &&
        (bannerUrl.startsWith('http://') || bannerUrl.startsWith('https://'))) {
      bannerChild = _networkPreview(bannerUrl, height: 140);
    } else {
      bannerChild = const Icon(
        Icons.landscape_outlined,
        size: 40,
        color: AppColors.textSecondary,
      );
    }

    Widget avatarChild;
    if (avatarFile != null) {
      avatarChild = Image.file(avatarFile, fit: BoxFit.cover);
    } else if (avatarUrl.isNotEmpty &&
        (avatarUrl.startsWith('http://') || avatarUrl.startsWith('https://'))) {
      avatarChild = _networkPreview(avatarUrl, height: 88, circle: true);
    } else {
      avatarChild = const Icon(
        Icons.person_outline,
        size: 36,
        color: AppColors.textSecondary,
      );
    }

    return Column(
      children: [
        Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              height: 140,
              width: double.infinity,
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(10),
              ),
              clipBehavior: Clip.antiAlias,
              child: bannerChild,
            ),
            Positioned(
              left: 12,
              bottom: -28,
              child: Container(
                width: 88,
                height: 88,
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.background, width: 3),
                ),
                clipBehavior: Clip.antiAlias,
                child: avatarChild,
              ),
            ),
          ],
        ),
        const SizedBox(height: 40),
      ],
    );
  }

  Widget _buildReleaseRow(ContentItem item) {
    final statusColor = switch (item.status) {
      ContentStatus.draft => AppColors.textPrimary,
      ContentStatus.pendingReview => AppColors.pendingOrange,
      ContentStatus.approved => AppColors.spotifyGreen,
      ContentStatus.rejected => AppColors.banRed,
    };

    return InkWell(
      onTap: () => _openRelease(item),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(6),
              ),
              clipBehavior: Clip.antiAlias,
              child: item.coverUrl != null &&
                      item.coverUrl!.startsWith('http')
                  ? CachedNetworkImage(
                      imageUrl: item.coverUrl!,
                      fit: BoxFit.cover,
                      errorWidget: (_, __, ___) => const Icon(
                        Icons.music_note,
                        color: AppColors.textSecondary,
                      ),
                    )
                  : const Icon(
                      Icons.music_note,
                      color: AppColors.textSecondary,
                    ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    item.type.badgeLabel,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: statusColor),
              ),
              child: Text(
                item.status.badgeLabel,
                style: TextStyle(
                  color: statusColor,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const Icon(Icons.chevron_right, color: AppColors.textSecondary),
          ],
        ),
      ),
    );
  }
}
