import 'package:cloud_firestore/cloud_firestore.dart';

/// Model cho 1 Album / EP / Single hiển thị ở section
/// "Album và đĩa đơn nổi tiếng" trên Trang chủ.
///
/// Field trên Firestore (collection `albums`):
/// - title     : String
/// - artist    : String
/// - coverUrl  : String
/// - type      : String ("Album" | "EP" | "Single" | "Playlist")
class AlbumModel {
  final String id;
  final String title;
  final String artist;
  final String coverUrl;
  final String type;

  const AlbumModel({
    required this.id,
    required this.title,
    required this.artist,
    required this.coverUrl,
    required this.type,
  });

  factory AlbumModel.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? <String, dynamic>{};
    return AlbumModel(
      id: doc.id,
      title: (data['title'] as String?) ?? 'Không rõ tên',
      artist: (data['artist'] as String?) ?? 'Không rõ nghệ sĩ',
      coverUrl: (data['coverUrl'] as String?) ?? '',
      type: (data['type'] as String?) ?? 'Album',
    );
  }
}
