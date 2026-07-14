import 'content_validators.dart';

/// Validation for user personal profile (Profile screen).
class ProfileValidators {
  ProfileValidators._();

  static const allowedGenders = ['Nam', 'Nữ', 'Khác'];
  static const maxAvatarBytes = 2 * 1024 * 1024; // 2MB
  static const allowedAvatarExtensions = {'jpg', 'jpeg', 'png', 'webp'};

  static final RegExp phonePattern = RegExp(r'^\+?[0-9]{9,15}$');

  static List<FieldError> validate({
    String? displayName,
    String? gender,
    String? phone,
    DateTime? dateOfBirth,
    String? country,
    DateTime? now,
    bool requireDisplayName = false,
  }) {
    final errors = <FieldError>[];
    final clock = now ?? DateTime.now();

    if (requireDisplayName || displayName != null) {
      final name = displayName?.trim() ?? '';
      if (name.isEmpty) {
        errors.add(
          const FieldError('displayName', 'Tên hiển thị không được để trống.'),
        );
      } else if (name.length < 2 || name.length > 40) {
        errors.add(
          const FieldError(
            'displayName',
            'Tên hiển thị phải từ 2–40 ký tự.',
          ),
        );
      } else if (!ContentValidators.textLabel.hasMatch(name)) {
        errors.add(
          const FieldError(
            'displayName',
            'Tên hiển thị chứa ký tự không hợp lệ.',
          ),
        );
      }
    }

    final g = gender?.trim() ?? '';
    if (g.isNotEmpty && !allowedGenders.contains(g)) {
      errors.add(
        const FieldError(
          'gender',
          'Giới tính phải là Nam, Nữ hoặc Khác.',
        ),
      );
    }

    final rawPhone = phone?.trim() ?? '';
    if (rawPhone.isNotEmpty) {
      final normalized = rawPhone.replaceAll(RegExp(r'[\s\-]'), '');
      if (!phonePattern.hasMatch(normalized)) {
        errors.add(
          const FieldError(
            'phone',
            'SĐT phải gồm 9–15 chữ số (có thể bắt đầu bằng +).',
          ),
        );
      }
    }

    if (dateOfBirth != null) {
      if (dateOfBirth.isAfter(clock)) {
        errors.add(
          const FieldError('dateOfBirth', 'Ngày sinh không được ở tương lai.'),
        );
      } else {
        final age = _ageYears(dateOfBirth, clock);
        if (age < 13) {
          errors.add(
            const FieldError(
              'dateOfBirth',
              'Bạn phải từ 13 tuổi trở lên.',
            ),
          );
        } else if (age > 120) {
          errors.add(
            const FieldError('dateOfBirth', 'Ngày sinh không hợp lệ.'),
          );
        }
      }
    }

    final c = country?.trim() ?? '';
    if (c.isNotEmpty) {
      if (c.length < 2 || c.length > 56) {
        errors.add(
          const FieldError(
            'country',
            'Quốc gia phải từ 2–56 ký tự.',
          ),
        );
      } else if (!ContentValidators.textLabel.hasMatch(c)) {
        errors.add(
          const FieldError(
            'country',
            'Quốc gia chứa ký tự không hợp lệ.',
          ),
        );
      }
    }

    return errors;
  }

  /// Validates a local avatar file by path/mime + size (no I/O).
  static FieldError? validateAvatar({
    required String path,
    required int sizeBytes,
    String? mimeType,
  }) {
    final ext = avatarExtension(path: path, mimeType: mimeType);
    if (!allowedAvatarExtensions.contains(ext)) {
      return const FieldError(
        'avatar',
        'Ảnh phải là JPG, PNG hoặc WEBP.',
      );
    }
    if (sizeBytes <= 0 || sizeBytes > maxAvatarBytes) {
      return const FieldError(
        'avatar',
        'Ảnh đại diện tối đa 2MB.',
      );
    }
    return null;
  }

  /// Resolves a safe file extension for Storage path.
  static String avatarExtension({
    required String path,
    String? mimeType,
  }) {
    final mime = (mimeType ?? '').toLowerCase();
    if (mime.contains('png')) return 'png';
    if (mime.contains('webp')) return 'webp';
    if (mime.contains('jpeg') || mime.contains('jpg')) return 'jpg';
    if (mime.isNotEmpty && mime.startsWith('image/') && !mime.contains('jpeg') && !mime.contains('jpg') && !mime.contains('png') && !mime.contains('webp')) {
      return ''; // unsupported image type (e.g. gif, heic)
    }

    final lower = path.toLowerCase();
    final dot = lower.lastIndexOf('.');
    final ext =
        dot >= 0 && dot < lower.length - 1 ? lower.substring(dot + 1) : '';
    if (ext == 'jpeg') return 'jpg';
    if (allowedAvatarExtensions.contains(ext)) return ext;
    // No usable extension → default jpg (common on Android cache files).
    if (ext.isEmpty) return 'jpg';
    return ''; // unknown / unsupported extension
  }

  static String avatarContentType(String ext) {
    return switch (ext) {
      'png' => 'image/png',
      'webp' => 'image/webp',
      _ => 'image/jpeg',
    };
  }

  /// Digits-only (+ optional) phone used when saving.
  static String? normalizePhone(String? phone) {
    final raw = phone?.trim() ?? '';
    if (raw.isEmpty) return null;
    return raw.replaceAll(RegExp(r'[\s\-]'), '');
  }

  static int _ageYears(DateTime birth, DateTime now) {
    var age = now.year - birth.year;
    final hadBirthday = (now.month > birth.month) ||
        (now.month == birth.month && now.day >= birth.day);
    if (!hadBirthday) age -= 1;
    return age;
  }
}
