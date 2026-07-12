import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:rxdart/rxdart.dart';

import '../models/song_model.dart';

/// Gộp 3 giá trị thời gian (đã phát / đã buffer / tổng thời lượng) thành
/// 1 object duy nhất để UI (Slider) chỉ cần lắng nghe 1 Stream.
class PositionData {
  final Duration position;
  final Duration bufferedPosition;
  final Duration duration;

  const PositionData(this.position, this.bufferedPosition, this.duration);
}

/// Chế độ lặp lại, tách riêng khỏi enum LoopMode của just_audio để tầng UI
/// không bị phụ thuộc trực tiếp vào package bên thứ 3 (đúng tinh thần
/// Clean Architecture: UI chỉ biết tới model/enum của tầng domain).
enum PlaybackRepeatMode { off, all, one }

/// Lớp điều khiển phát nhạc trung tâm của toàn bộ app — Singleton.
///
/// Đây là tầng "Logic điều khiển nhạc" (Domain/Service layer), hoàn toàn
/// tách biệt khỏi tầng UI. Màn hình nào cũng có thể lắng nghe cùng 1
/// instance duy nhất thông qua [AudioPlayerService.instance], đảm bảo
/// mini-player, màn hình Home, màn hình Player... luôn đồng bộ trạng thái.
class AudioPlayerService {
  AudioPlayerService._internal() {
    _bindProcessingState();
  }

  static final AudioPlayerService instance = AudioPlayerService._internal();

  final AudioPlayer _player = AudioPlayer();

  // Hàng đợi phát nhạc hiện tại + trạng thái shuffle/repeat.
  final List<SongModel> _queue = [];
  List<int> _shuffleOrder = [];
  int _currentIndex = -1;
  bool _isShuffleOn = false;

  // ----------------------- STREAMS CHO UI LẮNG NGHE -----------------------

  final BehaviorSubject<SongModel?> _currentSongSubject =
      BehaviorSubject<SongModel?>.seeded(null);

  /// Stream báo lỗi khi phát nhạc thất bại (URL sai, mất mạng, định dạng
  /// không hỗ trợ...) — để UI (SnackBar) hiện lỗi thật cho người dùng thấy,
  /// thay vì trước đây lỗi bị "nuốt" im lặng khiến app trông như bị đứng
  /// hình (hiện ảnh bìa/lyrics nhưng không có tiếng, không rõ lý do).
  final StreamController<String> _errorController = StreamController<String>.broadcast();
  Stream<String> get playbackErrorStream => _errorController.stream;

  /// Bài hát đang phát hiện tại (null nếu chưa phát gì).
  Stream<SongModel?> get currentSongStream => _currentSongSubject.stream;
  SongModel? get currentSong => _currentSongSubject.valueOrNull;

  /// Trạng thái đang phát (true) / tạm dừng (false).
  Stream<bool> get playingStream => _player.playingStream;
  bool get isPlaying => _player.playing;

  /// Stream tổng hợp vị trí phát / vị trí buffer / tổng thời lượng —
  /// dùng trực tiếp cho Slider tiến trình ở Player Screen.
  Stream<PositionData> get positionDataStream => Rx.combineLatest3<Duration,
          Duration, Duration?, PositionData>(
        _player.positionStream,
        _player.bufferedPositionStream,
        _player.durationStream,
        (position, bufferedPosition, duration) => PositionData(
          position,
          bufferedPosition,
          duration ?? Duration.zero,
        ),
      ).distinct();

  final BehaviorSubject<bool> _shuffleSubject =
      BehaviorSubject<bool>.seeded(false);
  Stream<bool> get shuffleModeStream => _shuffleSubject.stream;
  bool get isShuffleOn => _isShuffleOn;

  final BehaviorSubject<PlaybackRepeatMode> _repeatSubject =
      BehaviorSubject<PlaybackRepeatMode>.seeded(PlaybackRepeatMode.off);
  Stream<PlaybackRepeatMode> get repeatModeStream => _repeatSubject.stream;
  PlaybackRepeatMode get repeatMode => _repeatSubject.value;

  /// Trạng thái xử lý gốc của just_audio (loading/buffering/ready/completed...)
  /// hữu ích để UI hiện loading indicator khi đang buffer.
  Stream<ProcessingState> get processingStateStream =>
      _player.processingStateStream;

  // ------------------------------ KHỞI TẠO ------------------------------

  void _bindProcessingState() {
    _player.processingStateStream.listen((state) {
      if (state == ProcessingState.completed) {
        // Nếu đang ở chế độ lặp 1 bài, just_audio tự lặp lại (đã setLoopMode)
        // nên chỉ cần tự next khi KHÔNG lặp 1 bài.
        if (_repeatSubject.value != PlaybackRepeatMode.one) {
          playNextSong();
        }
      }
    });
  }

  // --------------------------- QUẢN LÝ HÀNG ĐỢI ---------------------------

  /// Nạp danh sách bài hát (album, playlist, hàng đợi gợi ý...) và bắt đầu
  /// phát từ vị trí [initialIndex].
  Future<void> loadQueue(List<SongModel> songs, {int initialIndex = 0}) async {
    if (songs.isEmpty) return;
    _queue
      ..clear()
      ..addAll(songs);
    _resetShuffleOrder();
    _currentIndex = initialIndex.clamp(0, _queue.length - 1);
    await _playAtCurrentIndex();
  }

  void _resetShuffleOrder() {
    _shuffleOrder = List<int>.generate(_queue.length, (i) => i);
    if (_isShuffleOn) _shuffleOrder.shuffle();
  }

  Future<void> _playAtCurrentIndex() async {
    if (_currentIndex < 0 || _currentIndex >= _queue.length) return;
    final song = _queue[_currentIndex];
    _currentSongSubject.add(song);

    if (song.songUrl.isEmpty) {
      const message = 'Bài hát này chưa có đường dẫn audio (songUrl trống trên Firestore).';
      debugPrint('[AudioPlayerService] $message — songId=${song.id}');
      _errorController.add(message);
      return;
    }

    try {
      // just_audio_background BẮT BUỘC mỗi AudioSource phải có tag MediaItem
      // (dùng để hiện thông báo media control ngoài màn hình khoá / thanh
      // thông báo) — gọi setUrl() thẳng như trước đây sẽ luôn bị assertion
      // chặn lại và ném lỗi ngay khi phát ("should always set a MediaItem
      // tag on every AudioSource").
      await _player.setAudioSource(
        AudioSource.uri(
          Uri.parse(song.songUrl),
          tag: MediaItem(
            id: song.id,
            title: song.title,
            artist: song.artist,
            artUri: song.coverUrl.isNotEmpty ? Uri.tryParse(song.coverUrl) : null,
            duration: song.duration,
          ),
        ),
      );
      await _player.play();
    } catch (e, stackTrace) {
      // QUAN TRỌNG: không được nuốt lỗi im lặng ở đây nữa — trước đây catch
      // rỗng khiến app "phát" thành công về mặt UI (đổi ảnh bìa/lyrics) dù
      // audio thực tế phát lỗi, khiến không ai biết lý do vì sao im lặng.
      debugPrint('[AudioPlayerService] Lỗi khi phát "${song.title}" (${song.songUrl}): $e');
      debugPrint('$stackTrace');
      _errorController.add('Không thể phát "${song.title}": $e');
    }
  }

  // ------------------------------ ĐIỀU KHIỂN ------------------------------

  Future<void> play() => _player.play();

  Future<void> pause() => _player.pause();

  Future<void> togglePlayPause() async {
    if (_player.playing) {
      await pause();
    } else {
      await play();
    }
  }

  /// Tua bài hát tới vị trí [position] (dùng khi người dùng kéo Slider).
  Future<void> seek(Duration position) => _player.seek(position);

  Future<void> playNextSong() async {
    if (_queue.isEmpty) return;

    if (_isShuffleOn) {
      final pos = _shuffleOrder.indexOf(_currentIndex);
      final nextPos = pos + 1;
      if (nextPos >= _shuffleOrder.length) {
        if (_repeatSubject.value != PlaybackRepeatMode.all) return;
        _resetShuffleOrder();
        _currentIndex = _shuffleOrder.first;
      } else {
        _currentIndex = _shuffleOrder[nextPos];
      }
    } else {
      if (_currentIndex + 1 >= _queue.length) {
        if (_repeatSubject.value != PlaybackRepeatMode.all) return;
        _currentIndex = 0;
      } else {
        _currentIndex++;
      }
    }
    await _playAtCurrentIndex();
  }

  Future<void> playPreviousSong() async {
    if (_queue.isEmpty) return;

    // Giống hành vi thật của Spotify: nếu bài đã phát quá 3 giây,
    // bấm "Previous" sẽ tua về đầu bài hiện tại thay vì lùi bài.
    if (_player.position > const Duration(seconds: 3)) {
      await seek(Duration.zero);
      return;
    }

    if (_isShuffleOn) {
      final pos = _shuffleOrder.indexOf(_currentIndex);
      final prevPos = (pos - 1 + _shuffleOrder.length) % _shuffleOrder.length;
      _currentIndex = _shuffleOrder[prevPos];
    } else {
      _currentIndex = (_currentIndex - 1 + _queue.length) % _queue.length;
    }
    await _playAtCurrentIndex();
  }

  /// Bật/tắt phát ngẫu nhiên.
  void setShuffleMode(bool enabled) {
    _isShuffleOn = enabled;
    _resetShuffleOrder();
    _shuffleSubject.add(enabled);
  }

  /// Đổi chế độ lặp: off / lặp toàn bộ hàng đợi / lặp lại đúng 1 bài.
  void setLoopMode(PlaybackRepeatMode mode) {
    _repeatSubject.add(mode);
    // just_audio chỉ cần biết "one" để tự lặp ngay tại native player,
    // các chế độ còn lại được service tự xử lý qua logic playNextSong().
    _player.setLoopMode(mode == PlaybackRepeatMode.one ? LoopMode.one : LoopMode.off);
  }

  Future<void> dispose() async {
    await _player.dispose();
    await _currentSongSubject.close();
    await _shuffleSubject.close();
    await _repeatSubject.close();
    await _errorController.close();
  }
}
