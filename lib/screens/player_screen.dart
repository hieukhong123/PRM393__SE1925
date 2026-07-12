import 'dart:async';
import 'dart:ui';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:marquee/marquee.dart';
import 'package:palette_generator/palette_generator.dart';

import '../models/song_model.dart';
import '../services/audio_player_service.dart';
import '../utils/app_theme.dart';
import '../widgets/lyrics_view.dart';

/// Màn hình phát nhạc chi tiết (Now Playing / Music Player Screen).
///
/// Đây thuần tuý là tầng UI — mọi trạng thái phát nhạc đều lấy từ
/// [AudioPlayerService.instance] thông qua Stream, không tự quản lý logic
/// phát nhạc bên trong widget (đúng nguyên tắc tách biệt Clean Architecture).
class PlayerScreen extends StatefulWidget {
  const PlayerScreen({super.key});

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  final AudioPlayerService _audioService = AudioPlayerService.instance;

  // Thay cho TabController/TabBarView: TabBarView kết hợp SliverFillViewport
  // là nguyên nhân trực tiếp gây crash "Tried to build dirty widget in the
  // wrong build scope" khi StreamBuilder<PositionData> rebuild liên tục mỗi
  // khi nhạc đang phát (mỗi ~200ms). Dùng 1 biến int + IndexedStack đơn giản,
  // không có AnimationController/PageView nào chạy ngầm -> không còn xung
  // đột layout với các StreamBuilder rebuild tần suất cao nữa.
  int _selectedTabIndex = 0;

  // Cache màu gradient theo từng coverUrl để tránh phải phân tích lại ảnh
  // mỗi lần build lại widget (ví dụ khi Slider cập nhật vị trí).
  final Map<String, List<Color>> _gradientCache = {};
  List<Color> _currentGradient = const [
    AppColors.background,
    AppColors.background,
  ];

  bool _isFavorite = false;
  StreamSubscription<String>? _errorSubscription;

  @override
  void initState() {
    super.initState();
    _extractGradientIfNeeded(_audioService.currentSong);

    // Lắng nghe lỗi phát nhạc thật (URL sai, mất mạng, định dạng không hỗ
    // trợ...) để hiện SnackBar cho người dùng biết lý do vì sao im lặng,
    // thay vì trước đây lỗi bị nuốt hoàn toàn không ai biết.
    _errorSubscription = _audioService.playbackErrorStream.listen((message) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message), backgroundColor: AppColors.error),
      );
    });
  }

  @override
  void dispose() {
    _errorSubscription?.cancel();
    super.dispose();
  }

  /// Dùng palette_generator để lấy màu chủ đạo từ ảnh bìa album, tạo hiệu
  /// ứng nền gradient đổi màu theo bài hát giống Spotify.
  /// Kiểm tra + lên lịch tính gradient cho bài hát hiện tại.
  /// QUAN TRỌNG: hàm này KHÔNG được setState() đồng bộ (không await trước
  /// khi setState) vì nó được gọi trực tiếp bên trong build() — setState()
  /// đồng bộ trong lúc đang build sẽ làm crash toàn bộ cây widget với lỗi
  /// "Tried to build dirty widget in the wrong build scope".
  void _extractGradientIfNeeded(SongModel? song) {
    if (song == null || song.coverUrl.isEmpty) return;

    final cached = _gradientCache[song.coverUrl];
    if (cached != null) {
      if (_currentGradient != cached) {
        // Dời việc setState() sang SAU khi frame hiện tại build xong.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) setState(() => _currentGradient = cached);
        });
      }
      return;
    }
    // Chưa có cache -> tính bất đồng bộ, không await ở đây (fire-and-forget).
    _computeGradient(song);
  }

  Future<void> _computeGradient(SongModel song) async {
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
      // await ở trên đã đưa đoạn code này ra khỏi build() gốc rồi nên
      // setState() ở đây luôn an toàn (không còn nằm trong build scope cũ).
      if (mounted) setState(() => _currentGradient = gradient);
    } catch (_) {
      // Nếu không tải/phân tích được ảnh, giữ nguyên nền tối mặc định.
    }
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
        _extractGradientIfNeeded(song);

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
                  _buildTabSelector(),
                  Expanded(
                    child: IndexedStack(
                      index: _selectedTabIndex,
                      sizing: StackFit.expand,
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

  Widget _buildTopBar(BuildContext context, SongModel song) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.keyboard_arrow_down, color: AppColors.textPrimary, size: 32),
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          const Expanded(
            child: Column(
              children: [
                Text('ĐANG PHÁT TỪ PLAYLIST', style: AppTextStyles.subtitle, textAlign: TextAlign.center),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.more_vert, color: AppColors.textPrimary),
            onPressed: () {},
          ),
        ],
      ),
    );
  }

  Widget _buildTabSelector() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          _buildTabButton('Đang phát', 0),
          const SizedBox(width: 24),
          _buildTabButton('Lời bài hát', 1),
        ],
      ),
    );
  }

  Widget _buildTabButton(String label, int index) {
    final isSelected = _selectedTabIndex == index;
    return GestureDetector(
      onTap: () => setState(() => _selectedTabIndex = index),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Text(
              label,
              style: TextStyle(
                color: isSelected ? AppColors.textPrimary : AppColors.textSecondary,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                fontSize: 15,
              ),
            ),
            const SizedBox(height: 6),
            Container(
              height: 3,
              width: 28,
              decoration: BoxDecoration(
                color: isSelected ? AppColors.primaryGreen : Colors.transparent,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNowPlayingTab(BuildContext context, SongModel song) {
    final screenWidth = MediaQuery.of(context).size.width;
    final coverSize = screenWidth - 64;

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        children: [
          const SizedBox(height: 16),
          // ---- Ảnh bìa album, bo góc lớn ----
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: CachedNetworkImage(
              imageUrl: song.coverUrl,
              width: coverSize,
              height: coverSize,
              fit: BoxFit.cover,
              placeholder: (context, url) => Container(
                width: coverSize,
                height: coverSize,
                color: AppColors.surface,
              ),
              errorWidget: (context, url, error) => Container(
                width: coverSize,
                height: coverSize,
                color: AppColors.surface,
                child: const Icon(Icons.music_note, color: AppColors.textSecondary, size: 64),
              ),
            ),
          ),
          const SizedBox(height: 32),
          _buildTitleRow(song),
          const SizedBox(height: 24),
          _buildProgressSection(),
          const SizedBox(height: 8),
          _buildControlButtons(),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _buildTitleRow(SongModel song) {
    // Ước lượng tràn chữ bằng số ký tự thay vì đo bằng TextPainter/LayoutBuilder
    // ngay trong build() — cách đo cũ tuy vẫn "đúng" về mặt kỹ thuật nhưng dễ
    // gây xung đột layout khi kết hợp với TabBarView + StreamBuilder liên tục
    // rebuild (đây là 1 trong các nguyên nhân gây crash "wrong build scope").
    final bool isLikelyOverflowing = song.title.length > 22;

    return Row(
      children: [
        Expanded(
          child: SizedBox(
            height: 28,
            // Tiêu đề chạy chữ (marquee) nếu quá dài, đứng yên nếu vừa khung.
            child: isLikelyOverflowing
                ? Marquee(
                    key: ValueKey(song.id),
                    text: song.title,
                    style: AppTextStyles.heading.copyWith(fontSize: 22),
                    scrollAxis: Axis.horizontal,
                    blankSpace: 40,
                    velocity: 30,
                    pauseAfterRound: const Duration(seconds: 1),
                    startPadding: 0,
                  )
                : Text(
                    song.title,
                    style: AppTextStyles.heading.copyWith(fontSize: 22),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
          ),
        ),
        IconButton(
          icon: Icon(
            _isFavorite ? Icons.favorite : Icons.favorite_border,
            color: _isFavorite ? AppColors.primaryGreen : AppColors.textSecondary,
          ),
          onPressed: () => setState(() => _isFavorite = !_isFavorite),
        ),
      ],
    );
  }

  Widget _buildProgressSection() {
    return StreamBuilder<PositionData>(
      stream: _audioService.positionDataStream,
      builder: (context, snapshot) {
        final positionData = snapshot.data;
        final position = positionData?.position ?? Duration.zero;
        final buffered = positionData?.bufferedPosition ?? Duration.zero;
        final total = positionData?.duration ?? Duration.zero;

        final maxMs = total.inMilliseconds > 0 ? total.inMilliseconds.toDouble() : 1.0;
        final positionMs = position.inMilliseconds.clamp(0, maxMs.toInt()).toDouble();
        final bufferedMs = buffered.inMilliseconds.clamp(0, maxMs.toInt()).toDouble();

        return Column(
          children: [
            Stack(
              alignment: Alignment.centerLeft,
              children: [
                // Thanh buffer mờ, hiển thị phía dưới thanh Slider chính
                // để người dùng thấy được đoạn đã tải trước.
                SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    trackHeight: 3,
                    thumbShape: SliderComponentShape.noThumb,
                    overlayShape: SliderComponentShape.noOverlay,
                    activeTrackColor: AppColors.textSecondary.withValues(alpha: 0.5),
                    inactiveTrackColor: AppColors.textSecondary.withValues(alpha: 0.2),
                  ),
                  child: Slider(
                    value: bufferedMs,
                    max: maxMs,
                    onChanged: null,
                  ),
                ),
                SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    trackHeight: 3,
                    thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                    overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
                    activeTrackColor: AppColors.textPrimary,
                    inactiveTrackColor: Colors.transparent,
                    thumbColor: AppColors.textPrimary,
                  ),
                  child: Slider(
                    value: positionMs,
                    max: maxMs,
                    onChanged: (value) {
                      // Cập nhật UI ngay lập tức khi kéo, chưa seek thật.
                      setState(() {});
                    },
                    onChangeEnd: (value) {
                      _audioService.seek(Duration(milliseconds: value.round()));
                    },
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(_formatDuration(position), style: AppTextStyles.subtitle),
                  Text(
                    '-${_formatDuration(total - position)}',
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
        return StreamBuilder<PlaybackRepeatMode>(
          stream: _audioService.repeatModeStream,
          builder: (context, repeatSnap) {
            final repeatMode = repeatSnap.data ?? PlaybackRepeatMode.off;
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
                    repeatMode == PlaybackRepeatMode.one ? Icons.repeat_one : Icons.repeat,
                    color: repeatMode == PlaybackRepeatMode.off
                        ? AppColors.textSecondary
                        : AppColors.primaryGreen,
                  ),
                  onPressed: () {
                    // Bấm xoay vòng: off -> all -> one -> off
                    final next = switch (repeatMode) {
                      PlaybackRepeatMode.off => PlaybackRepeatMode.all,
                      PlaybackRepeatMode.all => PlaybackRepeatMode.one,
                      PlaybackRepeatMode.one => PlaybackRepeatMode.off,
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
