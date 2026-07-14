import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:test222/models/app_user.dart';

void main() {
  group('AppUser.parseDate / fromMap', () {
    test('parses ISO string', () {
      final d = AppUser.parseDate('2026-01-15T10:00:00.000');
      expect(d, isNotNull);
      expect(d!.year, 2026);
      expect(d.month, 1);
      expect(d.day, 15);
    });

    test('parses Timestamp', () {
      final ts = Timestamp.fromDate(DateTime.utc(2025, 6, 1, 12));
      final d = AppUser.parseDate(ts);
      expect(d, isNotNull);
      expect(d!.toUtc().year, 2025);
      expect(d.toUtc().month, 6);
    });

    test('parses DateTime and epoch millis', () {
      final now = DateTime(2024, 3, 10);
      expect(AppUser.parseDate(now), now);
      expect(
        AppUser.parseDate(now.millisecondsSinceEpoch),
        DateTime.fromMillisecondsSinceEpoch(now.millisecondsSinceEpoch),
      );
    });

    test('fromMap accepts Timestamp createdAt', () {
      final user = AppUser.fromMap({
        'uid': 'u1',
        'email': 'a@b.com',
        'username': 'alex',
        'role': 'admin',
        'isBanned': false,
        'createdAt': Timestamp.fromDate(DateTime.utc(2026, 2, 1)),
        'lastLoginAt': '2026-07-14T01:00:00.000Z',
      });
      expect(user.uid, 'u1');
      expect(user.role, 'admin');
      expect(user.createdAt.toUtc().year, 2026);
      expect(user.lastLoginAt, isNotNull);
    });

    test('null / empty date returns null', () {
      expect(AppUser.parseDate(null), isNull);
      expect(AppUser.parseDate(''), isNull);
      expect(AppUser.parseDate('   '), isNull);
    });
  });
}
