import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/admin_artist.dart';
import '../models/artist_model.dart';
import '../models/song_model.dart';

/// Tầng dữ liệu riêng cho tính năng "Nghệ sĩ phổ biến" — tách biệt khỏi
/// [HomeService] vì đây là 1 domain khác (nghệ sĩ, không phải nội dung
/// tổng quan của Trang chủ). HomeScreen và ArtistDetailScreen chỉ lắng
/// nghe Stream/gọi hàm từ đây, không tự query Firestore trực tiếp.
class ArtistService {
  ArtistService._internal();
  static final ArtistService instance = ArtistService._internal();

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  /// "Nghệ sĩ phổ biến" ở Trang chủ — chỉ status approved / legacy không có status.
  Stream<List<ArtistModel>> popularArtistsStream({int limit = 15}) {
    return _db
        .collection('artists')
        .orderBy('monthlyListeners', descending: true)
        .limit(limit * 3)
        .snapshots()
        .map((snap) {
      return snap.docs
          .where(
            (d) => ArtistApprovalStatusX.isPubliclyVisible(
              d.data()['status'] as String?,
            ),
          )
          .map(ArtistModel.fromFirestore)
          .take(limit)
          .toList();
    });
  }

  /// Danh sách bài hát "Phổ biến" thuộc về 1 nghệ sĩ, dùng ở ArtistDetailScreen.
  Stream<List<SongModel>> songsByArtistStream(String artistId, {int limit = 20}) {
    return _db
        .collection('songs')
        .where('artistId', isEqualTo: artistId)
        .limit(limit * 2)
        .snapshots()
        .map((snap) {
      return snap.docs
          .where((d) {
            final status = d.data()['status'] as String?;
            return status == null ||
                status.isEmpty ||
                status == 'approved';
          })
          .map(SongModel.fromFirestore)
          .take(limit)
          .toList();
    });
  }

  /// Stream realtime: user hiện tại có đang follow nghệ sĩ này không —
  /// để nút "Theo dõi"/"Đang theo dõi" tự cập nhật ngay khi bấm, kể cả khi
  /// mở lại ArtistDetailScreen ở phiên sau.
  Stream<bool> isFollowingArtistStream(String uid, String artistId) {
    return _db
        .collection('users')
        .doc(uid)
        .collection('following_artists')
        .doc(artistId)
        .snapshots()
        .map((doc) => doc.exists);
  }

  Future<void> followArtist(String uid, ArtistModel artist) {
    return _db
        .collection('users')
        .doc(uid)
        .collection('following_artists')
        .doc(artist.id)
        .set({
      'name': artist.name,
      'avatarUrl': artist.avatarUrl,
      'followedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> unfollowArtist(String uid, String artistId) {
    return _db
        .collection('users')
        .doc(uid)
        .collection('following_artists')
        .doc(artistId)
        .delete();
  }
}
