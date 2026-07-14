import '../models/admin_artist.dart';
import 'content_validators.dart';

/// Form field validation for UC-16 artist profile Save.
class ArtistValidators {
  ArtistValidators._();

  static const int maxBioLength = 2000;
  static const int maxUrlLength = 2048;

  static bool isValidHttpUrl(String raw) {
    final url = raw.trim();
    if (url.isEmpty) return true;
    if (url.length > maxUrlLength) return false;
    final uri = Uri.tryParse(url);
    if (uri == null) return false;
    if (uri.scheme != 'http' && uri.scheme != 'https') return false;
    return uri.host.isNotEmpty;
  }

  static List<FieldError> validateProfile({
    required String stageName,
    required String biography,
    required ArtistApprovalStatus status,
    required bool isVerified,
    required bool allowUploads,
    String? avatarUrl,
    String? bannerUrl,
    List<String> existingStageNames = const [],
  }) {
    final errors = <FieldError>[];
    final name = stageName.trim();

    if (name.isEmpty) {
      errors.add(const FieldError('stageName', 'Vui lòng nhập nghệ danh.'));
    } else if (name.length < 2 || name.length > 60) {
      errors.add(
        const FieldError('stageName', 'Nghệ danh phải từ 2–60 ký tự.'),
      );
    } else if (!ContentValidators.textLabel.hasMatch(name)) {
      errors.add(
        const FieldError(
          'stageName',
          'Nghệ danh chứa ký tự không hợp lệ.',
        ),
      );
    } else {
      final lower = name.toLowerCase();
      final dup = existingStageNames.any((e) => e.trim().toLowerCase() == lower);
      if (dup) {
        errors.add(
          const FieldError(
            'stageName',
            'Đã có nghệ sĩ với nghệ danh này.',
          ),
        );
      }
    }

    final bio = ContentValidators.stripControlChars(biography.trim());
    if (bio.length > maxBioLength) {
      errors.add(
        FieldError(
          'biography',
          'Tiểu sử tối đa $maxBioLength ký tự.',
        ),
      );
    }

    final avatar = avatarUrl?.trim() ?? '';
    if (avatar.isNotEmpty && !isValidHttpUrl(avatar)) {
      errors.add(
        const FieldError(
          'avatar',
          'URL ảnh đại diện phải bắt đầu bằng http:// hoặc https://.',
        ),
      );
    }

    final banner = bannerUrl?.trim() ?? '';
    if (banner.isNotEmpty && !isValidHttpUrl(banner)) {
      errors.add(
        const FieldError(
          'banner',
          'URL banner phải bắt đầu bằng http:// hoặc https://.',
        ),
      );
    }

    if (status != ArtistApprovalStatus.approved) {
      if (isVerified) {
        errors.add(
          const FieldError(
            'verified',
            'Huy hiệu đã xác minh chỉ dùng cho nghệ sĩ đã duyệt.',
          ),
        );
      }
      if (allowUploads) {
        errors.add(
          const FieldError(
            'uploads',
            'Cho phép tải lên chỉ dùng cho nghệ sĩ đã duyệt.',
          ),
        );
      }
    }

    return errors;
  }

  /// Validation when creating a new application (stage name + uniqueness).
  static List<FieldError> validateApplication({
    required String stageName,
    List<String> existingStageNames = const [],
  }) {
    return validateProfile(
      stageName: stageName,
      biography: '',
      status: ArtistApprovalStatus.pending,
      isVerified: false,
      allowUploads: false,
      existingStageNames: existingStageNames,
    );
  }
}
