import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:palette_generator/palette_generator.dart';

import '../models/album_model.dart';
import '../models/song_model.dart';
import '../services/audio_player_service.dart';
import '../services/auth_service.dart';
import '../services/home_service.dart';
import '../utils/app_theme.dart';
import '../widgets/album_song_tile.dart';
import 'player_screen.dart';

/// Màn hình chi tiết 1 Album/EP — nền gradient động lấy màu chủ đạo từ
/// ảnh bìa (giống cách làm ở PlayerScreen), danh sách bài hát query theo
/// `albumId`.
///
/// [album] được truyền thẳng từ nơi điều hướng tới (ví dụ [AlbumCard] ở
/// Trang chủ) — không fetch lại từ Firestore để tiết kiệm 1 lượt đọc.
class AlbumDetailScreen extends StatefulWidget {
  const AlbumDetailScreen({super.key, required this.album});

  final AlbumModel album;

  @override
  State<AlbumDetailScreen> createState() => _AlbumDetailScreenState();
}

class _AlbumDetailScreenState extends State<AlbumDetailScreen> {
  final HomeService _homeService = HomeService.instance;
  final AudioPlayerService _audioService = AudioPlayerService.instance;

  List<Color> _gradientColors = const [AppColors.surface, AppColors.background];

  @override
  void initState() {
    super.initState();
    _extractGradient();
  }

  Future<void> _extractGradient() async {
    if (widget.album.coverUrl.isEmpty) return;
    try {
      final palette = await PaletteGenerator.fromImageProvider(
        CachedNetworkImageProvider(widget.album.coverUrl),
        maximumColorCount: 12,
      );
      final dominant = palette.dominantColor?.color ?? AppColors.surface;
      final gradient = [
        Color.lerp(dominant, Colors.black, 0.1)!,
        AppColors.background,
      ];
      if (mounted) setState(() => _gradientColors = gradient);
    } catch (_) {
      // Giữ nguyên gradient mặc định nếu không tải/phân tích được ảnh.
    }
  }

  String? get _uid => AuthService.instance.currentUser?.uid;

  Future<void> _playSong(List<SongModel> queue, int index) async {
    await _audioService.loadQueue(queue, initialIndex: index);
    final uid = _uid;
    if (uid != null) {
      await _homeService.markSongAsPlayed(uid, queue[index]);
    }
    if (!mounted) return;
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PlayerScreen()));
  }

  Future<void> _playAll(List<SongModel> queue) async {
    if (queue.isEmpty) return;
    await _playSong(queue, 0);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: AnimatedContainer(
        duration: const Duration(milliseconds: 600),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: _gradientColors,
            stops: const [0.0, 0.6],
          ),
        ),
        child: SafeArea(
          child: StreamBuilder<List<SongModel>>(
            stream: _homeService.songsByAlbumStream(widget.album.id),
            builder: (context, snapshot) {
              final songs = snapshot.data ?? [];
              return CustomScrollView(
                slivers: [
                  SliverToBoxAdapter(child: _buildHeader(context)),
                  SliverToBoxAdapter(child: _buildInfoSection()),
                  SliverToBoxAdapter(child: _buildActionBar(songs)),
                  const SliverToBoxAdapter(child: SizedBox(height: 12)),
                  if (!snapshot.hasData)
                    const SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: 32),
                        child: Center(child: CircularProgressIndicator(color: AppColors.primaryGreen)),
                      ),
                    )
                  else if (songs.isEmpty)
                    const SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                        child: Text('Album này chưa có bài hát nào', style: AppTextStyles.subtitle),
                      ),
                    )
                  else
                    SliverList.builder(
                      itemCount: songs.length,
                      itemBuilder: (context, index) => AlbumSongTile(
                        song: songs[index],
                        onTap: () => _playSong(songs, index),
                      ),
                    ),
                  const SliverToBoxAdapter(child: SizedBox(height: 32)),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    final coverSize = MediaQuery.of(context).size.width * 0.62;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Row(
            children: [
              IconButton(
                icon: const Icon(Icons.arrow_back, color: AppColors.textPrimary),
                onPressed: () => Navigator.of(context).maybePop(),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: CachedNetworkImage(
            imageUrl: widget.album.coverUrl,
            width: coverSize,
            height: coverSize,
            fit: BoxFit.cover,
            placeholder: (context, url) => Container(width: coverSize, height: coverSize, color: AppColors.surface),
            errorWidget: (context, url, error) => Container(
              width: coverSize,
              height: coverSize,
              color: AppColors.surface,
              child: const Icon(Icons.album, color: AppColors.textSecondary, size: 48),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildInfoSection() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.album.title,
            style: AppTextStyles.heading.copyWith(fontSize: 26),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              if (widget.album.artistAvatarUrl.isNotEmpty)
                ClipOval(
                  child: CachedNetworkImage(
                    imageUrl: widget.album.artistAvatarUrl,
                    width: 24,
                    height: 24,
                    fit: BoxFit.cover,
                    errorWidget: (context, url, error) => const CircleAvatar(radius: 12, backgroundColor: AppColors.surface),
                  ),
                ),
              if (widget.album.artistAvatarUrl.isNotEmpty) const SizedBox(width: 8),
              Text(
                widget.album.artist,
                style: AppTextStyles.label,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(widget.album.formattedTypeAndDate, style: AppTextStyles.subtitle),
        ],
      ),
    );
  }

  Widget _buildActionBar(List<SongModel> songs) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 16, 16, 0),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.favorite_border, color: AppColors.textPrimary),
            onPressed: () {},
          ),
          IconButton(
            icon: const Icon(Icons.download_outlined, color: AppColors.textPrimary),
            onPressed: () {},
          ),
          IconButton(
            icon: const Icon(Icons.more_vert, color: AppColors.textPrimary),
            onPressed: () {},
          ),
          const Spacer(),
          IconButton(
            icon: const Icon(Icons.shuffle, color: AppColors.primaryGreen),
            onPressed: () {},
          ),
          GestureDetector(
            onTap: () => _playAll(songs),
            child: Container(
              width: 56,
              height: 56,
              decoration: const BoxDecoration(color: AppColors.primaryGreen, shape: BoxShape.circle),
              child: const Icon(Icons.play_arrow, color: Colors.black, size: 32),
            ),
          ),
        ],
      ),
    );
  }
}
