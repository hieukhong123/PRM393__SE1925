import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/album_model.dart';
import '../models/artist_model.dart';
import '../models/playlist_model.dart';
import '../models/song_model.dart';

/// Tầng dữ liệu riêng cho tab "Thư viện" và luồng "Tạo danh sách phát" —
/// tách biệt khỏi [HomeService]/[ArtistService] vì đây là domain quản lý
/// nội dung cá nhân của người dùng (playlist tự tạo, theo dõi, đã lưu).
class LibraryService {
  LibraryService._internal();
  static final LibraryService instance = LibraryService._internal();

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  // ------------------------------ PLAYLIST ------------------------------

  Stream<List<PlaylistModel>> userPlaylistsStream(String uid) {
    return _db
        .collection('users')
        .doc(uid)
        .collection('playlists')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map(PlaylistModel.fromFirestore).toList());
  }

  /// Tạo playlist mới, trả về [PlaylistModel] vừa tạo để điều hướng thẳng
  /// sang PlaylistDetailScreen mà không cần chờ Stream cập nhật.
  Future<PlaylistModel> createPlaylist(String uid, String title, {required String ownerName}) async {
    final docRef = _db.collection('users').doc(uid).collection('playlists').doc();
    final now = DateTime.now();
    final resolvedTitle = title.trim().isEmpty ? 'Danh sách phát mới' : title.trim();
    await docRef.set({
      'title': resolvedTitle,
      'coverUrl': '',
      'ownerName': ownerName,
      'createdAt': FieldValue.serverTimestamp(),
      'songCount': 0,
    });
    return PlaylistModel(
      id: docRef.id,
      title: resolvedTitle,
      coverUrl: '',
      ownerName: ownerName,
      songCount: 0,
      createdAt: now,
    );
  }

  Future<void> renamePlaylist(String uid, String playlistId, String newTitle) {
    return _db
        .collection('users')
        .doc(uid)
        .collection('playlists')
        .doc(playlistId)
        .update({'title': newTitle.trim()});
  }

  Future<void> deletePlaylist(String uid, String playlistId) {
    return _db.collection('users').doc(uid).collection('playlists').doc(playlistId).delete();
  }

  /// Danh sách bài hát bên trong 1 playlist — lưu ở subcollection con,
  /// denormalized đầy đủ field của SongModel (giống cách làm với
  /// `recently_played`) để phát nhạc ngay không cần query thêm lần 2.
  Stream<List<SongModel>> playlistSongsStream(String uid, String playlistId) {
    return _db
        .collection('users')
        .doc(uid)
        .collection('playlists')
        .doc(playlistId)
        .collection('songs')
        .orderBy('addedAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map(SongModel.fromFirestore).toList());
  }

  Future<void> addSongToPlaylist(String uid, String playlistId, SongModel song) async {
    final playlistRef = _db.collection('users').doc(uid).collection('playlists').doc(playlistId);
    final songRef = playlistRef.collection('songs').doc(song.id);

    final existing = await songRef.get();
    if (existing.exists) return; // đã có sẵn trong playlist rồi, không thêm trùng

    await songRef.set({
      ...song.toMap(),
      'addedAt': FieldValue.serverTimestamp(),
    });
    await playlistRef.update({'songCount': FieldValue.increment(1)});

    // Playlist chưa có ảnh bìa riêng -> tự dùng ảnh bìa bài hát đầu tiên
    // được thêm vào làm ảnh đại diện, giống hành vi mặc định của Spotify.
    final playlistSnap = await playlistRef.get();
    final currentCover = (playlistSnap.data()?['coverUrl'] as String?) ?? '';
    if (currentCover.isEmpty && song.coverUrl.isNotEmpty) {
      await playlistRef.update({'coverUrl': song.coverUrl});
    }
  }

  Future<void> removeSongFromPlaylist(String uid, String playlistId, String songId) async {
    final playlistRef = _db.collection('users').doc(uid).collection('playlists').doc(playlistId);
    await playlistRef.collection('songs').doc(songId).delete();
    await playlistRef.update({'songCount': FieldValue.increment(-1)});
  }

  // ------------------------------ SAVED ALBUM ------------------------------

  /// Lưu album vào Thư viện — denormalized đầy đủ field của AlbumModel vào
  /// chính document này, để [AlbumModel.fromFirestore] đọc lại được luôn
  /// mà không cần query thêm collection `albums`.
  Future<void> saveAlbum(String uid, AlbumModel album) {
    return _db.collection('users').doc(uid).collection('saved_albums').doc(album.id).set({
      'title': album.title,
      'artist': album.artist,
      'artistId': album.artistId,
      'artistAvatarUrl': album.artistAvatarUrl,
      'coverUrl': album.coverUrl,
      'type': album.type,
      if (album.releaseDate != null) 'releaseDate': Timestamp.fromDate(album.releaseDate!),
      'savedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> unsaveAlbum(String uid, String albumId) {
    return _db.collection('users').doc(uid).collection('saved_albums').doc(albumId).delete();
  }

  Stream<bool> isAlbumSavedStream(String uid, String albumId) {
    return _db
        .collection('users')
        .doc(uid)
        .collection('saved_albums')
        .doc(albumId)
        .snapshots()
        .map((doc) => doc.exists);
  }

  Stream<List<AlbumModel>> savedAlbumsStream(String uid) {
    return _db
        .collection('users')
        .doc(uid)
        .collection('saved_albums')
        .orderBy('savedAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map(AlbumModel.fromFirestore).toList());
  }

  // ------------------------------ FOLLOWED ARTISTS ------------------------------

  /// Nghệ sĩ đã theo dõi — `following_artists` chỉ lưu tên/ảnh rút gọn
  /// (xem ArtistService.followArtist), nên ở đây cần lấy thêm ID rồi đọc
  /// đầy đủ document gốc trong `artists` để có banner, trạng thái xác
  /// minh, lượt nghe... phục vụ điều hướng sang ArtistDetailScreen (cần
  /// đủ [ArtistModel]).
  Stream<List<ArtistModel>> followedArtistsStream(String uid) {
    return _db
        .collection('users')
        .doc(uid)
        .collection('following_artists')
        .orderBy('followedAt', descending: true)
        .snapshots()
        .asyncMap((snap) async {
      if (snap.docs.isEmpty) return <ArtistModel>[];
      final futures = snap.docs.map((d) => _db.collection('artists').doc(d.id).get());
      final artistDocs = await Future.wait(futures);
      return artistDocs.where((d) => d.exists).map(ArtistModel.fromFirestore).toList();
    });
  }
}
