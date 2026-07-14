import 'package:cloud_firestore/cloud_firestore.dart';

class AppUser {
  final String uid;
  final String email;
  final String username;
  final String? photoUrl;
  final String role; // 'user' | 'artist' | 'admin'
  final bool isBanned;
  final DateTime createdAt;
  final DateTime? lastLoginAt;
  final String? gender;
  final String? phone;
  final DateTime? dateOfBirth;
  final String? country;

  AppUser({
    required this.uid,
    required this.email,
    required this.username,
    this.photoUrl,
    this.role = 'user',
    this.isBanned = false,
    required this.createdAt,
    this.lastLoginAt,
    this.gender,
    this.phone,
    this.dateOfBirth,
    this.country,
  });

  AppUser copyWith({
    String? uid,
    String? email,
    String? username,
    String? photoUrl,
    String? role,
    bool? isBanned,
    DateTime? createdAt,
    DateTime? lastLoginAt,
    String? gender,
    String? phone,
    DateTime? dateOfBirth,
    String? country,
  }) {
    return AppUser(
      uid: uid ?? this.uid,
      email: email ?? this.email,
      username: username ?? this.username,
      photoUrl: photoUrl ?? this.photoUrl,
      role: role ?? this.role,
      isBanned: isBanned ?? this.isBanned,
      createdAt: createdAt ?? this.createdAt,
      lastLoginAt: lastLoginAt ?? this.lastLoginAt,
      gender: gender ?? this.gender,
      phone: phone ?? this.phone,
      dateOfBirth: dateOfBirth ?? this.dateOfBirth,
      country: country ?? this.country,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'email': email,
      'username': username,
      'photoUrl': photoUrl,
      'role': role,
      'isBanned': isBanned,
      'createdAt': createdAt.toIso8601String(),
      if (lastLoginAt != null) 'lastLoginAt': lastLoginAt!.toIso8601String(),
      if (gender != null) 'gender': gender,
      if (phone != null) 'phone': phone,
      if (dateOfBirth != null) 'dateOfBirth': dateOfBirth!.toIso8601String(),
      if (country != null) 'country': country,
    };
  }

  /// Accepts Firestore [Timestamp], ISO [String], [DateTime], or epoch millis.
  static DateTime? parseDate(dynamic value) {
    if (value == null) return null;
    if (value is DateTime) return value;
    if (value is Timestamp) return value.toDate();
    if (value is String) {
      final trimmed = value.trim();
      if (trimmed.isEmpty) return null;
      return DateTime.tryParse(trimmed);
    }
    if (value is int) {
      return DateTime.fromMillisecondsSinceEpoch(value);
    }
    if (value is double) {
      return DateTime.fromMillisecondsSinceEpoch(value.toInt());
    }
    return null;
  }

  factory AppUser.fromMap(Map<String, dynamic> map) {
    return AppUser(
      uid: (map['uid'] as String?) ?? '',
      email: (map['email'] as String?) ?? '',
      username: (map['username'] as String?) ?? 'NovaUser',
      photoUrl: (map['photoUrl'] as String?) ?? (map['photoURL'] as String?),
      role: (map['role'] as String?) ?? 'user',
      isBanned: map['isBanned'] as bool? ?? false,
      createdAt: parseDate(map['createdAt']) ?? DateTime.now(),
      lastLoginAt: parseDate(map['lastLoginAt']),
      gender: map['gender'] as String?,
      phone: map['phone'] as String?,
      dateOfBirth: parseDate(map['dateOfBirth']),
      country: map['country'] as String?,
    );
  }
}
