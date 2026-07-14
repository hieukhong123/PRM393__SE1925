import '../models/content_item.dart';

class FieldError {
  final String fieldKey;
  final String message;

  const FieldError(this.fieldKey, this.message);
}

/// Content form validation — selective regex (ISRC / Copyright strict).
class ContentValidators {
  ContentValidators._();

  static final RegExp textLabel = RegExp(
    r"^[\p{L}\p{N}\s\-''\.\(\)&:,]+$",
    unicode: true,
  );

  static final RegExp isrcPattern = RegExp(r'^[A-Z]{2}[A-Z0-9]{3}\d{7}$');

  static final RegExp audioExt = RegExp(
    r'\.(mp3|aac|m4a)$',
    caseSensitive: false,
  );

  static final RegExp controlChars = RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F]');

  /// Accepts: "2026 Label", "(c) 2026 Label", "© 2026 Label"
  static final RegExp copyrightBody = RegExp(
    r"^(?:©|\(c\))?\s*((?:19|20)\d{2})\s+([\p{L}\p{N}\s\-''\.\(\)&,\.]{2,80})$",
    caseSensitive: false,
    unicode: true,
  );

  static String stripControlChars(String input) =>
      input.replaceAll(controlChars, '');

  static String normalizeIsrc(String raw) =>
      raw.trim().toUpperCase().replaceAll('-', '').replaceAll(' ', '');

  /// Normalize to `© YYYY Owner`. Returns empty string if blank.
  static String normalizeCopyright(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    final match = copyrightBody.firstMatch(trimmed);
    if (match == null) return trimmed;
    final year = match.group(1)!;
    final owner = match.group(2)!.trim();
    return '© $year $owner';
  }

  static bool isValidCopyright(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return false;
    final match = copyrightBody.firstMatch(trimmed);
    if (match == null) return false;
    final year = int.tryParse(match.group(1)!);
    if (year == null) return false;
    return year <= DateTime.now().year + 1;
  }

  static List<FieldError> validate(
    ContentFormData data,
    ContentSubmitMode mode,
  ) {
    final errors = <FieldError>[];
    final isSubmit = mode == ContentSubmitMode.submitForReview;

    final title = data.title.trim();
    if (isSubmit) {
      if (title.isEmpty) {
        errors.add(const FieldError('title', 'Vui lòng nhập tiêu đề.'));
      } else if (title.length < 2 || title.length > 120) {
        errors.add(
          const FieldError('title', 'Tiêu đề phải từ 2–120 ký tự.'),
        );
      } else if (!textLabel.hasMatch(title)) {
        errors.add(
          const FieldError('title', 'Tiêu đề chứa ký tự không hợp lệ.'),
        );
      }
    } else if (title.isNotEmpty) {
      if (title.length > 120) {
        errors.add(
          const FieldError('title', 'Tiêu đề tối đa 120 ký tự.'),
        );
      } else if (!textLabel.hasMatch(title)) {
        errors.add(
          const FieldError('title', 'Tiêu đề chứa ký tự không hợp lệ.'),
        );
      }
    }

    if (isSubmit) {
      if (data.artists.isEmpty) {
        errors.add(
          const FieldError('artists', 'Thêm ít nhất một nghệ sĩ.'),
        );
      } else {
        final seen = <String>{};
        for (final raw in data.artists) {
          final name = raw.trim();
          if (name.length < 2 || name.length > 60) {
            errors.add(
              FieldError(
                'artists',
                'Nghệ sĩ "$name" phải từ 2–60 ký tự.',
              ),
            );
            break;
          }
          if (!textLabel.hasMatch(name)) {
            errors.add(
              FieldError(
                'artists',
                'Nghệ sĩ "$name" chứa ký tự không hợp lệ.',
              ),
            );
            break;
          }
          final key = name.toLowerCase();
          if (seen.contains(key)) {
            errors.add(
              const FieldError('artists', 'Tên nghệ sĩ bị trùng.'),
            );
            break;
          }
          seen.add(key);
        }
      }
    }

    final genre = data.genre.trim();
    if (isSubmit) {
      if (genre.isEmpty) {
        errors.add(const FieldError('genre', 'Vui lòng nhập thể loại.'));
      } else if (genre.length < 2 || genre.length > 40) {
        errors.add(
          const FieldError('genre', 'Thể loại phải từ 2–40 ký tự.'),
        );
      } else if (!textLabel.hasMatch(genre)) {
        errors.add(
          const FieldError('genre', 'Thể loại chứa ký tự không hợp lệ.'),
        );
      }
    } else if (genre.isNotEmpty) {
      if (genre.length > 40 || !textLabel.hasMatch(genre)) {
        errors.add(
          const FieldError('genre', 'Thể loại không hợp lệ.'),
        );
      }
    }

    final mood = data.mood.trim();
    if (mood.isNotEmpty) {
      if (mood.length < 2 || mood.length > 40) {
        errors.add(
          const FieldError('mood', 'Tâm trạng phải từ 2–40 ký tự.'),
        );
      } else if (!textLabel.hasMatch(mood)) {
        errors.add(
          const FieldError('mood', 'Tâm trạng chứa ký tự không hợp lệ.'),
        );
      }
    }

    final lyrics = stripControlChars(data.lyrics);
    if (lyrics.length > 10000) {
      errors.add(
        const FieldError(
          'lyrics',
          'Lời bài hát tối đa 10.000 ký tự.',
        ),
      );
    }

    final isrc = normalizeIsrc(data.isrc);
    if (isSubmit) {
      if (isrc.isEmpty) {
        errors.add(const FieldError('isrc', 'Vui lòng nhập ISRC.'));
      } else if (!isrcPattern.hasMatch(isrc)) {
        errors.add(
          const FieldError(
            'isrc',
            'ISRC phải dạng USRC17607839 (12 ký tự).',
          ),
        );
      }
    } else if (isrc.isNotEmpty && !isrcPattern.hasMatch(isrc)) {
      errors.add(
        const FieldError(
          'isrc',
          'ISRC phải dạng USRC17607839 (12 ký tự).',
        ),
      );
    }

    final copyright = data.copyright.trim();
    if (isSubmit) {
      if (copyright.isEmpty) {
        errors.add(
          const FieldError('copyright', 'Vui lòng nhập bản quyền.'),
        );
      } else if (!isValidCopyright(copyright)) {
        errors.add(
          const FieldError(
            'copyright',
            'Nhập: 2026 Tên nhãn  (hoặc (c) 2026 Tên nhãn)',
          ),
        );
      }
    } else if (copyright.isNotEmpty && !isValidCopyright(copyright)) {
      errors.add(
        const FieldError(
          'copyright',
          'Nhập: 2026 Tên nhãn  (hoặc (c) 2026 Tên nhãn)',
        ),
      );
    }

    final audioNameForExt = data.localAudio?.path ?? data.audioFileName;
    if (isSubmit) {
      if (!data.hasCover) {
        errors.add(const FieldError('cover', 'Vui lòng thêm ảnh bìa.'));
      }
      if (!data.hasAudio) {
        errors.add(const FieldError('audio', 'Vui lòng thêm file âm thanh.'));
      } else if (audioNameForExt != null &&
          audioNameForExt.isNotEmpty &&
          !audioExt.hasMatch(audioNameForExt)) {
        errors.add(
          const FieldError(
            'audio',
            'File âm thanh phải là .mp3, .aac hoặc .m4a.',
          ),
        );
      }
    } else if (audioNameForExt != null &&
        audioNameForExt.isNotEmpty &&
        !audioExt.hasMatch(audioNameForExt)) {
      errors.add(
        const FieldError(
          'audio',
          'File âm thanh phải là .mp3, .aac hoặc .m4a.',
        ),
      );
    }

    return errors;
  }

  static String? validateArtistName(String raw) {
    final name = raw.trim();
    if (name.length < 2 || name.length > 60) {
      return 'Nghệ sĩ phải từ 2–60 ký tự.';
    }
    if (!textLabel.hasMatch(name)) {
      return 'Tên nghệ sĩ chứa ký tự không hợp lệ.';
    }
    return null;
  }

  static List<FieldError> validateEditorial({
    required String title,
    required String description,
    required bool publicOnHomeBanner,
    required bool hasCover,
    required int trackCount,
    List<String> existingTitles = const [],
  }) {
    final errors = <FieldError>[];
    final t = title.trim();
    if (t.isEmpty) {
      errors.add(const FieldError('title', 'Vui lòng nhập tiêu đề.'));
    } else if (t.length < 2 || t.length > 80) {
      errors.add(
        const FieldError('title', 'Tiêu đề phải từ 2–80 ký tự.'),
      );
    } else if (!textLabel.hasMatch(t)) {
      errors.add(
        const FieldError('title', 'Tiêu đề chứa ký tự không hợp lệ.'),
      );
    } else {
      final lower = t.toLowerCase();
      final dup = existingTitles.any((e) => e.trim().toLowerCase() == lower);
      if (dup) {
        errors.add(
          const FieldError(
            'title',
            'Đã có danh sách chọn lọc với tiêu đề này.',
          ),
        );
      }
    }

    final d = description.trim();
    if (d.length > 300) {
      errors.add(
        const FieldError(
          'description',
          'Mô tả tối đa 300 ký tự.',
        ),
      );
    } else if (publicOnHomeBanner) {
      if (d.isEmpty) {
        errors.add(
          const FieldError(
            'description',
            'Cần mô tả khi bật banner Trang chủ.',
          ),
        );
      } else if (d.length < 10) {
        errors.add(
          const FieldError(
            'description',
            'Mô tả tối thiểu 10 ký tự khi bật banner Trang chủ.',
          ),
        );
      }
    }

    if (publicOnHomeBanner && !hasCover) {
      errors.add(
        const FieldError(
          'cover',
          'Cần ảnh bìa khi bật banner Trang chủ.',
        ),
      );
    }

    if (trackCount < 1) {
      errors.add(
        const FieldError(
          'tracks',
          'Thêm ít nhất một bài trước khi lưu.',
        ),
      );
    }

    return errors;
  }
}
