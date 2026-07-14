import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../models/admin_artist.dart';
import '../services/admin_artist_service.dart';
import '../services/auth_service.dart';
import '../utils/app_theme.dart';
import '../widgets/admin/artist_status_badge.dart';

/// Read-only artist profile for the signed-in approved (or pending/rejected) user.
class MyArtistProfileScreen extends StatefulWidget {
  const MyArtistProfileScreen({super.key});

  @override
  State<MyArtistProfileScreen> createState() => _MyArtistProfileScreenState();
}

class _MyArtistProfileScreenState extends State<MyArtistProfileScreen> {
  final _artistService = AdminArtistService.instance;
  final _auth = AuthService.instance;

  AdminArtist? _artist;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) {
      setState(() {
        _artist = null;
        _loading = false;
      });
      return;
    }
    final app = await _artistService.getApplicationForLinkedUser(uid);
    if (!mounted) return;
    setState(() {
      _artist = app;
      _loading = false;
    });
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
          'Hồ sơ nghệ sĩ',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.spotifyGreen),
            )
          : _artist == null
              ? const Center(
                  child: Text(
                    'Chưa có hồ sơ nghệ sĩ.',
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                )
              : _buildContent(_artist!),
    );
  }

  Widget _buildContent(AdminArtist artist) {
    final avatar = artist.avatarUrl?.trim() ?? '';
    final banner = artist.bannerUrl?.trim() ?? '';
    final hasHttpAvatar =
        avatar.startsWith('http://') || avatar.startsWith('https://');
    final hasHttpBanner =
        banner.startsWith('http://') || banner.startsWith('https://');

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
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
              child: hasHttpBanner
                  ? CachedNetworkImage(
                      imageUrl: banner,
                      fit: BoxFit.cover,
                      errorWidget: (_, __, ___) => const Icon(
                        Icons.landscape_outlined,
                        color: AppColors.textSecondary,
                      ),
                    )
                  : const Icon(
                      Icons.landscape_outlined,
                      size: 40,
                      color: AppColors.textSecondary,
                    ),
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
                child: hasHttpAvatar
                    ? CachedNetworkImage(
                        imageUrl: avatar,
                        fit: BoxFit.cover,
                        errorWidget: (_, __, ___) => const Icon(
                          Icons.person_outline,
                          color: AppColors.textSecondary,
                        ),
                      )
                    : const Icon(
                        Icons.person_outline,
                        size: 36,
                        color: AppColors.textSecondary,
                      ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 40),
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
        if (artist.isApproved) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              if (artist.isVerified)
                _chip('Đã xác minh', AppColors.spotifyGreen),
              _chip(
                artist.allowUploads ? 'Upload bật' : 'Upload tắt',
                artist.allowUploads
                    ? AppColors.spotifyGreen
                    : AppColors.textSecondary,
              ),
            ],
          ),
        ],
        if (artist.isRejected &&
            (artist.rejectionReason?.trim().isNotEmpty ?? false)) ...[
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.banRed.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Lý do từ chối',
                  style: TextStyle(
                    color: AppColors.banRed,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  artist.rejectionReason!,
                  style: const TextStyle(color: AppColors.textPrimary),
                ),
              ],
            ),
          ),
        ],
        if (artist.isPending) ...[
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Text(
              'Hồ sơ đang chờ admin duyệt. Bạn không thể chỉnh sửa sau khi đã gửi.',
              style: TextStyle(color: AppColors.textSecondary, height: 1.4),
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
      ],
    );
  }

  Widget _chip(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
