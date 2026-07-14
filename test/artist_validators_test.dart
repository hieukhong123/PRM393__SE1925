import 'package:flutter_test/flutter_test.dart';

import 'package:test222/models/admin_artist.dart';
import 'package:test222/utils/admin_artist_guards.dart';
import 'package:test222/utils/artist_validators.dart';
import 'package:test222/models/app_user.dart';

void main() {
  group('ArtistValidators', () {
    test('rejects empty stage name', () {
      final errors = ArtistValidators.validateProfile(
        stageName: '',
        biography: '',
        status: ArtistApprovalStatus.approved,
        isVerified: false,
        allowUploads: false,
      );
      expect(errors.any((e) => e.fieldKey == 'stageName'), isTrue);
    });

    test('rejects short stage name', () {
      final errors = ArtistValidators.validateProfile(
        stageName: 'A',
        biography: '',
        status: ArtistApprovalStatus.approved,
        isVerified: false,
        allowUploads: false,
      );
      expect(errors.any((e) => e.fieldKey == 'stageName'), isTrue);
    });

    test('rejects invalid characters', () {
      final errors = ArtistValidators.validateProfile(
        stageName: 'Bad@Name!',
        biography: '',
        status: ArtistApprovalStatus.approved,
        isVerified: false,
        allowUploads: false,
      );
      expect(errors.any((e) => e.fieldKey == 'stageName'), isTrue);
    });

    test('rejects duplicate stage name case-insensitively', () {
      final errors = ArtistValidators.validateProfile(
        stageName: 'alex mercer',
        biography: '',
        status: ArtistApprovalStatus.approved,
        isVerified: false,
        allowUploads: false,
        existingStageNames: const ['Alex Mercer', 'Luna Echo'],
      );
      expect(errors.any((e) => e.fieldKey == 'stageName'), isTrue);
    });

    test('rejects biography over 2000 chars', () {
      final errors = ArtistValidators.validateProfile(
        stageName: 'Valid Name',
        biography: 'x' * 2001,
        status: ArtistApprovalStatus.approved,
        isVerified: false,
        allowUploads: false,
      );
      expect(errors.any((e) => e.fieldKey == 'biography'), isTrue);
    });

    test('rejects verified when pending', () {
      final errors = ArtistValidators.validateProfile(
        stageName: 'Valid Name',
        biography: '',
        status: ArtistApprovalStatus.pending,
        isVerified: true,
        allowUploads: false,
      );
      expect(errors.any((e) => e.fieldKey == 'verified'), isTrue);
    });

    test('rejects non-http avatar url', () {
      final errors = ArtistValidators.validateProfile(
        stageName: 'Valid Name',
        biography: '',
        status: ArtistApprovalStatus.approved,
        isVerified: false,
        allowUploads: false,
        avatarUrl: 'mock://avatar',
      );
      expect(errors.any((e) => e.fieldKey == 'avatar'), isTrue);
    });

    test('accepts https avatar url', () {
      final errors = ArtistValidators.validateProfile(
        stageName: 'Valid Name',
        biography: '',
        status: ArtistApprovalStatus.approved,
        isVerified: false,
        allowUploads: false,
        avatarUrl: 'https://example.com/a.jpg',
        bannerUrl: 'https://example.com/b.jpg',
      );
      expect(errors.where((e) => e.fieldKey == 'avatar'), isEmpty);
      expect(errors.where((e) => e.fieldKey == 'banner'), isEmpty);
    });
  });

  group('AdminArtistGuards', () {
    AdminArtist pending() => AdminArtist(
          id: 'a1',
          stageName: 'Midnight Synth',
          linkedUserId: 'u1',
          linkedEmail: 'm@example.com',
          status: ArtistApprovalStatus.pending,
          isVerified: false,
          allowUploads: false,
          biography: '',
          createdAt: DateTime(2026, 1, 1),
          updatedAt: DateTime(2026, 1, 1),
        );

    test('blocks approve when not pending', () {
      final artist = pending().copyWith(
        status: ArtistApprovalStatus.approved,
      );
      final reason = AdminArtistGuards.approveBlockedReason(
        artist: artist,
        hasOtherApprovedForLinkedUser: false,
      );
      expect(reason, isNotNull);
    });

    test('blocks approve when linked user banned', () {
      final banned = AppUser(
        uid: 'u1',
        email: 'm@example.com',
        username: 'm',
        role: 'user',
        isBanned: true,
        createdAt: DateTime(2026, 1, 1),
      );
      final reason = AdminArtistGuards.approveBlockedReason(
        artist: pending(),
        linkedUser: banned,
        hasOtherApprovedForLinkedUser: false,
      );
      expect(reason, isNotNull);
    });

    test('blocks approve when linked user missing', () {
      final reason = AdminArtistGuards.approveBlockedReason(
        artist: pending(),
        linkedUser: null,
        hasOtherApprovedForLinkedUser: false,
      );
      expect(reason, isNotNull);
    });

    test('allows approve when pending and clean', () {
      final user = AppUser(
        uid: 'u1',
        email: 'm@example.com',
        username: 'm',
        role: 'user',
        isBanned: false,
        createdAt: DateTime(2026, 1, 1),
      );
      final reason = AdminArtistGuards.approveBlockedReason(
        artist: pending(),
        linkedUser: user,
        hasOtherApprovedForLinkedUser: false,
      );
      expect(reason, isNull);
    });

    test('blocks reject when not pending', () {
      final reason = AdminArtistGuards.rejectBlockedReason(
        artist: pending().copyWith(status: ArtistApprovalStatus.rejected),
      );
      expect(reason, isNotNull);
    });
  });
}
