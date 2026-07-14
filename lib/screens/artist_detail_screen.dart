import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../models/artist_model.dart';
import '../models/song_model.dart';
import '../services/artist_service.dart';
import '../services/audio_player_service.dart';
import '../services/auth_service.dart';
import '../services/home_service.dart';
import '../utils/app_theme.dart';
import '../widgets/numbered_song_tile.dart';
import 'player_screen.dart';

/// Màn hình chi tiết 1 nghệ sĩ — banner lớn ở trên, nút Theo dõi/Play,
/// danh sách bài hát "Phổ biến" của nghệ sĩ đó (query theo `artistId`).
///
/// [artist] được truyền thẳng từ nơi điều hướng tới (ví dụ từ
/// [ArtistCircleCard] ở Trang chủ) — không fetch lại từ Firestore để tiết
/// kiệm 1 lượt đọc, vì dữ liệu ArtistModel đã có sẵn trong tay lúc bấm vào.
class ArtistDetailScreen extends StatefulWidget {
  const ArtistDetailScreen({super.key, required this.artist});

  final ArtistModel artist;

  @override
  State<ArtistDetailScreen> createState() => _ArtistDetailScreenState();
}

class _ArtistDetailScreenState extends State<ArtistDetailScreen> {
  final ArtistService _artistService = ArtistService.instance;
  final HomeService _homeService = HomeService.instance;
  final AudioPlayerService _audioService = AudioPlayerService.instance;

  String? get _uid => AuthService.instance.currentUser?.uid;

  Future<void> _toggleFollow(bool isCurrentlyFollowing) async {
    final uid = _uid;
    if (uid == null) return;
    if (isCurrentlyFollowing) {
      await _artistService.unfollowArtist(uid, widget.artist.id);
    } else {
      await _artistService.followArtist(uid, widget.artist);
    }
  }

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
      body: StreamBuilder<List<SongModel>>(
        stream: _artistService.songsByArtistStream(widget.artist.id),
        builder: (context, snapshot) {
          final songs = snapshot.data ?? [];
          return CustomScrollView(
            slivers: [
              _buildBannerHeader(context),
              SliverToBoxAdapter(child: _buildActionBar(songs)),
              const SliverToBoxAdapter(child: SizedBox(height: 16)),
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16),
                  child: Text('Phổ biến', style: AppTextStyles.heading),
                ),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 8)),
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
                    child: Text('Nghệ sĩ này chưa có bài hát nào', style: AppTextStyles.subtitle),
                  ),
                )
              else
                SliverList.builder(
                  itemCount: songs.length,
                  itemBuilder: (context, index) => NumberedSongTile(
                    index: index + 1,
                    song: songs[index],
                    onTap: () => _playSong(songs, index),
                  ),
                ),
              const SliverToBoxAdapter(child: SizedBox(height: 32)),
            ],
          );
        },
      ),
    );
  }

  Widget _buildBannerHeader(BuildContext context) {
    return SliverAppBar(
      pinned: true,
      expandedHeight: 380,
      backgroundColor: AppColors.background,
      leading: IconButton(
        icon: const CircleAvatar(
          backgroundColor: Colors.black45,
          child: Icon(Icons.arrow_back, color: Colors.white),
        ),
        onPressed: () => Navigator.of(context).maybePop(),
      ),
      flexibleSpace: FlexibleSpaceBar(
        background: Stack(
          fit: StackFit.expand,
          children: [
            CachedNetworkImage(
              imageUrl: widget.artist.bannerUrl,
              fit: BoxFit.cover,
              placeholder: (context, url) => Container(color: AppColors.surface),
              errorWidget: (context, url, error) => Container(color: AppColors.surface),
            ),
            // Gradient tối dần xuống dưới để chữ tên nghệ sĩ luôn đọc được
            // dù ảnh nền sáng màu.
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, Colors.black87],
                  stops: [0.4, 1.0],
                ),
              ),
            ),
            Align(
              alignment: Alignment.bottomLeft,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      widget.artist.name,
                      style: AppTextStyles.heading.copyWith(fontSize: 34),
                    ),
                    const SizedBox(height: 8),
                    if (widget.artist.isVerified)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.verified, color: AppColors.primaryGreen, size: 18),
                          const SizedBox(width: 6),
                          const Text(
                            'Do NovaMusic xác minh',
                            style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w700, fontSize: 13),
                          ),
                        ],
                      ),
                    const SizedBox(height: 6),
                    Text(
                      widget.artist.formattedMonthlyListeners,
                      style: AppTextStyles.subtitle,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionBar(List<SongModel> songs) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Row(
        children: [
          StreamBuilder<bool>(
            stream: _uid == null
                ? const Stream<bool>.empty()
                : _artistService.isFollowingArtistStream(_uid!, widget.artist.id),
            builder: (context, snapshot) {
              final isFollowing = snapshot.data ?? false;
              return OutlinedButton(
                onPressed: () => _toggleFollow(isFollowing),
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: isFollowing ? AppColors.textPrimary : AppColors.border),
                  shape: const StadiumBorder(),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                ),
                child: Text(
                  isFollowing ? 'Đang theo dõi' : 'Theo dõi',
                  style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w700),
                ),
              );
            },
          ),
          const Spacer(),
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
