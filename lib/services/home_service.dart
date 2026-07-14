import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/album_model.dart';
import '../models/content_item.dart';
import '../models/song_model.dart';

/// Tầng dữ liệu (Data/Service layer) riêng cho Trang chủ — tách biệt hoàn
/// toàn khỏi UI. HomeScreen chỉ lắng nghe các Stream do service này cung cấp.
class HomeService {
  HomeService._internal();
  static final HomeService instance = HomeService._internal();

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  bool _isApprovedDoc(Map<String, dynamic>? data) {
    return ContentStatusX.isPubliclyVisible(data?['status'] as String?);
  }

  List<SongModel> _approvedSongs(
    QuerySnapshot<Map<String, dynamic>> snap,
  ) {
    return snap.docs
        .where((d) => _isApprovedDoc(d.data()))
        .map(SongModel.fromFirestore)
        .toList();
  }

  List<AlbumModel> _approvedAlbums(
    QuerySnapshot<Map<String, dynamic>> snap,
  ) {
    return snap.docs
        .where((d) => _isApprovedDoc(d.data()))
        .map(AlbumModel.fromFirestore)
        .toList();
  }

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

  /// "Album và đĩa đơn nổi tiếng" — lấy từ collection gốc `albums`
  /// (chỉ status approved / legacy không có status).
  Stream<List<AlbumModel>> featuredAlbumsStream({int limit = 10}) {
    return _db
        .collection('albums')
        .orderBy('createdAt', descending: true)
        .limit(limit * 3)
        .snapshots()
        .map((snap) => _approvedAlbums(snap).take(limit).toList());
  }

  /// Toàn bộ bài hát approved trong collection `songs`.
  Stream<List<SongModel>> allSongsStream({int limit = 50}) {
    return _db
        .collection('songs')
        .orderBy('title')
        .limit(limit * 2)
        .snapshots()
        .map((snap) => _approvedSongs(snap).take(limit).toList());
  }

  /// Tìm bài hát theo tên bài HOẶC tên nghệ sĩ cho Search Screen.
  ///
  /// LƯU Ý KỸ THUẬT: Firestore không hỗ trợ full-text search / "contains"
  /// ở tầng query — tải candidate pool rồi lọc client-side.
  Future<List<SongModel>> searchSongs(String query, {int candidatePoolSize = 300}) async {
    final keyword = query.trim().toLowerCase();
    if (keyword.isEmpty) return [];

    final snapshot = await _db.collection('songs').limit(candidatePoolSize).get();
    final allSongs = _approvedSongs(snapshot);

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
        .limit(limit * 2)
        .snapshots()
        .map((snap) => _approvedSongs(snap).take(limit).toList());
  }

  /// Editorial playlists bật Home banner (UC-13c).
  Stream<List<EditorialPlaylist>> homeBannerEditorialsStream({int limit = 5}) {
    return _db
        .collection('editorials')
        .snapshots()
        .map((snap) {
      final list = snap.docs
          .map(EditorialPlaylist.fromFirestore)
          .where((e) => e.publicOnHomeBanner)
          .toList()
        ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
      return list.take(limit).toList();
    });
  }

  /// Load full SongModel list for editorial tracks (play queue).
  Future<List<SongModel>> songsByIds(List<String> ids) async {
    if (ids.isEmpty) return const [];
    final songs = <SongModel>[];
    for (final id in ids) {
      final doc = await _db.collection('songs').doc(id).get();
      if (!doc.exists) continue;
      if (!_isApprovedDoc(doc.data())) continue;
      songs.add(SongModel.fromFirestore(doc));
    }
    return songs;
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
