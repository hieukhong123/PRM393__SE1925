import 'package:cloud_firestore/cloud_firestore.dart';

/// Model dữ liệu 1 nghệ sĩ, ánh xạ trực tiếp từ collection `artists`.
///
/// Field trên Firestore:
/// - name             : String
/// - avatarUrl        : String (ảnh đại diện tròn, dùng cho ArtistCircleCard)
/// - bannerUrl         : String (ảnh nền lớn ở đầu ArtistDetailScreen)
/// - isVerified        : bool
/// - monthlyListeners  : number
class ArtistModel {
  final String id;
  final String name;
  final String avatarUrl;
  final String bannerUrl;
  final bool isVerified;
  final int monthlyListeners;

  const ArtistModel({
    required this.id,
    required this.name,
    required this.avatarUrl,
    required this.bannerUrl,
    required this.isVerified,
    required this.monthlyListeners,
  });

  factory ArtistModel.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? <String, dynamic>{};

    final rawListeners = data['monthlyListeners'];
    int monthlyListeners = 0;
    if (rawListeners is int) {
      monthlyListeners = rawListeners;
    } else if (rawListeners is double) {
      monthlyListeners = rawListeners.round();
    }

    return ArtistModel(
      id: doc.id,
      name: (data['name'] as String?) ?? 'Không rõ nghệ sĩ',
      avatarUrl: (data['avatarUrl'] as String?) ?? '',
      bannerUrl: (data['bannerUrl'] as String?) ?? (data['avatarUrl'] as String?) ?? '',
      isVerified: (data['isVerified'] as bool?) ?? false,
      monthlyListeners: monthlyListeners,
    );
  }

  /// Định dạng số người nghe kiểu rút gọn, giống Spotify: "2,3 Tr người nghe
  /// hằng tháng" thay vì hiện nguyên số dài "2300000".
  String get formattedMonthlyListeners {
    if (monthlyListeners >= 1000000) {
      final millions = monthlyListeners / 1000000;
      return '${millions.toStringAsFixed(1).replaceAll('.', ',')} Tr người nghe hằng tháng';
    }
    if (monthlyListeners >= 1000) {
      final thousands = monthlyListeners / 1000;
      return '${thousands.toStringAsFixed(1).replaceAll('.', ',')} N người nghe hằng tháng';
    }
    return '$monthlyListeners người nghe hằng tháng';
  }
}
