import '../models/app_user.dart';

/// Business guard rails for UC-11 / UC-12 admin actions (not form field validation).
class AdminUserGuards {
  AdminUserGuards._();

  static const int maxSearchLength = 100;

  /// Trim and cap search query length.
  static String sanitizeSearch(String raw) {
    final trimmed = raw.trim();
    if (trimmed.length <= maxSearchLength) return trimmed;
    return trimmed.substring(0, maxSearchLength);
  }

  /// Returns an error message if [target] cannot be banned by [actor], else null.
  static String? banBlockedReason({
    required AppUser actor,
    required AppUser target,
  }) {
    if (target.uid == actor.uid) {
      return 'Bạn không thể khóa tài khoản của chính mình.';
    }
    if (target.role == 'admin') {
      return 'Bạn không thể khóa tài khoản admin khác.';
    }
    return null;
  }

  /// Returns an error message if [actor] cannot change [target]'s role, else null.
  static String? changeRoleBlockedReason({
    required AppUser actor,
    required AppUser target,
  }) {
    if (target.uid == actor.uid) {
      return 'Bạn không thể đổi vai trò của chính mình.';
    }
    if (target.role == 'artist') {
      return 'Vai trò nghệ sĩ được quản lý ở mục Nghệ sĩ (UC-15).';
    }
    return null;
  }
}
