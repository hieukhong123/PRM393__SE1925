import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/album_model.dart';
import '../models/song_model.dart';

/// Tầng dữ liệu (Data/Service layer) riêng cho Trang chủ — tách biệt hoàn
/// toàn khỏi UI. HomeScreen chỉ lắng nghe các Stream do service này cung cấp.
class HomeService {
  HomeService._internal();
  static final HomeService instance = HomeService._internal();

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  /// "Nội dung bạn hay nghe gần đây" — danh sách bài hát user đã phát gần
  /// nhất, lưu ở subcollection `users/{uid}/recently_played` (denormalized
  /// sẵn đầy đủ field của SongModel để không phải query thêm lần 2).
  Stream<List<SongModel>> recentlyPlayedStream(String uid, {int limit = 10}) {
    return _db
        .collection('users')
        .doc(uid)
        .collection('recently_played')
        .orderBy('playedAt', descending: true)
        .limit(limit)
        .snapshots()
        .map((snap) => snap.docs.map(SongModel.fromFirestore).toList());
  }

  /// "Album và đĩa đơn nổi tiếng" — lấy từ collection gốc `albums`.
  Stream<List<AlbumModel>> featuredAlbumsStream({int limit = 10}) {
    return _db
        .collection('albums')
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots()
        .map((snap) => snap.docs.map(AlbumModel.fromFirestore).toList());
  }

  /// Toàn bộ bài hát trong collection `songs` — dùng cho section
  /// "Tất cả bài hát" ở Trang chủ khi chọn filter "Tất cả" / "Nhạc".
  Stream<List<SongModel>> allSongsStream({int limit = 50}) {
    return _db
        .collection('songs')
        .orderBy('title')
        .limit(limit)
        .snapshots()
        .map((snap) => snap.docs.map(SongModel.fromFirestore).toList());
  }

  /// Tìm bài hát theo tên bài HOẶC tên nghệ sĩ cho Search Screen.
  ///
  /// LƯU Ý KỸ THUẬT: Firestore không hỗ trợ full-text search / "contains"
  /// ở tầng query (chỉ hỗ trợ prefix match "bắt đầu bằng", phân biệt hoa
  /// thường tuyệt đối) — cách cũ dùng startAt/endAt trên `title` vì vậy
  /// thường không ra kết quả nếu: gõ không đúng hoa/thường như dữ liệu gốc,
  /// gõ từ ở giữa câu thay vì đầu câu, dữ liệu có khoảng trắng thừa ở đầu
  /// (ví dụ title lưu là " Exit Sign" thay vì "Exit Sign"), hoặc muốn tìm
  /// theo tên nghệ sĩ (`artist`) thay vì tên bài (`title`).
  ///
  /// Cách làm ở đây: tải danh sách bài hát về rồi lọc ở phía client bằng
  /// `contains()` không phân biệt hoa/thường, khớp trên CẢ `title` lẫn
  /// `artist`, có `trim()` để bỏ khoảng trắng thừa. Đơn giản, ra kết quả
  /// đúng như người dùng mong đợi ở quy mô vài trăm bài hát. Nếu thư viện
  /// nhạc phát triển lên tới hàng chục nghìn bài, nên chuyển sang dịch vụ
  /// tìm kiếm chuyên dụng như Algolia hoặc Typesense để tránh tải hết dữ
  /// liệu về mỗi lần tìm kiếm.
  Future<List<SongModel>> searchSongs(String query, {int candidatePoolSize = 300}) async {
    final keyword = query.trim().toLowerCase();
    if (keyword.isEmpty) return [];

    final snapshot = await _db.collection('songs').limit(candidatePoolSize).get();
    final allSongs = snapshot.docs.map(SongModel.fromFirestore).toList();

    return allSongs.where((song) {
      final title = song.title.trim().toLowerCase();
      final artist = song.artist.trim().toLowerCase();
      return title.contains(keyword) || artist.contains(keyword);
    }).toList();
  }

  /// Danh sách bài hát thuộc về 1 album, dùng ở AlbumDetailScreen.
  Stream<List<SongModel>> songsByAlbumStream(String albumId, {int limit = 50}) {
    return _db
        .collection('songs')
        .where('albumId', isEqualTo: albumId)
        .limit(limit)
        .snapshots()
        .map((snap) => snap.docs.map(SongModel.fromFirestore).toList());
  }

  /// Ghi lại lịch sử nghe nhạc mỗi khi user bấm phát 1 bài — để lần sau
  /// section "Nội dung bạn hay nghe gần đây" và "Gần đây" luôn cập nhật.
  Future<void> markSongAsPlayed(String uid, SongModel song) {
    return _db
        .collection('users')
        .doc(uid)
        .collection('recently_played')
        .doc(song.id)
        .set({
      ...song.toMap(),
      'playedAt': FieldValue.serverTimestamp(),
    });
  }
}
