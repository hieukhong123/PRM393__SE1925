import 'package:cloud_firestore/cloud_firestore.dart';

/// Model 1 danh sách phát (playlist) do người dùng tự tạo, lưu ở
/// subcollection `users/{uid}/playlists/{playlistId}`.
///
/// Field trên Firestore:
/// - title      : String
/// - coverUrl   : String, optional (nếu rỗng, UI hiện ô vuông xám + icon bút)
/// - ownerName  : String (tên hiển thị của người tạo)
/// - createdAt  : Timestamp
/// - songCount  : number (đếm sẵn số bài hát, cập nhật mỗi khi thêm/xoá bài)
class PlaylistModel {
  final String id;
  final String title;
  final String coverUrl;
  final String ownerName;
  final DateTime? createdAt;
  final int songCount;

  const PlaylistModel({
    required this.id,
    required this.title,
    required this.coverUrl,
    required this.ownerName,
    required this.songCount,
    this.createdAt,
  });

  factory PlaylistModel.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? <String, dynamic>{};

    final rawCreatedAt = data['createdAt'];
    DateTime? createdAt;
    if (rawCreatedAt is Timestamp) createdAt = rawCreatedAt.toDate();

    final rawSongCount = data['songCount'];
    int songCount = 0;
    if (rawSongCount is int) songCount = rawSongCount;

    return PlaylistModel(
      id: doc.id,
      title: (data['title'] as String?) ?? 'Danh sách phát',
      coverUrl: (data['coverUrl'] as String?) ?? '',
      ownerName: (data['ownerName'] as String?) ?? '',
      songCount: songCount,
      createdAt: createdAt,
    );
  }
}
