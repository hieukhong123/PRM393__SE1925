import 'package:cloud_firestore/cloud_firestore.dart';

/// Đại diện cho MỘT dòng lời bài hát có gắn timestamp (tính bằng mili-giây
/// kể từ lúc bài hát bắt đầu). Dùng để đồng bộ hiển thị lyric theo tiến
/// trình phát nhạc thực tế (giống tính năng "Lyrics" của Spotify).
///
/// Cấu trúc lưu trên Firestore (field `lyrics` là 1 Array các Map):
/// [
///   { "time": 0,     "text": "..." },
///   { "time": 15000, "text": "..." },
///   ...
/// ]
class LyricLine {
  final Duration time;
  final String text;

  const LyricLine({required this.time, required this.text});

  factory LyricLine.fromMap(Map<String, dynamic> map) {
    final rawTime = map['time'];
    late final Duration parsedTime;
    if (rawTime is int) {
      parsedTime = Duration(milliseconds: rawTime);
    } else if (rawTime is double) {
      parsedTime = Duration(milliseconds: rawTime.round());
    } else {
      parsedTime = Duration.zero;
    }
    return LyricLine(
      time: parsedTime,
      text: (map['text'] as String?)?.trim() ?? '',
    );
  }

  Map<String, dynamic> toMap() => {
        'time': time.inMilliseconds,
        'text': text,
      };
}

/// Model dữ liệu cho 1 bài hát, ánh xạ trực tiếp từ collection `songs`
/// trên Cloud Firestore.
class SongModel {
  final String id;
  final String title;
  final String artist;
  final String coverUrl;
  final String songUrl;
  final Duration duration;
  final List<LyricLine> lyrics;

  /// Liên kết tới document trong collection `artists` (nullable — bài hát
  /// cũ trước khi có tính năng "Nghệ sĩ phổ biến" có thể chưa có field này).
  final String? artistId;

  /// Liên kết tới document trong collection `albums` (nullable — tương tự).
  final String? albumId;

  /// Lượt nghe/lượt phát — hiển thị ở danh sách "Phổ biến" của nghệ sĩ.
  /// Mặc định 0 nếu Firestore chưa có field này.
  final int playCount;

  const SongModel({
    required this.id,
    required this.title,
    required this.artist,
    required this.coverUrl,
    required this.songUrl,
    required this.duration,
    this.lyrics = const [],
    this.artistId,
    this.albumId,
    this.playCount = 0,
  });

  /// Parse 1 [SongModel] từ 1 [DocumentSnapshot] của Firestore.
  ///
  /// Quy ước field trên Firestore:
  /// - title      : String
  /// - artist     : String
  /// - coverUrl   : String (link ảnh bìa)
  /// - songUrl    : String (link file audio để stream qua just_audio)
  /// - duration   : number (tổng số giây của bài hát)
  /// - lyrics     : Array<Map> (xem [LyricLine])
  /// - artistId   : String, optional (liên kết collection `artists`)
  /// - albumId    : String, optional (liên kết collection `albums`)
  factory SongModel.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? <String, dynamic>{};

    final rawDuration = data['duration'];
    int durationSeconds = 0;
    if (rawDuration is int) {
      durationSeconds = rawDuration;
    } else if (rawDuration is double) {
      durationSeconds = rawDuration.round();
    }

    final rawLyrics = data['lyrics'];
    final List<LyricLine> parsedLyrics = [];
    if (rawLyrics is List) {
      for (final item in rawLyrics) {
        if (item is Map) {
          parsedLyrics.add(LyricLine.fromMap(Map<String, dynamic>.from(item)));
        }
      }
      // Đảm bảo lyric luôn được sắp xếp tăng dần theo thời gian
      // để logic auto-scroll ở UI hoạt động chính xác.
      parsedLyrics.sort((a, b) => a.time.compareTo(b.time));
    }

    final rawPlayCount = data['playCount'];
    int playCount = 0;
    if (rawPlayCount is int) {
      playCount = rawPlayCount;
    } else if (rawPlayCount is double) {
      playCount = rawPlayCount.round();
    }

    return SongModel(
      id: doc.id,
      title: (data['title'] as String?) ?? 'Không rõ tên bài hát',
      artist: (data['artist'] as String?) ?? 'Không rõ nghệ sĩ',
      coverUrl: (data['coverUrl'] as String?) ?? '',
      songUrl: (data['songUrl'] as String?) ?? '',
      duration: Duration(seconds: durationSeconds),
      lyrics: parsedLyrics,
      artistId: data['artistId'] as String?,
      albumId: data['albumId'] as String?,
      playCount: playCount,
    );
  }

  Map<String, dynamic> toMap() => {
        'title': title,
        'artist': artist,
        'coverUrl': coverUrl,
        'songUrl': songUrl,
        'duration': duration.inSeconds,
        'lyrics': lyrics.map((e) => e.toMap()).toList(),
        if (artistId != null) 'artistId': artistId,
        if (albumId != null) 'albumId': albumId,
      };

  @override
  bool operator ==(Object other) => other is SongModel && other.id == id;

  @override
  int get hashCode => id.hashCode;
}
