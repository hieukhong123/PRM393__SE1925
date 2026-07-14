import 'package:flutter_test/flutter_test.dart';

import 'package:test222/utils/profile_validators.dart';

void main() {
  final now = DateTime(2026, 7, 14);

  group('ProfileValidators', () {
    test('accepts empty optional fields', () {
      final errors = ProfileValidators.validate(now: now);
      expect(errors, isEmpty);
    });

    test('rejects gender outside list', () {
      final errors = ProfileValidators.validate(gender: 'Other', now: now);
      expect(errors.any((e) => e.fieldKey == 'gender'), isTrue);
    });

    test('accepts allowed gender', () {
      final errors = ProfileValidators.validate(gender: 'Nam', now: now);
      expect(errors.where((e) => e.fieldKey == 'gender'), isEmpty);
    });

    test('rejects invalid phone', () {
      final errors = ProfileValidators.validate(phone: '123', now: now);
      expect(errors.any((e) => e.fieldKey == 'phone'), isTrue);
    });

    test('accepts phone with spaces and plus', () {
      final errors = ProfileValidators.validate(
        phone: '+84 912 345 678',
        now: now,
      );
      expect(errors.where((e) => e.fieldKey == 'phone'), isEmpty);
      expect(ProfileValidators.normalizePhone('+84 912-345-678'), '+84912345678');
    });

    test('rejects future DOB', () {
      final errors = ProfileValidators.validate(
        dateOfBirth: DateTime(2027, 1, 1),
        now: now,
      );
      expect(errors.any((e) => e.fieldKey == 'dateOfBirth'), isTrue);
    });

    test('rejects under 13 DOB', () {
      final errors = ProfileValidators.validate(
        dateOfBirth: DateTime(2018, 7, 14),
        now: now,
      );
      expect(errors.any((e) => e.fieldKey == 'dateOfBirth'), isTrue);
    });

    test('accepts valid adult DOB', () {
      final errors = ProfileValidators.validate(
        dateOfBirth: DateTime(2000, 1, 1),
        now: now,
      );
      expect(errors.where((e) => e.fieldKey == 'dateOfBirth'), isEmpty);
    });

    test('rejects country with invalid characters', () {
      final errors = ProfileValidators.validate(country: 'VN@#', now: now);
      expect(errors.any((e) => e.fieldKey == 'country'), isTrue);
    });

    test('accepts Vietnamese country label', () {
      final errors = ProfileValidators.validate(
        country: 'Việt Nam',
        now: now,
      );
      expect(errors, isEmpty);
    });

    test('rejects empty display name when required', () {
      final errors = ProfileValidators.validate(
        displayName: ' ',
        requireDisplayName: true,
        now: now,
      );
      expect(errors.any((e) => e.fieldKey == 'displayName'), isTrue);
    });

    test('accepts valid display name', () {
      final errors = ProfileValidators.validate(
        displayName: 'Nova User',
        requireDisplayName: true,
        now: now,
      );
      expect(errors.where((e) => e.fieldKey == 'displayName'), isEmpty);
    });

    test('rejects invalid avatar extension', () {
      final err = ProfileValidators.validateAvatar(
        path: 'photo.gif',
        sizeBytes: 1000,
      );
      expect(err?.fieldKey, 'avatar');
    });

    test('rejects oversized avatar', () {
      final err = ProfileValidators.validateAvatar(
        path: 'photo.jpg',
        sizeBytes: ProfileValidators.maxAvatarBytes + 1,
      );
      expect(err?.fieldKey, 'avatar');
    });

    test('accepts valid avatar meta', () {
      final err = ProfileValidators.validateAvatar(
        path: 'photo.webp',
        sizeBytes: 500_000,
      );
      expect(err, isNull);
    });
  });
}
