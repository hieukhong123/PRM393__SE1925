import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../mock/mock_admin_users.dart';
import '../../models/app_user.dart';
import '../../models/song_model.dart';
import '../../services/admin_user_service.dart';
import '../../services/audio_player_service.dart';
import '../../utils/admin_user_guards.dart';
import '../../utils/app_theme.dart';
import '../../widgets/admin/ban_user_dialog.dart';
import '../../widgets/admin/change_role_sheet.dart';
import '../player_screen.dart';
import '../playlist_detail_screen.dart';

/// UC-12 — Admin User Detail.
class UserDetailScreen extends StatefulWidget {
  const UserDetailScreen({
    super.key,
    required this.userId,
    required this.currentAdmin,
  });

  final String userId;
  final AppUser currentAdmin;

  @override
  State<UserDetailScreen> createState() => _UserDetailScreenState();
}

class _UserDetailScreenState extends State<UserDetailScreen> {
  final _service = AdminUserService.instance;

  AppUser? _user;
  List<MockRecentTrack> _recent = const [];
  List<MockPlaylistCard> _playlists = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final user = await _service.getById(widget.userId);
    if (user == null) {
      if (!mounted) return;
      setState(() {
        _user = null;
        _loading = false;
      });
      return;
    }
    final recent = await _service.getRecentlyPlayed(user.uid);
    final playlists = await _service.getPlaylists(user.uid);
    if (!mounted) return;
    setState(() {
      _user = user;
      _recent = recent;
      _playlists = playlists;
      _loading = false;
    });
  }

  Future<void> _refreshUser() async {
    final user = await _service.getById(widget.userId);
    if (user == null || !mounted) return;
    setState(() => _user = user);
  }

  Future<void> _onBan() async {
    final user = _user;
    if (user == null) return;
    final blocked = AdminUserGuards.banBlockedReason(
      actor: widget.currentAdmin,
      target: user,
    );
    if (blocked != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(blocked)),
      );
      return;
    }
    final ok = await showBanUserDialog(context, user);
    if (!ok || !mounted) return;
    await _service.banUser(user.uid);
    if (!mounted) return;
    await _refreshUser();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('${user.username} đã bị khóa.')),
    );
  }

  Future<void> _onUnban() async {
    final user = _user;
    if (user == null) return;
    final ok = await showUnbanUserDialog(context, user);
    if (!ok || !mounted) return;
    await _service.unbanUser(user.uid);
    if (!mounted) return;
    await _refreshUser();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('${user.username} đã được mở khóa.')),
    );
  }

  Future<void> _onChangeRole() async {
    final user = _user;
    if (user == null || user.isBanned) return;
    final newRole = await showChangeRoleSheet(
      context,
      user,
      currentAdmin: widget.currentAdmin,
    );
    if (newRole == null || !mounted) return;
    await _refreshUser();
    if (!mounted) return;
    final roleLabel = newRole == 'admin' ? 'Admin' : 'Người dùng';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Đã cập nhật vai trò thành $roleLabel.')),
    );
  }

  Future<void> _playRecent(SongModel? song) async {
    if (song == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Không tìm thấy bài hát để phát.')),
      );
      return;
    }
    await AudioPlayerService.instance.loadQueue([song], initialIndex: 0);
    if (!mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const PlayerScreen()),
    );
  }

  void _openPlaylist(MockPlaylistCard card) {
    final playlist = card.playlist;
    final user = _user;
    if (playlist == null || user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Không mở được danh sách phát.')),
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PlaylistDetailScreen(
          playlist: playlist,
          ownerUid: user.uid,
          readOnly: true,
        ),
      ),
    );
  }

  String _fmtDate(DateTime? d) {
    if (d == null) return '—';
    return DateFormat('dd/MM/yyyy').format(d);
  }

  String _fmtLastLogin(DateTime? d) {
    if (d == null) return '—';
    final diff = DateTime.now().difference(d);
    if (diff.inMinutes < 60) {
      final m = diff.inMinutes.clamp(1, 59);
      return '$m phút trước';
    }
    if (diff.inHours < 24) {
      final h = diff.inHours;
      return '$h giờ trước';
    }
    if (diff.inDays < 7) {
      final days = diff.inDays;
      return '$days ngày trước';
    }
    return DateFormat('dd/MM/yyyy').format(d);
  }

  String _roleLabel(String role) {
    return switch (role) {
      'admin' => 'ADMIN',
      'artist' => 'NGHỆ SĨ',
      _ => 'NGƯỜI DÙNG',
    };
  }

  Color _roleColor(String role) {
    if (role == 'user') return AppColors.textPrimary;
    return AppColors.spotifyGreen;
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
          'Chi tiết người dùng',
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
          : _user == null
              ? const Center(
                  child: Text(
                    'Không tìm thấy người dùng',
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                )
              : _buildBody(_user!),
    );
  }

  Widget _buildBody(AppUser user) {
    final initial =
        user.username.isNotEmpty ? user.username[0].toUpperCase() : '?';
    final statusColor =
        user.isBanned ? AppColors.banRed : AppColors.spotifyGreen;
    final canChangeRole = !user.isBanned && user.role != 'artist';

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(12),
                    image: user.photoUrl != null
                        ? DecorationImage(
                            image: NetworkImage(user.photoUrl!),
                            fit: BoxFit.cover,
                          )
                        : null,
                  ),
                  alignment: Alignment.center,
                  child: user.photoUrl == null
                      ? Text(
                          initial,
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 28,
                            fontWeight: FontWeight.w700,
                          ),
                        )
                      : null,
                ),
                Positioned(
                  right: -2,
                  bottom: -2,
                  child: Container(
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      color: statusColor,
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.background, width: 2),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    user.username,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    user.email,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _Badge(
                        label: _roleLabel(user.role),
                        color: _roleColor(user.role),
                      ),
                      _Badge(
                        label: user.isBanned ? 'ĐÃ KHÓA' : 'HOẠT ĐỘNG',
                        color: user.isBanned
                            ? AppColors.banRed
                            : AppColors.spotifyGreen,
                        filled: true,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Tham gia ${_fmtDate(user.createdAt)}',
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                  Text(
                    'Đăng nhập gần nhất ${_fmtLastLogin(user.lastLoginAt)}',
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(
              child: _ActionChipButton(
                icon: user.isBanned ? Icons.lock_open : Icons.block,
                label: user.isBanned ? 'Mở khóa' : 'Khóa',
                color: user.isBanned ? AppColors.spotifyGreen : AppColors.banRed,
                onTap: user.isBanned ? _onUnban : _onBan,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _ActionChipButton(
                icon: Icons.manage_accounts_outlined,
                label: 'Đổi vai trò',
                color: AppColors.spotifyGreen,
                onTap: canChangeRole ? _onChangeRole : null,
              ),
            ),
          ],
        ),
        const SizedBox(height: 28),
        const _SectionTitle('Thông tin cá nhân'),
        const SizedBox(height: 8),
        _PersonalInfoGrid(
          gender: user.gender ?? '—',
          phone: user.phone ?? '—',
          dob: _fmtDate(user.dateOfBirth),
          country: user.country ?? '—',
        ),
        const SizedBox(height: 28),
        const _SectionTitle('Nghe gần đây'),
        const SizedBox(height: 8),
        if (_recent.isEmpty)
          const Padding(
            padding: EdgeInsets.only(bottom: 12),
            child: Text(
              'Chưa có bài nghe gần đây',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
            ),
          )
        else
          ..._recent.map(
            (t) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: InkWell(
                onTap: () => _playRecent(t.song),
                child: Row(
                  children: [
                    _CoverWithPlayButton(
                      playSize: 22,
                      child: t.coverUrl != null
                          ? Image.network(
                              t.coverUrl!,
                              width: 48,
                              height: 48,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => _coverPlaceholder(),
                            )
                          : _coverPlaceholder(),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            t.title,
                            style: const TextStyle(
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            t.artist,
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        const SizedBox(height: 20),
        const _SectionTitle('Danh sách phát'),
        const SizedBox(height: 8),
        if (_playlists.isEmpty)
          const Text(
            'Chưa có danh sách phát',
            style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
          )
        else
          GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: _playlists.length,
          gridDelegate: const SpacedGridDelegate(),
          itemBuilder: (context, index) {
            final p = _playlists[index];
            return InkWell(
              onTap: () => _openPlaylist(p),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AspectRatio(
                    aspectRatio: 1,
                    child: _CoverWithPlayButton(
                      borderRadius: 8,
                      playSize: 36,
                      child: p.coverUrl != null
                          ? Image.network(
                              p.coverUrl!,
                              width: double.infinity,
                              height: double.infinity,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) =>
                                  _coverPlaceholder(big: true),
                            )
                          : _coverPlaceholder(big: true),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    p.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                  Text(
                    '${p.trackCount} bài hát',
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _coverPlaceholder({bool big = false}) {
    return Container(
      width: big ? double.infinity : 48,
      height: big ? double.infinity : 48,
      color: AppColors.surface,
      child: const Icon(Icons.music_note, color: AppColors.textSecondary),
    );
  }
}

class SpacedGridDelegate extends SliverGridDelegateWithFixedCrossAxisCount {
  const SpacedGridDelegate()
      : super(
          crossAxisCount: 2,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 0.78,
        );
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        color: AppColors.textPrimary,
        fontSize: 16,
        fontWeight: FontWeight.w800,
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({
    required this.label,
    required this.color,
    this.filled = false,
  });

  final String label;
  final Color color;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: filled ? color.withValues(alpha: 0.15) : Colors.transparent,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: color),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.4,
        ),
      ),
    );
  }
}

class _ActionChipButton extends StatelessWidget {
  const _ActionChipButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: onTap,
        icon: Icon(
          icon,
          size: 16,
          color: onTap == null ? AppColors.border : color,
        ),
        label: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: onTap == null ? AppColors.border : color,
            fontWeight: FontWeight.w700,
            fontSize: 11,
          ),
        ),
        style: OutlinedButton.styleFrom(
          side: BorderSide(
            color: (onTap == null ? AppColors.border : color)
                .withValues(alpha: 0.6),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
          visualDensity: VisualDensity.compact,
        ),
      ),
    );
  }
}

/// Green play badge centered on album/playlist cover.
class _CoverWithPlayButton extends StatelessWidget {
  const _CoverWithPlayButton({
    required this.child,
    this.borderRadius = 6,
    this.playSize = 28,
  });

  final Widget child;
  final double borderRadius;
  final double playSize;

  @override
  Widget build(BuildContext context) {
    final iconSize = playSize * 0.55;
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: Stack(
        alignment: Alignment.center,
        children: [
          child,
          Container(
            width: playSize,
            height: playSize,
            decoration: BoxDecoration(
              color: AppColors.spotifyGreen,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.35),
                  blurRadius: 6,
                ),
              ],
            ),
            child: Icon(
              Icons.play_arrow_rounded,
              color: Colors.black,
              size: iconSize,
            ),
          ),
        ],
      ),
    );
  }
}

class _PersonalInfoGrid extends StatelessWidget {
  const _PersonalInfoGrid({
    required this.gender,
    required this.phone,
    required this.dob,
    required this.country,
  });

  final String gender;
  final String phone;
  final String dob;
  final String country;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _InfoCell(label: 'Giới tính', value: gender)),
              const SizedBox(width: 12),
              Expanded(child: _InfoCell(label: 'SĐT', value: phone)),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _InfoCell(label: 'Ngày sinh', value: dob)),
              const SizedBox(width: 12),
              Expanded(child: _InfoCell(label: 'Quốc gia', value: country)),
            ],
          ),
        ],
      ),
    );
  }
}

class _InfoCell extends StatelessWidget {
  const _InfoCell({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: AppColors.textSecondary,
            fontSize: 12,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
