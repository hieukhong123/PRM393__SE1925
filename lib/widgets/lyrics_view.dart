import 'package:flutter/material.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';

import '../models/song_model.dart';
import '../utils/app_theme.dart';

/// Khu vực hiển thị Lyrics (lời bài hát), tự động cuộn (auto-scroll) và
/// highlight dòng đang được hát dựa theo [currentPosition] thực tế của
/// bài nhạc. Cho phép người dùng tap vào 1 dòng để tua (seek) tới đó.
class LyricsView extends StatefulWidget {
  const LyricsView({
    super.key,
    required this.lyrics,
    required this.currentPosition,
    required this.onLineTap,
  });

  final List<LyricLine> lyrics;
  final Duration currentPosition;
  final ValueChanged<Duration> onLineTap;

  @override
  State<LyricsView> createState() => _LyricsViewState();
}

class _LyricsViewState extends State<LyricsView> {
  final ItemScrollController _scrollController = ItemScrollController();
  int _lastActiveIndex = -1;

  /// Tìm dòng lyric cuối cùng có timestamp <= vị trí đang phát.
  int _activeIndexFor(Duration position) {
    if (widget.lyrics.isEmpty) return -1;
    int active = 0;
    for (int i = 0; i < widget.lyrics.length; i++) {
      if (widget.lyrics[i].time <= position) {
        active = i;
      } else {
        break;
      }
    }
    return active;
  }

  void _maybeAutoScroll(int activeIndex) {
    if (activeIndex == _lastActiveIndex) return;
    _lastActiveIndex = activeIndex;
    if (activeIndex < 0 || !_scrollController.isAttached) return;
    // alignment 0.35 giữ dòng active nằm hơi phía trên chính giữa màn hình,
    // đúng cảm giác "đang cuộn theo" giống Spotify.
    _scrollController.scrollTo(
      index: activeIndex,
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeOutCubic,
      alignment: 0.35,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.lyrics.isEmpty) {
      return const Center(
        child: Text(
          'Bài hát này chưa có lời',
          style: AppTextStyles.subtitle,
        ),
      );
    }

    final activeIndex = _activeIndexFor(widget.currentPosition);
    // Lên lịch auto-scroll sau khi frame hiện tại build xong.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _maybeAutoScroll(activeIndex);
    });

    return ScrollablePositionedList.builder(
      itemScrollController: _scrollController,
      padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 24),
      itemCount: widget.lyrics.length,
      itemBuilder: (context, index) {
        final line = widget.lyrics[index];
        final isActive = index == activeIndex;
        return GestureDetector(
          onTap: () => widget.onLineTap(line.time),
          child: AnimatedDefaultTextStyle(
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOut,
            style: TextStyle(
              color: isActive ? AppColors.textPrimary : AppColors.textSecondary,
              fontSize: isActive ? 22 : 18,
              fontWeight: isActive ? FontWeight.w800 : FontWeight.w500,
              height: 1.6,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(line.text),
            ),
          ),
        );
      },
    );
  }
}
