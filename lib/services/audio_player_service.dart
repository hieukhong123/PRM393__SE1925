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

/// Chế độ lặp lại - Đổi tên để tránh xung đột với Flutter
enum PlayerRepeatMode { off, all, one }

/// Lớp điều khiển phát nhạc trung tâm của toàn bộ app — Singleton.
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

  Stream<SongModel?> get currentSongStream => _currentSongSubject.stream;
  SongModel? get currentSong => _currentSongSubject.valueOrNull;

  Stream<bool> get playingStream => _player.playingStream;
  bool get isPlaying => _player.playing;

  // Được tạo 1 LẦN DUY NHẤT (không phải getter tạo mới mỗi lần gọi) và
  // chuyển thành broadcast stream để nhiều StreamBuilder (progress bar,
  // tab lời bài hát, mini player...) có thể cùng lắng nghe mà không bị lỗi
  // "Bad state: Stream has already been listened to".
  late final Stream<PositionData> positionDataStream = Rx.combineLatest3<
      Duration, Duration, Duration?, PositionData>(
    _player.positionStream,
    _player.bufferedPositionStream,
    _player.durationStream,
        (position, bufferedPosition, duration) => PositionData(
      position,
      bufferedPosition,
      duration ?? Duration.zero,
    ),
  ).distinct().asBroadcastStream();

  final BehaviorSubject<bool> _shuffleSubject =
  BehaviorSubject<bool>.seeded(false);
  Stream<bool> get shuffleModeStream => _shuffleSubject.stream;
  bool get isShuffleOn => _isShuffleOn;

  final BehaviorSubject<PlayerRepeatMode> _repeatSubject =
  BehaviorSubject<PlayerRepeatMode>.seeded(PlayerRepeatMode.off);
  Stream<PlayerRepeatMode> get repeatModeStream => _repeatSubject.stream;
  PlayerRepeatMode get repeatMode => _repeatSubject.value;

  Stream<ProcessingState> get processingStateStream =>
      _player.processingStateStream;

  // ------------------------------ KHỞI TẠO ------------------------------

  void _bindProcessingState() {
    _player.processingStateStream.listen((state) {
      if (state == ProcessingState.completed) {
        if (_repeatSubject.value != PlayerRepeatMode.one) {
          playNextSong();
        }
      }
    });
  }

  // --------------------------- QUẢN LÝ HÀNG ĐỢI ---------------------------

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
    try {
      await _player.setUrl(song.songUrl);
      await _player.play();
    } catch (_) {}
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

  Future<void> seek(Duration position) => _player.seek(position);

  Future<void> playNextSong() async {
    if (_queue.isEmpty) return;

    if (_isShuffleOn) {
      final pos = _shuffleOrder.indexOf(_currentIndex);
      final nextPos = pos + 1;
      if (nextPos >= _shuffleOrder.length) {
        if (_repeatSubject.value != PlayerRepeatMode.all) return;
        _resetShuffleOrder();
        _currentIndex = _shuffleOrder.first;
      } else {
        _currentIndex = _shuffleOrder[nextPos];
      }
    } else {
      if (_currentIndex + 1 >= _queue.length) {
        if (_repeatSubject.value != PlayerRepeatMode.all) return;
        _currentIndex = 0;
      } else {
        _currentIndex++;
      }
    }
    await _playAtCurrentIndex();
  }

  Future<void> playPreviousSong() async {
    if (_queue.isEmpty) return;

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

  void setShuffleMode(bool enabled) {
    _isShuffleOn = enabled;
    _resetShuffleOrder();
    _shuffleSubject.add(enabled);
  }

  void setLoopMode(PlayerRepeatMode mode) {
    _repeatSubject.add(mode);
    _player.setLoopMode(mode == PlayerRepeatMode.one ? LoopMode.one : LoopMode.off);
  }

  Future<void> dispose() async {
    await _player.dispose();
    await _currentSongSubject.close();
    await _shuffleSubject.close();
    await _repeatSubject.close();
  }
}