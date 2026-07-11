import 'dart:async';
import 'dart:ui';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:palette_generator/palette_generator.dart';

import '../models/song_model.dart';
import '../services/audio_player_service.dart';
import '../utils/app_theme.dart';
import '../widgets/lyrics_view.dart';

class PlayerScreen extends StatefulWidget {
  const PlayerScreen({super.key});

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen>
    with SingleTickerProviderStateMixin {
  final AudioPlayerService _audioService = AudioPlayerService.instance;
  late final TabController _tabController;

  final Map<String, List<Color>> _gradientCache = {};
  List<Color> _currentGradient = const [
    AppColors.background,
    AppColors.background,
  ];

  bool _isFavorite = false;

  StreamSubscription<SongModel?>? _songSub;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _extractGradientIfNeeded(_audioService.currentSong);
    // Lắng nghe currentSongStream MỘT LẦN ở đây thay vì gọi
    // _extractGradientIfNeeded() bên trong build() (vốn chạy lại mỗi khi
    // widget rebuild, gây side-effect + setState liên tục không cần thiết).
    _songSub = _audioService.currentSongStream.listen(_extractGradientIfNeeded);
  }

  @override
  void dispose() {
    _songSub?.cancel();
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _extractGradientIfNeeded(SongModel? song) async {
    if (song == null || song.coverUrl.isEmpty) return;
    if (_gradientCache.containsKey(song.coverUrl)) {
      setState(() => _currentGradient = _gradientCache[song.coverUrl]!);
      return;
    }
    try {
      final palette = await PaletteGenerator.fromImageProvider(
        CachedNetworkImageProvider(song.coverUrl),
        maximumColorCount: 12,
      );
      final dominant = palette.dominantColor?.color ?? AppColors.surface;
      final darkVariant = palette.darkMutedColor?.color ?? Colors.black;
      final gradient = [
        Color.lerp(dominant, Colors.black, 0.15)!,
        Color.lerp(darkVariant, Colors.black, 0.65)!,
        AppColors.background,
      ];
      _gradientCache[song.coverUrl] = gradient;
      if (mounted) setState(() => _currentGradient = gradient);
    } catch (_) {}
  }

  String _formatDuration(Duration d) {
    final minutes = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<SongModel?>(
      stream: _audioService.currentSongStream,
      builder: (context, songSnapshot) {
        final song = songSnapshot.data;

        if (song == null) {
          return const Scaffold(
            backgroundColor: AppColors.background,
            body: Center(
              child: Text('Chưa có bài hát nào đang phát', style: AppTextStyles.subtitle),
            ),
          );
        }

        return Scaffold(
          extendBodyBehindAppBar: true,
          body: AnimatedContainer(
            duration: const Duration(milliseconds: 600),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: _currentGradient,
              ),
            ),
            child: SafeArea(
              child: Column(
                children: [
                  _buildTopBar(context, song),
                  const SizedBox(height: 8),
                  TabBar(
                    controller: _tabController,
                    indicatorColor: AppColors.primaryGreen,
                    labelColor: AppColors.textPrimary,
                    unselectedLabelColor: AppColors.textSecondary,
                    tabs: const [
                      Tab(text: 'Đang phát'),
                      Tab(text: 'Lời bài hát'),
                    ],
                  ),
                  Expanded(
                    child: TabBarView(
                      controller: _tabController,
                      children: [
                        _buildNowPlayingTab(context, song),
                        StreamBuilder<PositionData>(
                          stream: _audioService.positionDataStream,
                          builder: (context, snap) {
                            final position = snap.data?.position ?? Duration.zero;
                            return LyricsView(
                              lyrics: song.lyrics,
                              currentPosition: position,
                              onLineTap: (time) => _audioService.seek(time),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  // ==================== CÁC HÀM ĐÃ FIX ====================

  Widget _buildTopBar(BuildContext context, SongModel song) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            icon: const Icon(Icons.arrow_back_ios, color: AppColors.textPrimary),
            onPressed: () => Navigator.pop(context),
          ),
          const Text(
            'Đang phát',
            style: AppTextStyles.heading,
          ),
          IconButton(
            icon: Icon(
              _isFavorite ? Icons.favorite : Icons.favorite_border,
              color: _isFavorite ? AppColors.primaryGreen : AppColors.textPrimary,
            ),
            onPressed: () {
              setState(() => _isFavorite = !_isFavorite);
              // TODO: Thêm logic favorite thật (Firestore)
            },
          ),
        ],
      ),
    );
  }

  Widget _buildNowPlayingTab(BuildContext context, SongModel song) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        children: [
          const Spacer(),
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: CachedNetworkImage(
              imageUrl: song.coverUrl,
              width: double.infinity,
              height: 320,
              fit: BoxFit.cover,
              placeholder: (context, url) => Container(
                color: AppColors.surface,
                child: const Center(child: CircularProgressIndicator()),
              ),
              errorWidget: (context, url, error) => Container(
                color: AppColors.surface,
                child: const Icon(Icons.music_note, size: 100, color: AppColors.textSecondary),
              ),
            ),
          ),
          const SizedBox(height: 40),
          _buildTitleRow(song),
          const SizedBox(height: 8),
          _buildProgressSection(song),
          const SizedBox(height: 40),
          _buildControlButtons(),
          const Spacer(flex: 2),
        ],
      ),
    );
  }

  Widget _buildTitleRow(SongModel song) {
    return Column(
      children: [
        Text(
          song.title,
          style: AppTextStyles.heading.copyWith(fontSize: 24),
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 8),
        Text(
          song.artist,
          style: AppTextStyles.subtitle.copyWith(fontSize: 16),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  Widget _buildProgressSection(SongModel song) {
    return StreamBuilder<PositionData>(
      stream: _audioService.positionDataStream,
      builder: (context, snapshot) {
        final positionData = snapshot.data ?? PositionData(Duration.zero, Duration.zero, song.duration);
        final position = positionData.position;
        final duration = positionData.duration;

        return Column(
          children: [
            SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 4,
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                overlayShape: const RoundSliderOverlayShape(overlayRadius: 20),
                activeTrackColor: AppColors.primaryGreen,
                inactiveTrackColor: AppColors.border,
                thumbColor: AppColors.primaryGreen,
              ),
              child: Slider(
                value: position.inSeconds.toDouble().clamp(0, duration.inSeconds.toDouble()),
                max: duration.inSeconds.toDouble(),
                onChanged: (value) {
                  _audioService.seek(Duration(seconds: value.toInt()));
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    _formatDuration(position),
                    style: AppTextStyles.subtitle,
                  ),
                  Text(
                    _formatDuration(duration),
                    style: AppTextStyles.subtitle,
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildControlButtons() {
    return StreamBuilder<bool>(
      stream: _audioService.shuffleModeStream,
      builder: (context, shuffleSnap) {
        final isShuffle = shuffleSnap.data ?? false;
        return StreamBuilder<PlayerRepeatMode>(
          stream: _audioService.repeatModeStream,
          builder: (context, repeatSnap) {
            final repeatMode = repeatSnap.data ?? PlayerRepeatMode.off;
            return Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  icon: Icon(
                    Icons.shuffle,
                    color: isShuffle ? AppColors.primaryGreen : AppColors.textSecondary,
                  ),
                  onPressed: () => _audioService.setShuffleMode(!isShuffle),
                ),
                IconButton(
                  icon: const Icon(Icons.skip_previous, color: AppColors.textPrimary, size: 36),
                  onPressed: _audioService.playPreviousSong,
                ),
                _buildPlayPauseButton(),
                IconButton(
                  icon: const Icon(Icons.skip_next, color: AppColors.textPrimary, size: 36),
                  onPressed: _audioService.playNextSong,
                ),
                IconButton(
                  icon: Icon(
                    repeatMode == PlayerRepeatMode.one ? Icons.repeat_one : Icons.repeat,
                    color: repeatMode == PlayerRepeatMode.off
                        ? AppColors.textSecondary
                        : AppColors.primaryGreen,
                  ),
                  onPressed: () {
                    final next = switch (repeatMode) {
                      PlayerRepeatMode.off => PlayerRepeatMode.all,
                      PlayerRepeatMode.all => PlayerRepeatMode.one,
                      PlayerRepeatMode.one => PlayerRepeatMode.off,
                    };
                    _audioService.setLoopMode(next);
                  },
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildPlayPauseButton() {
    return StreamBuilder<bool>(
      stream: _audioService.playingStream,
      builder: (context, snapshot) {
        final isPlaying = snapshot.data ?? false;
        return GestureDetector(
          onTap: _audioService.togglePlayPause,
          child: Container(
            width: 68,
            height: 68,
            decoration: const BoxDecoration(
              color: AppColors.textPrimary,
              shape: BoxShape.circle,
            ),
            child: Icon(
              isPlaying ? Icons.pause : Icons.play_arrow,
              color: Colors.black,
              size: 36,
            ),
          ),
        );
      },
    );
  }
}