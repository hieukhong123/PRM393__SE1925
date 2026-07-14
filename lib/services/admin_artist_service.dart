import 'dart:io';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:path/path.dart' as p;

import '../models/admin_artist.dart';
import '../models/app_user.dart';
import '../models/content_item.dart';
import '../utils/admin_artist_guards.dart';
import '../utils/admin_user_guards.dart';
import '../utils/artist_validators.dart';
import '../utils/content_validators.dart';
import 'admin_content_service.dart';
import 'admin_user_service.dart';
import 'auth_service.dart';

class ArtistListResult {
  final List<AdminArtist> artists;
  final bool hasMore;

  const ArtistListResult({required this.artists, required this.hasMore});
}

class ArtistSaveResult {
  final AdminArtist? artist;
  final List<FieldError> errors;

  const ArtistSaveResult({this.artist, this.errors = const []});

  bool get ok => errors.isEmpty && artist != null;
}

class ArtistActionResult {
  final bool ok;
  final String? error;
  final AdminArtist? artist;

  const ArtistActionResult({required this.ok, this.error, this.artist});
}

/// Admin artists CMS — Firestore `artists` (UC-15 / UC-16).
class AdminArtistService {
  AdminArtistService._internal();

  static final AdminArtistService instance = AdminArtistService._internal();

  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseStorage _storage = FirebaseStorage.instance;
  final _users = AdminUserService.instance;
  final _content = AdminContentService.instance;
  final _auth = AuthService.instance;

  CollectionReference<Map<String, dynamic>> get _artists =>
      _db.collection('artists');

  String _extFromPath(String path, {String fallback = 'jpg'}) {
    final ext = p.extension(path).replaceFirst('.', '').toLowerCase();
    if (ext.isEmpty) return fallback;
    return ext;
  }

  String _imageContentType(String ext) {
    return switch (ext) {
      'png' => 'image/png',
      'webp' => 'image/webp',
      'gif' => 'image/gif',
      _ => 'image/jpeg',
    };
  }

  String _storageErrorMessage(FirebaseException e) {
    if (e.code == 'object-not-found' ||
        e.code == 'unauthorized' ||
        e.code == 'retry-limit-exceeded' ||
        e.code == 'bucket-not-found') {
      return 'Chưa bật Firebase Storage hoặc thiếu quyền. '
          'Vào Firebase Console → Storage → Get Started, '
          'rồi chạy: firebase deploy --only storage';
    }
    return 'Upload thất bại: ${e.message ?? e.code}';
  }

  Future<String> uploadArtistAvatar(File file, String artistId) async {
    final bytes = await file.readAsBytes();
    final ext = _extFromPath(file.path, fallback: 'jpg');
    final ref = _storage.ref().child('artists/$artistId/avatar.$ext');
    try {
      final snap = await ref.putData(
        Uint8List.fromList(bytes),
        SettableMetadata(contentType: _imageContentType(ext)),
      );
      return await snap.ref.getDownloadURL();
    } on FirebaseException catch (e) {
      throw Exception(_storageErrorMessage(e));
    }
  }

  Future<String> uploadArtistBanner(File file, String artistId) async {
    final bytes = await file.readAsBytes();
    final ext = _extFromPath(file.path, fallback: 'jpg');
    final ref = _storage.ref().child('artists/$artistId/banner.$ext');
    try {
      final snap = await ref.putData(
        Uint8List.fromList(bytes),
        SettableMetadata(contentType: _imageContentType(ext)),
      );
      return await snap.ref.getDownloadURL();
    } on FirebaseException catch (e) {
      throw Exception(_storageErrorMessage(e));
    }
  }

  /// Latest artist application / profile for a linked user, if any.
  Future<AdminArtist?> getApplicationForLinkedUser(String uid) async {
    if (uid.isEmpty) return null;
    final snap = await _artists.where('linkedUserId', isEqualTo: uid).get();
    if (snap.docs.isEmpty) return null;
    final list = snap.docs.map(AdminArtist.fromFirestore).toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    final active = list.where((a) => a.status != ArtistApprovalStatus.rejected);
    if (active.isNotEmpty) return active.first;
    return list.first;
  }

  Future<List<AdminArtist>> _fetchAll() async {
    final snap = await _artists.get();
    return snap.docs.map(AdminArtist.fromFirestore).toList();
  }

  Future<ArtistListResult> listArtists({
    String search = '',
    ArtistListFilter filter = ArtistListFilter.all,
    int limit = 5,
    int offset = 0,
  }) async {
    final q = AdminUserGuards.sanitizeSearch(search).toLowerCase();
    var list = await _fetchAll();

    list = list.where((a) {
      final matchesSearch = q.isEmpty ||
          a.stageName.toLowerCase().contains(q) ||
          a.linkedEmail.toLowerCase().contains(q);
      final matchesFilter = switch (filter) {
        ArtistListFilter.all => true,
        ArtistListFilter.pending => a.status == ArtistApprovalStatus.pending,
        ArtistListFilter.approved => a.status == ArtistApprovalStatus.approved,
        ArtistListFilter.rejected => a.status == ArtistApprovalStatus.rejected,
      };
      return matchesSearch && matchesFilter;
    }).toList();

    list.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));

    final end = (offset + limit).clamp(0, list.length);
    final page = list.sublist(offset.clamp(0, list.length), end);
    return ArtistListResult(artists: page, hasMore: end < list.length);
  }

  Future<AdminArtist?> getById(String id) async {
    final doc = await _artists.doc(id).get();
    if (!doc.exists) return null;
    return AdminArtist.fromFirestore(doc);
  }

  Future<List<String>> _existingStageNames({String? excludeId}) async {
    final all = await _fetchAll();
    return all
        .where((a) => a.id != excludeId)
        .map((a) => a.stageName)
        .toList();
  }

  Future<bool> _hasOtherApprovedForLinkedUser(
    String linkedUserId,
    String excludeId,
  ) async {
    if (linkedUserId.trim().isEmpty) return false;
    final all = await _fetchAll();
    return all.any(
      (a) =>
          a.id != excludeId &&
          a.linkedUserId == linkedUserId &&
          a.status == ArtistApprovalStatus.approved,
    );
  }

  Future<ArtistActionResult> approve(String id) async {
    final docRef = _artists.doc(id);
    final snap = await docRef.get();
    if (!snap.exists) {
      return const ArtistActionResult(
        ok: false,
        error: 'Không tìm thấy nghệ sĩ.',
      );
    }
    final artist = AdminArtist.fromFirestore(snap);
    final linked = await _users.getById(artist.linkedUserId);
    final blocked = AdminArtistGuards.approveBlockedReason(
      artist: artist,
      linkedUser: linked,
      hasOtherApprovedForLinkedUser: await _hasOtherApprovedForLinkedUser(
        artist.linkedUserId,
        artist.id,
      ),
    );
    if (blocked != null) {
      return ArtistActionResult(ok: false, error: blocked);
    }

    final granted = await _users.grantArtistRole(artist.linkedUserId);
    if (!granted) {
      return const ArtistActionResult(
        ok: false,
        error: 'Không gán được vai trò nghệ sĩ cho tài khoản liên kết.',
      );
    }

    await docRef.update({
      'status': ArtistApprovalStatus.approved.firestoreValue,
      'name': artist.stageName.trim(),
      'stageName': artist.stageName.trim(),
      'allowUploads': true,
      'rejectionReason': '',
      'updatedAt': FieldValue.serverTimestamp(),
    });

    final updated = await getById(id);
    return ArtistActionResult(ok: true, artist: updated);
  }

  Future<ArtistActionResult> reject(String id, {required String reason}) async {
    final trimmed = reason.trim();
    if (trimmed.length < 5) {
      return const ArtistActionResult(
        ok: false,
        error: 'Lý do từ chối phải từ 5 ký tự.',
      );
    }
    if (trimmed.length > 500) {
      return const ArtistActionResult(
        ok: false,
        error: 'Lý do từ chối tối đa 500 ký tự.',
      );
    }

    final docRef = _artists.doc(id);
    final snap = await docRef.get();
    if (!snap.exists) {
      return const ArtistActionResult(
        ok: false,
        error: 'Không tìm thấy nghệ sĩ.',
      );
    }
    final artist = AdminArtist.fromFirestore(snap);
    final blocked = AdminArtistGuards.rejectBlockedReason(artist: artist);
    if (blocked != null) {
      return ArtistActionResult(ok: false, error: blocked);
    }

    await docRef.update({
      'status': ArtistApprovalStatus.rejected.firestoreValue,
      'isVerified': false,
      'allowUploads': false,
      'rejectionReason': trimmed,
      'updatedAt': FieldValue.serverTimestamp(),
    });

    final updated = await getById(id);
    return ArtistActionResult(ok: true, artist: updated);
  }

  Future<ArtistSaveResult> saveProfile(
    AdminArtist draft, {
    File? avatarFile,
    File? bannerFile,
  }) async {
    final docRef = _artists.doc(draft.id);
    final snap = await docRef.get();
    if (!snap.exists) {
      return const ArtistSaveResult(
        errors: [FieldError('stageName', 'Không tìm thấy nghệ sĩ.')],
      );
    }

    final current = AdminArtist.fromFirestore(snap);
    if (current.status != ArtistApprovalStatus.approved) {
      return const ArtistSaveResult(
        errors: [
          FieldError(
            'stageName',
            'Chỉ được chỉnh sửa hồ sơ nghệ sĩ đã duyệt.',
          ),
        ],
      );
    }

    var isVerified = draft.isVerified;
    var allowUploads = draft.allowUploads;

    var avatarUrl = draft.avatarUrl;
    var bannerUrl = draft.bannerUrl;
    var clearAvatar =
        draft.avatarUrl == null || draft.avatarUrl!.trim().isEmpty;
    var clearBanner =
        draft.bannerUrl == null || draft.bannerUrl!.trim().isEmpty;

    if (avatarFile != null) {
      try {
        avatarUrl = await uploadArtistAvatar(avatarFile, draft.id);
        clearAvatar = false;
      } catch (e) {
        return ArtistSaveResult(
          errors: [FieldError('avatar', e.toString().replaceFirst('Exception: ', ''))],
        );
      }
    }
    if (bannerFile != null) {
      try {
        bannerUrl = await uploadArtistBanner(bannerFile, draft.id);
        clearBanner = false;
      } catch (e) {
        return ArtistSaveResult(
          errors: [FieldError('banner', e.toString().replaceFirst('Exception: ', ''))],
        );
      }
    }

    final errors = ArtistValidators.validateProfile(
      stageName: draft.stageName,
      biography: draft.biography,
      status: current.status,
      isVerified: isVerified,
      allowUploads: allowUploads,
      avatarUrl: clearAvatar ? null : avatarUrl,
      bannerUrl: clearBanner ? null : bannerUrl,
      existingStageNames: await _existingStageNames(excludeId: draft.id),
    );
    if (errors.isNotEmpty) return ArtistSaveResult(errors: errors);

    final bio = ContentValidators.stripControlChars(draft.biography.trim());
    final updated = current.copyWith(
      stageName: draft.stageName.trim(),
      biography: bio,
      isVerified: isVerified,
      allowUploads: allowUploads,
      avatarUrl: clearAvatar ? null : avatarUrl?.trim(),
      bannerUrl: clearBanner ? null : bannerUrl?.trim(),
      clearAvatar: clearAvatar,
      clearBanner: clearBanner,
      updatedAt: DateTime.now(),
    );

    final prevListeners = snap.data()?['monthlyListeners'];
    int? preserveListeners;
    if (prevListeners is int) {
      preserveListeners = prevListeners;
    } else if (prevListeners is double) {
      preserveListeners = prevListeners.round();
    }

    await docRef.set(
      updated.toFirestoreMap(
        isCreate: false,
        existingCreatedAt: current.createdAt,
        preserveMonthlyListeners: preserveListeners ?? current.monthlyListeners,
      ),
      SetOptions(merge: true),
    );

    final saved = await getById(draft.id);
    return ArtistSaveResult(artist: saved);
  }

  /// Create a pending artist application linked to an existing user.
  Future<ArtistSaveResult> createApplication({
    required AppUser user,
    required String stageName,
  }) async {
    final errors = ArtistValidators.validateApplication(
      stageName: stageName,
      existingStageNames: await _existingStageNames(),
    );
    if (errors.isNotEmpty) return ArtistSaveResult(errors: errors);

    if (user.isBanned) {
      return const ArtistSaveResult(
        errors: [
          FieldError('linkedUser', 'Không thể gắn tài khoản đang bị khóa.'),
        ],
      );
    }

    final hasOther = await _hasOtherApprovedForLinkedUser(user.uid, '');
    if (hasOther) {
      return const ArtistSaveResult(
        errors: [
          FieldError(
            'linkedUser',
            'Tài khoản này đã có hồ sơ nghệ sĩ đã duyệt.',
          ),
        ],
      );
    }

    final existing = await getApplicationForLinkedUser(user.uid);
    if (existing != null &&
        existing.status == ArtistApprovalStatus.pending) {
      return const ArtistSaveResult(
        errors: [
          FieldError(
            'linkedUser',
            'Tài khoản này đang có hồ sơ chờ duyệt.',
          ),
        ],
      );
    }

    final docRef = _artists.doc();
    final now = DateTime.now();
    final artist = AdminArtist(
      id: docRef.id,
      stageName: stageName.trim(),
      linkedUserId: user.uid,
      linkedEmail: user.email,
      status: ArtistApprovalStatus.pending,
      isVerified: false,
      allowUploads: false,
      biography: '',
      monthlyListeners: 0,
      createdAt: now,
      updatedAt: now,
    );

    await docRef.set(artist.toFirestoreMap(isCreate: true));
    final saved = await getById(docRef.id);
    return ArtistSaveResult(artist: saved);
  }

  /// Current signed-in user submits a pending artist application (UC-15).
  Future<ArtistSaveResult> submitSelfApplication({
    required String stageName,
    String biography = '',
    File? avatarFile,
    File? bannerFile,
  }) async {
    final firebaseUser = _auth.currentUser;
    if (firebaseUser == null) {
      return const ArtistSaveResult(
        errors: [FieldError('linkedUser', 'Bạn cần đăng nhập để đăng ký.')],
      );
    }

    final appUser = await _auth.fetchAppUser(firebaseUser.uid);
    if (appUser == null) {
      return const ArtistSaveResult(
        errors: [FieldError('linkedUser', 'Không tìm thấy hồ sơ người dùng.')],
      );
    }
    if (appUser.isBanned) {
      return const ArtistSaveResult(
        errors: [
          FieldError('linkedUser', 'Tài khoản đang bị khóa, không thể đăng ký.'),
        ],
      );
    }
    if (appUser.role == 'artist' || appUser.role == 'admin') {
      return const ArtistSaveResult(
        errors: [
          FieldError(
            'linkedUser',
            'Tài khoản này đã là nghệ sĩ / admin.',
          ),
        ],
      );
    }

    final existing = await getApplicationForLinkedUser(firebaseUser.uid);
    if (existing != null) {
      if (existing.status == ArtistApprovalStatus.pending) {
        return const ArtistSaveResult(
          errors: [
            FieldError(
              'linkedUser',
              'Bạn đã có hồ sơ đang chờ admin duyệt.',
            ),
          ],
        );
      }
      if (existing.status == ArtistApprovalStatus.approved) {
        return const ArtistSaveResult(
          errors: [
            FieldError(
              'linkedUser',
              'Bạn đã là nghệ sĩ được duyệt.',
            ),
          ],
        );
      }
    }

    final nameErrors = ArtistValidators.validateApplication(
      stageName: stageName,
      existingStageNames: await _existingStageNames(),
    );
    if (nameErrors.isNotEmpty) return ArtistSaveResult(errors: nameErrors);

    final bio = ContentValidators.stripControlChars(biography.trim());
    if (bio.length > ArtistValidators.maxBioLength) {
      return ArtistSaveResult(
        errors: [
          FieldError(
            'biography',
            'Tiểu sử tối đa ${ArtistValidators.maxBioLength} ký tự.',
          ),
        ],
      );
    }

    final docRef = _artists.doc();
    final now = DateTime.now();
    var artist = AdminArtist(
      id: docRef.id,
      stageName: stageName.trim(),
      linkedUserId: firebaseUser.uid,
      linkedEmail: firebaseUser.email ?? appUser.email,
      status: ArtistApprovalStatus.pending,
      isVerified: false,
      allowUploads: false,
      biography: bio,
      monthlyListeners: 0,
      createdAt: now,
      updatedAt: now,
    );

    await docRef.set(artist.toFirestoreMap(isCreate: true));

    String? avatarUrl;
    String? bannerUrl;
    try {
      if (avatarFile != null) {
        avatarUrl = await uploadArtistAvatar(avatarFile, docRef.id);
      }
      if (bannerFile != null) {
        bannerUrl = await uploadArtistBanner(bannerFile, docRef.id);
      }
    } catch (e) {
      // Doc already created — keep pending without images if upload fails.
      return ArtistSaveResult(
        artist: await getById(docRef.id),
        errors: [
          FieldError(
            'avatar',
            e.toString().replaceFirst('Exception: ', ''),
          ),
        ],
      );
    }

    if (avatarUrl != null || bannerUrl != null) {
      await docRef.update({
        if (avatarUrl != null) 'avatarUrl': avatarUrl,
        if (bannerUrl != null) 'bannerUrl': bannerUrl,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }

    final saved = await getById(docRef.id);
    return ArtistSaveResult(artist: saved);
  }

  Future<List<ContentItem>> listReleases(String artistId) async {
    final artist = await getById(artistId);
    if (artist == null) return const [];
    return _content.listByArtistStageName(artist.stageName);
  }
}
