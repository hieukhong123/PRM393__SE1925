import 'package:cloud_firestore/cloud_firestore.dart';

/// Model cho 1 Album / EP / Single hiển thị ở section
/// "Album và đĩa đơn nổi tiếng" trên Trang chủ, và chi tiết ở AlbumDetailScreen.
///
/// Field trên Firestore (collection `albums`):
/// - title           : String
/// - artist          : String
/// - artistId        : String, optional (liên kết collection `artists`)
/// - artistAvatarUrl : String, optional (ảnh tròn nhỏ cạnh tên nghệ sĩ)
/// - coverUrl        : String
/// - type            : String ("Album" | "EP" | "Single" | "Playlist")
/// - releaseDate     : Timestamp, optional
class AlbumModel {
  final String id;
  final String title;
  final String artist;
  final String? artistId;
  final String artistAvatarUrl;
  final String coverUrl;
  final String type;
  final DateTime? releaseDate;

  const AlbumModel({
    required this.id,
    required this.title,
    required this.artist,
    required this.coverUrl,
    required this.type,
    this.artistId,
    this.artistAvatarUrl = '',
    this.releaseDate,
  });

  factory AlbumModel.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? <String, dynamic>{};

    final rawReleaseDate = data['releaseDate'];
    DateTime? releaseDate;
    if (rawReleaseDate is Timestamp) {
      releaseDate = rawReleaseDate.toDate();
    }

    return AlbumModel(
      id: doc.id,
      title: (data['title'] as String?) ?? 'Không rõ tên',
      artist: (data['artist'] as String?) ?? 'Không rõ nghệ sĩ',
      artistId: data['artistId'] as String?,
      artistAvatarUrl: (data['artistAvatarUrl'] as String?) ?? '',
      coverUrl: (data['coverUrl'] as String?) ?? '',
      type: (data['type'] as String?) ?? 'Album',
      releaseDate: releaseDate,
    );
  }

  /// "Album • 21 thg 11, 2025" — định dạng giống dòng thông tin của Spotify.
  String get formattedTypeAndDate {
    if (releaseDate == null) return type;
    return '$type • ${releaseDate!.day} thg ${releaseDate!.month}, ${releaseDate!.year}';
  }
}
