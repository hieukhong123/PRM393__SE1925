import 'dart:io';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:path/path.dart' as p;

import '../models/content_item.dart';
import '../utils/admin_user_guards.dart';
import '../utils/content_validators.dart';

class ContentListResult {
  final List<ContentItem> items;
  final bool hasMore;

  const ContentListResult({required this.items, required this.hasMore});
}

class ContentSaveResult {
  final ContentItem? item;
  final List<FieldError> errors;

  const ContentSaveResult({this.item, this.errors = const []});

  bool get ok => errors.isEmpty && item != null;
}

/// Admin content CMS — Firestore `songs` / `albums` / `editorials` + Storage.
class AdminContentService {
  AdminContentService._internal();

  static final AdminContentService instance = AdminContentService._internal();

  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseStorage _storage = FirebaseStorage.instance;

  CollectionReference<Map<String, dynamic>> get _songs =>
      _db.collection('songs');
  CollectionReference<Map<String, dynamic>> get _albums =>
      _db.collection('albums');
  CollectionReference<Map<String, dynamic>> get _editorials =>
      _db.collection('editorials');

  ContentType? _typeFromTab(ContentListTab tab) {
    return switch (tab) {
      ContentListTab.songs => ContentType.song,
      ContentListTab.albums => ContentType.album,
      ContentListTab.singles => ContentType.single,
      ContentListTab.podcasts => ContentType.podcast,
      ContentListTab.editorials => null,
    };
  }

  ContentStatus? _statusFromFilter(ContentStatusFilter filter) {
    return switch (filter) {
      ContentStatusFilter.all => null,
      ContentStatusFilter.draft => ContentStatus.draft,
      ContentStatusFilter.pending => ContentStatus.pendingReview,
      ContentStatusFilter.approved => ContentStatus.approved,
      ContentStatusFilter.rejected => ContentStatus.rejected,
    };
  }

  bool _isAlbumType(ContentType type) => type == ContentType.album;

  CollectionReference<Map<String, dynamic>> _collectionFor(ContentType type) {
    return _isAlbumType(type) ? _albums : _songs;
  }

  Future<List<ContentItem>> _fetchAllContentItems() async {
    final songsSnap = await _songs.get();
    final albumsSnap = await _albums.get();
    final items = <ContentItem>[
      ...songsSnap.docs.map(
        (d) => ContentItem.fromFirestore(d, typeHint: null),
      ),
      ...albumsSnap.docs.map(
        (d) => ContentItem.fromFirestore(d, typeHint: ContentType.album),
      ),
    ];
    // Prefer contentType on song docs; force album collection → album type.
    return items.map((item) {
      if (item.type == ContentType.album) return item;
      return item;
    }).toList();
  }

  Future<ContentListResult> listContent({
    String search = '',
    ContentListTab tab = ContentListTab.songs,
    ContentStatusFilter statusFilter = ContentStatusFilter.all,
    int limit = 5,
    int offset = 0,
  }) async {
    final q = AdminUserGuards.sanitizeSearch(search).toLowerCase();
    final type = _typeFromTab(tab);
    final status = _statusFromFilter(statusFilter);

    final all = await _fetchAllContentItems();
    final filtered = all.where((item) {
      if (type != null && item.type != type) return false;
      if (status != null && item.status != status) return false;
      if (q.isEmpty) return true;
      return item.title.toLowerCase().contains(q) ||
          item.artistsLabel.toLowerCase().contains(q);
    }).toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));

    final end = (offset + limit).clamp(0, filtered.length);
    final page = filtered.sublist(offset.clamp(0, filtered.length), end);
    return ContentListResult(items: page, hasMore: end < filtered.length);
  }

  Future<ContentItem?> getById(String id) async {
    final song = await _songs.doc(id).get();
    if (song.exists) {
      return ContentItem.fromFirestore(song);
    }
    final album = await _albums.doc(id).get();
    if (album.exists) {
      return ContentItem.fromFirestore(album, typeHint: ContentType.album);
    }
    return null;
  }

  ContentFormData prepareFormData(ContentFormData data, ContentSubmitMode mode) {
    final title = data.title.trim().isEmpty && mode == ContentSubmitMode.draft
        ? 'Bản nháp chưa đặt tên'
        : data.title.trim();
    return ContentFormData(
      id: data.id,
      title: title,
      artists: data.artists.map((e) => e.trim()).where((e) => e.isNotEmpty).toList(),
      type: data.type,
      genre: data.genre.trim(),
      mood: data.mood.trim(),
      lyrics: ContentValidators.stripControlChars(data.lyrics),
      isrc: ContentValidators.normalizeIsrc(data.isrc),
      copyright: ContentValidators.normalizeCopyright(data.copyright),
      coverUrl: data.coverUrl,
      songUrl: data.songUrl,
      audioFileName: data.audioFileName,
      audioDurationSec: data.audioDurationSec,
      audioBitrateKbps: data.audioBitrateKbps,
      status: data.status,
      localCover: data.localCover,
      localAudio: data.localAudio,
    );
  }

  Future<ContentSaveResult> saveDraft(ContentFormData raw) async {
    return _persist(raw, ContentSubmitMode.draft, ContentStatus.draft);
  }

  Future<ContentSaveResult> submitForReview(ContentFormData raw) async {
    return _persist(
      raw,
      ContentSubmitMode.submitForReview,
      ContentStatus.pendingReview,
    );
  }

  String _extFromPath(String path, {String fallback = 'bin'}) {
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

  String _audioContentType(String ext) {
    return switch (ext) {
      'aac' => 'audio/aac',
      'm4a' => 'audio/mp4',
      _ => 'audio/mpeg',
    };
  }

  Future<String> uploadContentCover(File file, String contentId) async {
    final bytes = await file.readAsBytes();
    final ext = _extFromPath(file.path, fallback: 'jpg');
    final ref = _storage.ref().child('content/$contentId/cover.$ext');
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

  Future<({String url, String fileName})> uploadContentAudio(
    File file,
    String contentId,
  ) async {
    final bytes = await file.readAsBytes();
    final ext = _extFromPath(file.path, fallback: 'mp3');
    final fileName = p.basename(file.path);
    final ref = _storage.ref().child('content/$contentId/audio.$ext');
    try {
      final snap = await ref.putData(
        Uint8List.fromList(bytes),
        SettableMetadata(contentType: _audioContentType(ext)),
      );
      final url = await snap.ref.getDownloadURL();
      return (url: url, fileName: fileName);
    } on FirebaseException catch (e) {
      throw Exception(_storageErrorMessage(e));
    }
  }

  Future<String> uploadEditorialCover(File file, String editorialId) async {
    final bytes = await file.readAsBytes();
    final ext = _extFromPath(file.path, fallback: 'jpg');
    final ref = _storage.ref().child('editorials/$editorialId/cover.$ext');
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

  String _storageErrorMessage(FirebaseException e) {
    if (e.code == 'object-not-found' ||
        e.code == 'unauthorized' ||
        e.code == 'retry-limit-exceeded' ||
        e.code == 'bucket-not-found') {
      return 'Chưa bật Firebase Storage hoặc thiếu quyền admin. '
          'Vào Firebase Console → Storage → Get Started, '
          'rồi chạy: firebase deploy --only storage';
    }
    return 'Upload thất bại: ${e.message ?? e.code}';
  }

  Future<ContentSaveResult> _persist(
    ContentFormData raw,
    ContentSubmitMode mode,
    ContentStatus nextStatus,
  ) async {
    final data = prepareFormData(raw, mode);
    final errors = ContentValidators.validate(data, mode);
    if (errors.isNotEmpty) return ContentSaveResult(errors: errors);

    final isNew = data.id == null || data.id!.trim().isEmpty;
    final col = _collectionFor(data.type);
    final docRef = isNew ? col.doc() : col.doc(data.id!);
    final id = docRef.id;

    // If type changed between song-family and album, migrate doc.
    if (!isNew) {
      final wrongCol = _isAlbumType(data.type) ? _songs : _albums;
      final wrongDoc = await wrongCol.doc(id).get();
      if (wrongDoc.exists) {
        await wrongCol.doc(id).delete();
      }
    }

    String? coverUrl = data.coverUrl;
    String? songUrl = data.songUrl;
    String? audioFileName = data.audioFileName;
    final audioDurationSec = data.audioDurationSec;
    final audioBitrateKbps = data.audioBitrateKbps;

    try {
      if (data.localCover != null) {
        coverUrl = await uploadContentCover(data.localCover!, id);
      }
      if (data.localAudio != null) {
        final uploaded = await uploadContentAudio(data.localAudio!, id);
        songUrl = uploaded.url;
        audioFileName = uploaded.fileName;
      }
    } catch (e) {
      return ContentSaveResult(
        errors: [FieldError('cover', e.toString())],
      );
    }

    DateTime? existingCreatedAt;
    if (!isNew) {
      final existing = await docRef.get();
      final rawCreated = existing.data()?['createdAt'];
      if (rawCreated is Timestamp) {
        existingCreatedAt = rawCreated.toDate();
      }
    }

    final item = ContentItem(
      id: id,
      title: data.title,
      artists: List<String>.from(data.artists),
      type: data.type,
      genre: data.genre.isEmpty ? null : data.genre,
      mood: data.mood.isEmpty ? null : data.mood,
      lyrics: data.lyrics.isEmpty ? null : data.lyrics,
      isrc: data.isrc.isEmpty ? null : data.isrc,
      copyright: data.copyright.isEmpty ? null : data.copyright,
      coverUrl: coverUrl,
      songUrl: songUrl,
      audioFileName: audioFileName,
      audioDurationSec: audioDurationSec,
      audioBitrateKbps: audioBitrateKbps,
      status: nextStatus,
      createdAt: existingCreatedAt ?? DateTime.now(),
      updatedAt: DateTime.now(),
    );

    final map = _isAlbumType(data.type)
        ? item.toAlbumFirestoreMap(
            status: nextStatus,
            createdAt: existingCreatedAt,
          )
        : item.toSongFirestoreMap(
            status: nextStatus,
            createdAt: existingCreatedAt,
          );

    // Preserve playCount / artistId / albumId on update.
    if (!isNew) {
      final existing = await docRef.get();
      final prev = existing.data();
      if (prev != null) {
        if (prev['playCount'] != null) map['playCount'] = prev['playCount'];
        if (prev['artistId'] != null) map['artistId'] = prev['artistId'];
        if (prev['albumId'] != null) map['albumId'] = prev['albumId'];
        if (prev['createdAt'] != null) map['createdAt'] = prev['createdAt'];
      }
    }

    await docRef.set(map, SetOptions(merge: true));

    final saved = await docRef.get();
    return ContentSaveResult(
      item: ContentItem.fromFirestore(
        saved,
        typeHint: _isAlbumType(data.type) ? ContentType.album : null,
      ),
    );
  }

  Future<void> delete(String id) async {
    final song = await _songs.doc(id).get();
    if (song.exists) {
      await _songs.doc(id).delete();
      return;
    }
    final album = await _albums.doc(id).get();
    if (album.exists) {
      await _albums.doc(id).delete();
    }
  }

  Future<void> approve(String id) async {
    await _setStatus(id, ContentStatus.approved);
  }

  Future<void> reject(String id) async {
    await _setStatus(id, ContentStatus.rejected);
  }

  Future<void> _setStatus(String id, ContentStatus status) async {
    final song = await _songs.doc(id).get();
    if (song.exists) {
      await _songs.doc(id).update({
        'status': status.firestoreValue,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      return;
    }
    final album = await _albums.doc(id).get();
    if (album.exists) {
      await _albums.doc(id).update({
        'status': status.firestoreValue,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }
  }

  /// Releases attributed to an artist stage name (UC-16).
  Future<List<ContentItem>> listByArtistStageName(String stageName) async {
    final q = stageName.trim().toLowerCase();
    if (q.isEmpty) return const [];
    final all = await _fetchAllContentItems();
    final list = all
        .where(
          (c) =>
              c.artists.any((a) => a.trim().toLowerCase() == q) ||
              c.artistsLabel.toLowerCase() == q,
        )
        .toList();
    list.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return list;
  }

  Future<List<EditorialPlaylist>> listEditorials({
    String search = '',
    EditorialBannerFilter bannerFilter = EditorialBannerFilter.all,
  }) async {
    final snap = await _editorials.get();
    var list = snap.docs.map(EditorialPlaylist.fromFirestore).toList();
    final q = AdminUserGuards.sanitizeSearch(search).toLowerCase();
    if (q.isNotEmpty) {
      list = list
          .where(
            (e) =>
                e.title.toLowerCase().contains(q) ||
                e.description.toLowerCase().contains(q),
          )
          .toList();
    }
    list = switch (bannerFilter) {
      EditorialBannerFilter.all => list,
      EditorialBannerFilter.onBanner =>
        list.where((e) => e.publicOnHomeBanner).toList(),
      EditorialBannerFilter.offBanner =>
        list.where((e) => !e.publicOnHomeBanner).toList(),
    };
    list.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return list;
  }

  Future<EditorialPlaylist?> getEditorialById(String id) async {
    final doc = await _editorials.doc(id).get();
    if (!doc.exists) return null;
    return EditorialPlaylist.fromFirestore(doc);
  }

  /// Legacy helper — first playlist (prefer [getEditorialById]).
  Future<EditorialPlaylist> getEditorial() async {
    final list = await listEditorials();
    if (list.isEmpty) {
      return EditorialPlaylist(
        id: '',
        title: '',
        description: '',
        publicOnHomeBanner: false,
        tracks: const [],
        updatedAt: DateTime.now(),
      );
    }
    return list.first;
  }

  Future<List<String>> _existingEditorialTitles({String? excludeId}) async {
    final snap = await _editorials.get();
    return snap.docs
        .where((d) => d.id != excludeId)
        .map((d) => (d.data()['title'] as String?) ?? '')
        .toList();
  }

  Future<List<FieldError>> createEditorial(
    EditorialPlaylist playlist, {
    File? localCover,
  }) async {
    final errors = ContentValidators.validateEditorial(
      title: playlist.title,
      description: playlist.description,
      publicOnHomeBanner: playlist.publicOnHomeBanner,
      hasCover: playlist.hasCover || localCover != null,
      trackCount: playlist.trackCount,
      existingTitles: await _existingEditorialTitles(),
    );
    if (errors.isNotEmpty) return errors;

    final docRef = _editorials.doc();
    String? coverUrl = playlist.coverUrl;
    try {
      if (localCover != null) {
        coverUrl = await uploadEditorialCover(localCover, docRef.id);
      }
    } catch (e) {
      return [FieldError('cover', e.toString())];
    }

    final toSave = playlist.copyWith(
      id: docRef.id,
      coverUrl: coverUrl,
      updatedAt: DateTime.now(),
    );
    await docRef.set(toSave.toFirestoreMap(isCreate: true));
    return const [];
  }

  Future<List<FieldError>> updateEditorial(
    EditorialPlaylist playlist, {
    File? localCover,
  }) async {
    final errors = ContentValidators.validateEditorial(
      title: playlist.title,
      description: playlist.description,
      publicOnHomeBanner: playlist.publicOnHomeBanner,
      hasCover: playlist.hasCover || localCover != null,
      trackCount: playlist.trackCount,
      existingTitles: await _existingEditorialTitles(excludeId: playlist.id),
    );
    if (errors.isNotEmpty) return errors;

    final docRef = _editorials.doc(playlist.id);
    final existing = await docRef.get();
    if (!existing.exists) {
      return const [FieldError('title', 'Không tìm thấy danh sách chọn lọc.')];
    }

    String? coverUrl = playlist.coverUrl;
    try {
      if (localCover != null) {
        coverUrl = await uploadEditorialCover(localCover, playlist.id);
      }
    } catch (e) {
      return [FieldError('cover', e.toString())];
    }

    final toSave = playlist.copyWith(
      coverUrl: coverUrl,
      updatedAt: DateTime.now(),
    );
    await docRef.set(toSave.toFirestoreMap(isCreate: false), SetOptions(merge: true));
    return const [];
  }

  /// Create when [playlist.id] is empty; otherwise update.
  Future<List<FieldError>> saveEditorial(
    EditorialPlaylist playlist, {
    File? localCover,
  }) async {
    if (playlist.id.trim().isEmpty) {
      return createEditorial(playlist, localCover: localCover);
    }
    return updateEditorial(playlist, localCover: localCover);
  }

  Future<void> deleteEditorial(String id) async {
    await _editorials.doc(id).delete();
  }

  Future<List<EditorialTrack>> searchSongsForEditorial(String query) async {
    final keyword = AdminUserGuards.sanitizeSearch(query).toLowerCase();
    if (keyword.isEmpty) return const [];

    final snap = await _songs.limit(300).get();
    final tracks = <EditorialTrack>[];
    for (final doc in snap.docs) {
      final data = doc.data();
      if (!ContentStatusX.isPubliclyVisible(data['status'] as String?)) {
        continue;
      }
      final title = (data['title'] as String?)?.trim() ?? '';
      final artist = (data['artist'] as String?)?.trim() ?? '';
      if (!title.toLowerCase().contains(keyword) &&
          !artist.toLowerCase().contains(keyword)) {
        continue;
      }
      tracks.add(
        EditorialTrack(
          id: doc.id,
          title: title,
          artist: artist,
          coverUrl: (data['coverUrl'] as String?)?.trim(),
        ),
      );
      if (tracks.length >= 20) break;
    }
    return tracks;
  }
}
