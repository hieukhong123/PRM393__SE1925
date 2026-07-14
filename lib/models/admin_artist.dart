import 'package:cloud_firestore/cloud_firestore.dart';

enum ArtistApprovalStatus { pending, approved, rejected }

enum ArtistListFilter { all, pending, approved, rejected }

extension ArtistApprovalStatusX on ArtistApprovalStatus {
  String get firestoreValue => name;

  String get badgeLabel {
    return switch (this) {
      ArtistApprovalStatus.pending => 'CHỜ DUYỆT',
      ArtistApprovalStatus.approved => 'ĐÃ DUYỆT',
      ArtistApprovalStatus.rejected => 'TỪ CHỐI',
    };
  }

  static ArtistApprovalStatus parse(
    String? raw, {
    ArtistApprovalStatus fallback = ArtistApprovalStatus.approved,
  }) {
    if (raw == null || raw.trim().isEmpty) return fallback;
    final key = raw.trim();
    for (final s in ArtistApprovalStatus.values) {
      if (s.name == key) return s;
    }
    return fallback;
  }

  /// Consumer catalog: missing status (legacy) or explicit approved.
  static bool isPubliclyVisible(String? raw) {
    if (raw == null || raw.trim().isEmpty) return true;
    return raw.trim() == ArtistApprovalStatus.approved.name;
  }
}

/// Admin artist profile (UC-15 / UC-16) — Firestore `artists` collection.
class AdminArtist {
  final String id;
  final String stageName;
  final String linkedUserId;
  final String linkedEmail;
  final ArtistApprovalStatus status;
  final bool isVerified;
  final bool allowUploads;
  final String biography;
  final String? avatarUrl;
  final String? bannerUrl;
  final String? rejectionReason;
  final int monthlyListeners;
  final DateTime createdAt;
  final DateTime updatedAt;

  const AdminArtist({
    required this.id,
    required this.stageName,
    required this.linkedUserId,
    required this.linkedEmail,
    required this.status,
    required this.isVerified,
    required this.allowUploads,
    required this.biography,
    this.avatarUrl,
    this.bannerUrl,
    this.rejectionReason,
    this.monthlyListeners = 0,
    required this.createdAt,
    required this.updatedAt,
  });

  bool get isPending => status == ArtistApprovalStatus.pending;

  bool get isApproved => status == ArtistApprovalStatus.approved;

  bool get isRejected => status == ArtistApprovalStatus.rejected;

  bool get hasAvatar => avatarUrl != null && avatarUrl!.trim().isNotEmpty;

  bool get hasBanner => bannerUrl != null && bannerUrl!.trim().isNotEmpty;

  /// CMS edit only after approval.
  bool get isEditableByAdmin => status == ArtistApprovalStatus.approved;

  /// Label for list tiles when approved.
  String get uploadLabel => allowUploads ? 'UPLOAD BẬT' : 'UPLOAD TẮT';

  AdminArtist copyWith({
    String? id,
    String? stageName,
    String? linkedUserId,
    String? linkedEmail,
    ArtistApprovalStatus? status,
    bool? isVerified,
    bool? allowUploads,
    String? biography,
    String? avatarUrl,
    String? bannerUrl,
    String? rejectionReason,
    bool clearAvatar = false,
    bool clearBanner = false,
    bool clearRejectionReason = false,
    int? monthlyListeners,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return AdminArtist(
      id: id ?? this.id,
      stageName: stageName ?? this.stageName,
      linkedUserId: linkedUserId ?? this.linkedUserId,
      linkedEmail: linkedEmail ?? this.linkedEmail,
      status: status ?? this.status,
      isVerified: isVerified ?? this.isVerified,
      allowUploads: allowUploads ?? this.allowUploads,
      biography: biography ?? this.biography,
      avatarUrl: clearAvatar ? null : (avatarUrl ?? this.avatarUrl),
      bannerUrl: clearBanner ? null : (bannerUrl ?? this.bannerUrl),
      rejectionReason: clearRejectionReason
          ? null
          : (rejectionReason ?? this.rejectionReason),
      monthlyListeners: monthlyListeners ?? this.monthlyListeners,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  static DateTime _readDate(dynamic raw) {
    if (raw is Timestamp) return raw.toDate();
    if (raw is DateTime) return raw;
    return DateTime.now();
  }

  factory AdminArtist.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? <String, dynamic>{};
    final stage =
        ((data['stageName'] as String?) ?? (data['name'] as String?) ?? '')
            .trim();

    final rawListeners = data['monthlyListeners'];
    int listeners = 0;
    if (rawListeners is int) {
      listeners = rawListeners;
    } else if (rawListeners is double) {
      listeners = rawListeners.round();
    }

    final reason = (data['rejectionReason'] as String?)?.trim();

    return AdminArtist(
      id: doc.id,
      stageName: stage,
      linkedUserId: (data['linkedUserId'] as String?)?.trim() ?? '',
      linkedEmail: (data['linkedEmail'] as String?)?.trim() ?? '',
      status: ArtistApprovalStatusX.parse(data['status'] as String?),
      isVerified: data['isVerified'] == true,
      allowUploads: data['allowUploads'] == true,
      biography: (data['biography'] as String?) ?? '',
      avatarUrl: (data['avatarUrl'] as String?)?.trim(),
      bannerUrl: (data['bannerUrl'] as String?)?.trim(),
      rejectionReason: (reason == null || reason.isEmpty) ? null : reason,
      monthlyListeners: listeners,
      createdAt: _readDate(data['createdAt']),
      updatedAt: _readDate(data['updatedAt'] ?? data['createdAt']),
    );
  }

  /// Persist CMS + consumer-compatible fields (`name` = stageName).
  Map<String, dynamic> toFirestoreMap({
    bool isCreate = false,
    DateTime? existingCreatedAt,
    int? preserveMonthlyListeners,
  }) {
    final name = stageName.trim();
    return {
      'name': name,
      'stageName': name,
      'avatarUrl': avatarUrl?.trim() ?? '',
      'bannerUrl': bannerUrl?.trim() ?? '',
      'isVerified': isVerified,
      'monthlyListeners': preserveMonthlyListeners ?? monthlyListeners,
      'status': status.firestoreValue,
      'linkedUserId': linkedUserId.trim(),
      'linkedEmail': linkedEmail.trim(),
      'biography': biography,
      'allowUploads': allowUploads,
      'rejectionReason': rejectionReason?.trim() ?? '',
      'updatedAt': FieldValue.serverTimestamp(),
      if (isCreate)
        'createdAt': FieldValue.serverTimestamp()
      else if (existingCreatedAt != null)
        'createdAt': Timestamp.fromDate(existingCreatedAt),
    };
  }
}
