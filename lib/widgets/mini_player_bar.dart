import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../models/song_model.dart';
import '../screens/player_screen.dart';
import '../services/audio_player_service.dart';
import '../utils/app_theme.dart';

/// Thanh mini-player hiển thị ở dưới cùng màn hình (giống Spotify).
/// - Ẩn hoàn toàn khi không có bài hát nào đang phát.
/// - Tap vào để mở PlayerScreen (màn hình full).
/// - Vuốt lên để mở PlayerScreen, vuốt trái/phải để next/previous.
class MiniPlayerBar extends StatelessWidget {
  const MiniPlayerBar({super.key});

  void _openFullPlayer(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const PlayerScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final audioService = AudioPlayerService.instance;

    return StreamBuilder<SongModel?>(
      stream: audioService.currentSongStream,
      builder: (context, songSnapshot) {
        final song = songSnapshot.data;

        // Không có bài nào đang phát -> không chiếm diện tích.
        if (song == null) return const SizedBox.shrink();

        return GestureDetector(
          onTap: () => _openFullPlayer(context),
          onVerticalDragEnd: (details) {
            final v = details.primaryVelocity ?? 0;
            if (v < -250) _openFullPlayer(context);
          },
          onHorizontalDragEnd: (details) {
            final v = details.primaryVelocity ?? 0;
            if (v < -250) {
              audioService.playNextSong();
            } else if (v > 250) {
              audioService.playPreviousSong();
            }
          },
          child: Container(
            height: 64,
            margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(8),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.35),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildProgressBar(audioService, song),
                Expanded(child: _buildContent(audioService, song)),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildProgressBar(AudioPlayerService audioService, SongModel song) {
    return StreamBuilder<PositionData>(
      stream: audioService.positionDataStream,
      builder: (context, snap) {
        final position = snap.data?.position ?? Duration.zero;
        final duration = snap.data?.duration ?? song.duration;
        final progress = duration.inMilliseconds == 0
            ? 0.0
            : (position.inMilliseconds / duration.inMilliseconds)
            .clamp(0.0, 1.0);

        return LinearProgressIndicator(
          value: progress,
          minHeight: 2,
          backgroundColor: AppColors.border,
          valueColor: const AlwaysStoppedAnimation(AppColors.primaryGreen),
        );
      },
    );
  }

  Widget _buildContent(AudioPlayerService audioService, SongModel song) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: CachedNetworkImage(
              imageUrl: song.coverUrl,
              width: 44,
              height: 44,
              fit: BoxFit.cover,
              placeholder: (context, url) => Container(
                width: 44,
                height: 44,
                color: AppColors.background,
              ),
              errorWidget: (context, url, error) => Container(
                width: 44,
                height: 44,
                color: AppColors.background,
                child: const Icon(
                  Icons.music_note,
                  size: 20,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  song.title,
                  style: AppTextStyles.subtitle.copyWith(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  song.artist,
                  style: AppTextStyles.subtitle.copyWith(fontSize: 12),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          IconButton(
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            icon: const Icon(
              Icons.skip_previous,
              color: AppColors.textPrimary,
              size: 26,
            ),
            onPressed: audioService.playPreviousSong,
          ),
          StreamBuilder<bool>(
            stream: audioService.playingStream,
            builder: (context, snapshot) {
              final isPlaying = snapshot.data ?? false;
              return IconButton(
                icon: Icon(
                  isPlaying ? Icons.pause : Icons.play_arrow,
                  color: AppColors.textPrimary,
                  size: 28,
                ),
                onPressed: audioService.togglePlayPause,
              );
            },
          ),
          IconButton(
            icon: const Icon(
              Icons.skip_next,
              color: AppColors.textPrimary,
              size: 26,
            ),
            onPressed: audioService.playNextSong,
          ),
        ],
      ),
    );
  }
}