import '../models/admin_artist.dart';
import '../models/app_user.dart';

/// Action guards for UC-15 / UC-16 artist admin flows.
class AdminArtistGuards {
  AdminArtistGuards._();

  /// Returns error message if [artist] cannot be approved, else null.
  static String? approveBlockedReason({
    required AdminArtist artist,
    AppUser? linkedUser,
    required bool hasOtherApprovedForLinkedUser,
  }) {
    if (artist.status != ArtistApprovalStatus.pending) {
      return 'Chỉ có thể duyệt hồ sơ đang chờ duyệt.';
    }
    if (artist.linkedUserId.trim().isEmpty) {
      return 'Hồ sơ thiếu tài khoản liên kết.';
    }
    if (linkedUser == null) {
      return 'Không tìm thấy tài khoản liên kết trên hệ thống.';
    }
    if (linkedUser.isBanned) {
      return 'Không duyệt được: tài khoản liên kết đang bị khóa.';
    }
    if (hasOtherApprovedForLinkedUser) {
      return 'Tài khoản này đã có hồ sơ nghệ sĩ đã duyệt.';
    }
    return null;
  }

  /// Returns error message if [artist] cannot be rejected, else null.
  static String? rejectBlockedReason({required AdminArtist artist}) {
    if (artist.status != ArtistApprovalStatus.pending) {
      return 'Chỉ có thể từ chối hồ sơ đang chờ duyệt.';
    }
    return null;
  }

  /// Returns error if toggling verified/uploads ON is not allowed.
  static String? privilegeToggleBlockedReason({
    required AdminArtist artist,
  }) {
    if (artist.status != ArtistApprovalStatus.approved) {
      return 'Duyệt nghệ sĩ trước khi bật huy hiệu hoặc cho phép tải lên.';
    }
    return null;
  }
}
