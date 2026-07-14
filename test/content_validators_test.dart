import 'package:flutter_test/flutter_test.dart';

import 'package:test222/models/content_item.dart';
import 'package:test222/utils/content_validators.dart';

void main() {
  group('ContentValidators ISRC', () {
    test('accepts normalized uppercase ISRC', () {
      final data = _validSubmit()..isrc = 'usrc17607839';
      data.isrc = ContentValidators.normalizeIsrc(data.isrc);
      final errors = ContentValidators.validate(
        data,
        ContentSubmitMode.submitForReview,
      );
      expect(errors.where((e) => e.fieldKey == 'isrc'), isEmpty);
    });

    test('rejects bad ISRC', () {
      final data = _validSubmit()..isrc = 'BAD';
      final errors = ContentValidators.validate(
        data,
        ContentSubmitMode.submitForReview,
      );
      expect(errors.any((e) => e.fieldKey == 'isrc'), isTrue);
    });
  });

  group('ContentValidators Copyright', () {
    test('accepts plain year + name without ©', () {
      final data = _validSubmit()..copyright = '2026 Label Name';
      final errors = ContentValidators.validate(
        data,
        ContentSubmitMode.submitForReview,
      );
      expect(errors.where((e) => e.fieldKey == 'copyright'), isEmpty);
    });

    test('accepts (c) prefix', () {
      final data = _validSubmit()..copyright = '(c) 2026 Label Name';
      final errors = ContentValidators.validate(
        data,
        ContentSubmitMode.submitForReview,
      );
      expect(errors.where((e) => e.fieldKey == 'copyright'), isEmpty);
    });

    test('normalizes to © YYYY Owner', () {
      expect(
        ContentValidators.normalizeCopyright('2026 NovaMusic'),
        '© 2026 NovaMusic',
      );
    });

    test('rejects missing year', () {
      final data = _validSubmit()..copyright = 'Label Name Only';
      final errors = ContentValidators.validate(
        data,
        ContentSubmitMode.submitForReview,
      );
      expect(errors.any((e) => e.fieldKey == 'copyright'), isTrue);
    });
  });

  group('ContentValidators draft vs submit', () {
    test('draft allows empty title', () {
      final data = ContentFormData(title: '');
      final errors = ContentValidators.validate(
        data,
        ContentSubmitMode.draft,
      );
      expect(errors.where((e) => e.fieldKey == 'title'), isEmpty);
    });

    test('submit requires cover and audio', () {
      final data = _validSubmit()
        ..coverUrl = null
        ..audioFileName = null;
      final errors = ContentValidators.validate(
        data,
        ContentSubmitMode.submitForReview,
      );
      expect(errors.any((e) => e.fieldKey == 'cover'), isTrue);
      expect(errors.any((e) => e.fieldKey == 'audio'), isTrue);
    });
  });

  group('ContentValidators editorial', () {
    test('rejects duplicate title case-insensitively', () {
      final errors = ContentValidators.validateEditorial(
        title: 'Deep Focus',
        description: 'Enough characters for banner.',
        publicOnHomeBanner: false,
        hasCover: false,
        trackCount: 1,
        existingTitles: const ['Trending Now', 'Deep Focus'],
      );
      expect(errors.any((e) => e.fieldKey == 'title'), isTrue);
    });

    test('banner ON requires cover and description', () {
      final errors = ContentValidators.validateEditorial(
        title: 'New Mix',
        description: '',
        publicOnHomeBanner: true,
        hasCover: false,
        trackCount: 2,
      );
      expect(errors.any((e) => e.fieldKey == 'cover'), isTrue);
      expect(errors.any((e) => e.fieldKey == 'description'), isTrue);
    });

    test('rejects zero tracks', () {
      final errors = ContentValidators.validateEditorial(
        title: 'Empty List',
        description: 'Optional when banner off',
        publicOnHomeBanner: false,
        hasCover: false,
        trackCount: 0,
      );
      expect(errors.any((e) => e.fieldKey == 'tracks'), isTrue);
    });

    test('banner OFF does not require cover', () {
      final errors = ContentValidators.validateEditorial(
        title: 'Quiet Hours',
        description: '',
        publicOnHomeBanner: false,
        hasCover: false,
        trackCount: 1,
      );
      expect(errors.where((e) => e.fieldKey == 'cover'), isEmpty);
      expect(errors.where((e) => e.fieldKey == 'description'), isEmpty);
      expect(errors, isEmpty);
    });
  });
}

ContentFormData _validSubmit() {
  return ContentFormData(
    title: 'Neon Drive',
    artists: ['Alex Mercer'],
    type: ContentType.song,
    genre: 'Electronic',
    mood: 'Night drive',
    lyrics: 'Neon lights',
    isrc: 'USRC17607839',
    copyright: '2026 Alex Mercer',
    coverUrl: 'mock://cover',
    audioFileName: 'neon_drive.mp3',
  );
}
