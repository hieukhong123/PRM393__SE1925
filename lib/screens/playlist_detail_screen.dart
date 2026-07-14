import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../models/playlist_model.dart';
import '../models/song_model.dart';
import '../services/audio_player_service.dart';
import '../services/auth_service.dart';
import '../services/home_service.dart';
import '../services/library_service.dart';
import '../utils/app_theme.dart';
import '../widgets/numbered_song_tile.dart';
import '../widgets/suggested_song_row.dart';
import 'add_songs_to_playlist_sheet.dart';
import 'player_screen.dart';

/// Màn hình chi tiết 1 danh sách phát do người dùng tự tạo (giống ảnh 2).
///
/// - Đầu trang: ảnh bìa (ô xám + icon bút nếu chưa có bài hát nào), tên
///   playlist, nút "Thay đổi" để đổi tên, tên chủ sở hữu, tổng thời lượng.
/// - Nút "Thêm vào danh sách phát này" -> mở [AddSongsToPlaylistSheet]
///   (giống ảnh 3).
/// - Nếu playlist đã có bài hát: hiện danh sách bài hát trong playlist,
///   bấm vào để phát nhạc, bấm "..." để xoá khỏi playlist.
/// - Luôn hiện thêm "Các bài hát được đề xuất" bên dưới để có thể thêm
///   nhanh 1 bài mà không cần mở bottom sheet.
class PlaylistDetailScreen extends StatefulWidget {
  const PlaylistDetailScreen({
    super.key,
    required this.playlist,
    this.ownerUid,
    this.readOnly = false,
  });

  final PlaylistModel playlist;

  /// Playlist owner; defaults to the signed-in user.
  final String? ownerUid;

  /// When true (admin viewing another user's playlist), hide edit actions.
  final bool readOnly;

  @override
  State<PlaylistDetailScreen> createState() => _PlaylistDetailScreenState();
}

class _PlaylistDetailScreenState extends State<PlaylistDetailScreen> {
  final LibraryService _libraryService = LibraryService.instance;
  final HomeService _homeService = HomeService.instance;
  final AudioPlayerService _audioService = AudioPlayerService.instance;

  String? get _uid => AuthService.instance.currentUser?.uid;

  String? get _ownerUid => widget.ownerUid ?? _uid;

  bool get _canEdit => !widget.readOnly && _ownerUid != null && _ownerUid == _uid;

  Future<void> _playSong(List<SongModel> queue, int index) async {
    await _audioService.loadQueue(queue, initialIndex: index);
    final uid = _uid;
    if (uid != null) {
      await _homeService.markSongAsPlayed(uid, queue[index]);
    }
    if (!mounted) return;
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PlayerScreen()));
  }

  void _openAddSongsSheet() {
    if (!_canEdit) return;
    AddSongsToPlaylistSheet.show(context, playlistId: widget.playlist.id);
  }

  Future<void> _renamePlaylist(String currentTitle) async {
    final uid = _ownerUid;
    if (!_canEdit || uid == null) return;
    final controller = TextEditingController(text: currentTitle);

    final newTitle = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.surface,
          title: const Text('Đổi tên danh sách phát', style: AppTextStyles.label),
          content: TextField(
            controller: controller,
            autofocus: true,
            style: const TextStyle(color: AppColors.textPrimary),
            cursorColor: AppColors.primaryGreen,
            decoration: const InputDecoration(
              enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: AppColors.border)),
              focusedBorder: UnderlineInputBorder(borderSide: BorderSide(color: AppColors.primaryGreen)),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Huỷ', style: TextStyle(color: AppColors.textSecondary)),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(controller.text),
              child: const Text('Lưu', style: TextStyle(color: AppColors.primaryGreen)),
            ),
          ],
        );
      },
    );

    if (newTitle == null || newTitle.trim().isEmpty) return;
    await _libraryService.renamePlaylist(uid, widget.playlist.id, newTitle);
  }

  void _showMoreMenu(SongModel song) {
    if (!_canEdit) return;
    final uid = _ownerUid;
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (sheetContext) {
        return SafeArea(
          child: Wrap(
            children: [
              ListTile(
                leading: const Icon(Icons.remove_circle_outline, color: AppColors.error),
                title: const Text('Xoá khỏi danh sách phát này', style: AppTextStyles.label),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  if (uid != null) {
                    _libraryService.removeSongFromPlaylist(uid, widget.playlist.id, song.id);
                  }
                },
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final ownerUid = _ownerUid;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: StreamBuilder<List<SongModel>>(
          stream: ownerUid == null
              ? const Stream.empty()
              : _libraryService.playlistSongsStream(ownerUid, widget.playlist.id),
          builder: (context, playlistSnapshot) {
            final playlistSongs = playlistSnapshot.data ?? [];
            final addedIds = playlistSongs.map((s) => s.id).toSet();

            return CustomScrollView(
              slivers: [
                SliverToBoxAdapter(child: _buildHeader(playlistSongs)),
                if (_canEdit) SliverToBoxAdapter(child: _buildAddButton()),
                if (playlistSongs.isNotEmpty) ...[
                  SliverToBoxAdapter(child: _buildSectionTitle('Bài hát trong danh sách')),
                  SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final song = playlistSongs[index];
                        return NumberedSongTile(
                          index: index + 1,
                          song: song,
                          onTap: () => _playSong(playlistSongs, index),
                          onMoreTap: _canEdit ? () => _showMoreMenu(song) : null,
                        );
                      },
                      childCount: playlistSongs.length,
                    ),
                  ),
                  const SliverToBoxAdapter(child: SizedBox(height: 12)),
                ],
                if (_canEdit) ...[
                  SliverToBoxAdapter(child: _buildSectionTitle('Các bài hát được đề xuất')),
                  const SliverToBoxAdapter(child: SizedBox(height: 4)),
                  SliverToBoxAdapter(
                    child: StreamBuilder<List<SongModel>>(
                      stream: _homeService.allSongsStream(),
                      builder: (context, suggestedSnapshot) {
                        if (!suggestedSnapshot.hasData) {
                          return const Padding(
                            padding: EdgeInsets.symmetric(vertical: 24),
                            child: Center(
                              child: CircularProgressIndicator(
                                color: AppColors.primaryGreen,
                              ),
                            ),
                          );
                        }
                        final suggested = suggestedSnapshot.data!;
                        if (suggested.isEmpty) {
                          return const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 16),
                            child: Text(
                              'Chưa có bài hát nào để gợi ý',
                              style: AppTextStyles.subtitle,
                            ),
                          );
                        }
                        return Column(
                          children: suggested.map((song) {
                            return SuggestedSongRow(
                              song: song,
                              isAdded: addedIds.contains(song.id),
                              onAddTap: () {
                                if (ownerUid == null) return;
                                _libraryService.addSongToPlaylist(
                                  ownerUid,
                                  widget.playlist.id,
                                  song,
                                );
                              },
                            );
                          }).toList(),
                        );
                      },
                    ),
                  ),
                ],
                const SliverToBoxAdapter(child: SizedBox(height: 24)),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildHeader(List<SongModel> playlistSongs) {
    final totalSeconds = playlistSongs.fold<int>(0, (sum, s) => sum + s.duration.inSeconds);
    final totalMinutes = (totalSeconds / 60).floor();

    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconButton(
                icon: const Icon(Icons.arrow_back, color: AppColors.textPrimary),
                onPressed: () => Navigator.of(context).maybePop(),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildCover(playlistSongs),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              widget.playlist.title,
                              style: AppTextStyles.heading.copyWith(fontSize: 20),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (_canEdit)
                            OutlinedButton(
                              onPressed: () => _renamePlaylist(widget.playlist.title),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.textPrimary,
                                side: const BorderSide(color: AppColors.border),
                                shape: const StadiumBorder(),
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                              ),
                              child: const Text('Thay đổi', style: TextStyle(fontSize: 12)),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          const CircleAvatar(
                            radius: 10,
                            backgroundColor: AppColors.primaryGreen,
                            child: Icon(Icons.person, size: 12, color: Colors.black),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              widget.playlist.ownerName,
                              style: AppTextStyles.label.copyWith(fontSize: 13),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(Icons.public, size: 14, color: AppColors.textSecondary),
                          const SizedBox(width: 4),
                          Text('$totalMinutes phút', style: AppTextStyles.subtitle),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              children: [
                if (_canEdit) ...[
                  IconButton(
                    icon: const Icon(Icons.ios_share, color: AppColors.textPrimary),
                    onPressed: () {},
                  ),
                  IconButton(
                    icon: const Icon(Icons.more_horiz, color: AppColors.textPrimary),
                    onPressed: () {},
                  ),
                ],
                const Spacer(),
                if (playlistSongs.isNotEmpty)
                  IconButton(
                    icon: const Icon(Icons.play_circle_fill, color: AppColors.primaryGreen, size: 44),
                    onPressed: () => _playSong(playlistSongs, 0),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCover(List<SongModel> playlistSongs) {
    final coverUrl = widget.playlist.coverUrl.isNotEmpty
        ? widget.playlist.coverUrl
        : (playlistSongs.isNotEmpty ? playlistSongs.first.coverUrl : '');

    if (coverUrl.isEmpty) {
      return Container(
        width: 96,
        height: 96,
        color: AppColors.surface,
        child: const Icon(Icons.edit, color: AppColors.textSecondary, size: 28),
      );
    }
    return CachedNetworkImage(
      imageUrl: coverUrl,
      width: 96,
      height: 96,
      fit: BoxFit.cover,
      placeholder: (context, url) => Container(width: 96, height: 96, color: AppColors.surface),
      errorWidget: (context, url, error) => Container(
        width: 96,
        height: 96,
        color: AppColors.surface,
        child: const Icon(Icons.music_note, color: AppColors.textSecondary),
      ),
    );
  }

  Widget _buildAddButton() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: OutlinedButton.icon(
        onPressed: _openAddSongsSheet,
        icon: const Icon(Icons.add, color: AppColors.textPrimary),
        label: const Text('Thêm vào danh sách phát này', style: AppTextStyles.label),
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(double.infinity, 46),
          side: const BorderSide(color: AppColors.border),
          shape: const StadiumBorder(),
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 4),
      child: Text(title, style: AppTextStyles.heading.copyWith(fontSize: 18)),
    );
  }
}
