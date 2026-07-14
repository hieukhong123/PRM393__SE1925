import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';

enum ContentType { song, album, single, podcast }

enum ContentStatus { draft, pendingReview, approved, rejected }

enum ContentSubmitMode { draft, submitForReview }

enum ContentStatusFilter { all, draft, pending, approved, rejected }

/// Tab on Content list including Editorials (not a ContentType).
enum ContentListTab { songs, albums, singles, podcasts, editorials }

extension ContentTypeX on ContentType {
  String get label {
    switch (this) {
      case ContentType.song:
        return 'Bài hát';
      case ContentType.album:
        return 'Album';
      case ContentType.single:
        return 'Đĩa đơn';
      case ContentType.podcast:
        return 'Podcast';
    }
  }

  String get badgeLabel => label.toUpperCase();

  String get firestoreValue => name;

  static ContentType? tryParse(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    final key = raw.trim().toLowerCase();
    for (final t in ContentType.values) {
      if (t.name == key) return t;
    }
    // Album docs use AlbumModel.type "Album" / "EP" / "Single"
    if (key == 'album' || key == 'ep') return ContentType.album;
    return null;
  }
}

extension ContentStatusX on ContentStatus {
  String get badgeLabel {
    switch (this) {
      case ContentStatus.draft:
        return 'NHÁP';
      case ContentStatus.pendingReview:
        return 'CHỜ DUYỆT';
      case ContentStatus.approved:
        return 'ĐÃ DUYỆT';
      case ContentStatus.rejected:
        return 'TỪ CHỐI';
    }
  }

  String get bannerLabel {
    switch (this) {
      case ContentStatus.draft:
        return 'TRẠNG THÁI: NHÁP';
      case ContentStatus.pendingReview:
        return 'TRẠNG THÁI: CHỜ DUYỆT';
      case ContentStatus.approved:
        return 'TRẠNG THÁI: ĐÃ DUYỆT';
      case ContentStatus.rejected:
        return 'TRẠNG THÁI: TỪ CHỐI';
    }
  }

  String get firestoreValue => name;

  static ContentStatus parse(String? raw, {ContentStatus fallback = ContentStatus.approved}) {
    if (raw == null || raw.trim().isEmpty) return fallback;
    final key = raw.trim();
    for (final s in ContentStatus.values) {
      if (s.name == key) return s;
    }
    return fallback;
  }

  /// Consumer catalog: missing status (legacy) or explicit approved.
  static bool isPubliclyVisible(String? raw) {
    if (raw == null || raw.trim().isEmpty) return true;
    return raw.trim() == ContentStatus.approved.name;
  }
}

class ContentItem {
  final String id;
  final String title;
  final List<String> artists;
  final ContentType type;
  final String? genre;
  final String? mood;
  final String? lyrics;
  final String? isrc;
  final String? copyright;
  final String? coverUrl;
  final String? songUrl;
  final String? audioFileName;
  final int? audioDurationSec;
  final int? audioBitrateKbps;
  final ContentStatus status;
  final DateTime createdAt;
  final DateTime updatedAt;

  const ContentItem({
    required this.id,
    required this.title,
    required this.artists,
    required this.type,
    this.genre,
    this.mood,
    this.lyrics,
    this.isrc,
    this.copyright,
    this.coverUrl,
    this.songUrl,
    this.audioFileName,
    this.audioDurationSec,
    this.audioBitrateKbps,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
  });

  String get artistsLabel => artists.join(', ');

  ContentItem copyWith({
    String? id,
    String? title,
    List<String>? artists,
    ContentType? type,
    String? genre,
    String? mood,
    String? lyrics,
    String? isrc,
    String? copyright,
    String? coverUrl,
    String? songUrl,
    String? audioFileName,
    int? audioDurationSec,
    int? audioBitrateKbps,
    ContentStatus? status,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return ContentItem(
      id: id ?? this.id,
      title: title ?? this.title,
      artists: artists ?? this.artists,
      type: type ?? this.type,
      genre: genre ?? this.genre,
      mood: mood ?? this.mood,
      lyrics: lyrics ?? this.lyrics,
      isrc: isrc ?? this.isrc,
      copyright: copyright ?? this.copyright,
      coverUrl: coverUrl ?? this.coverUrl,
      songUrl: songUrl ?? this.songUrl,
      audioFileName: audioFileName ?? this.audioFileName,
      audioDurationSec: audioDurationSec ?? this.audioDurationSec,
      audioBitrateKbps: audioBitrateKbps ?? this.audioBitrateKbps,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  ContentFormData toFormData() {
    return ContentFormData(
      id: id,
      title: title,
      artists: List<String>.from(artists),
      type: type,
      genre: genre ?? '',
      mood: mood ?? '',
      lyrics: lyrics ?? '',
      isrc: isrc ?? '',
      copyright: copyright ?? '',
      coverUrl: coverUrl,
      songUrl: songUrl,
      audioFileName: audioFileName,
      audioDurationSec: audioDurationSec,
      audioBitrateKbps: audioBitrateKbps,
      status: status,
    );
  }

  static DateTime _readDate(dynamic raw) {
    if (raw is Timestamp) return raw.toDate();
    if (raw is DateTime) return raw;
    return DateTime.now();
  }

  static List<String> _readArtists(Map<String, dynamic> data) {
    final raw = data['artists'];
    if (raw is List) {
      return raw
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toList();
    }
    final single = (data['artist'] as String?)?.trim() ?? '';
    if (single.isEmpty) return const [];
    return single.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
  }

  /// Parse CMS item from `songs` or `albums` doc.
  factory ContentItem.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc, {
    ContentType? typeHint,
  }) {
    final data = doc.data() ?? <String, dynamic>{};
    final artists = _readArtists(data);

    ContentType type = typeHint ??
        ContentTypeX.tryParse(data['contentType'] as String?) ??
        ContentTypeX.tryParse(data['type'] as String?) ??
        ContentType.song;

    // Prefer lyricsText (CMS plain text); fall back to empty.
    final lyricsText = (data['lyricsText'] as String?)?.trim();
    String? lyrics = (lyricsText != null && lyricsText.isNotEmpty) ? lyricsText : null;

    final durationRaw = data['duration'] ?? data['audioDurationSec'];
    int? durationSec;
    if (durationRaw is int) {
      durationSec = durationRaw;
    } else if (durationRaw is double) {
      durationSec = durationRaw.round();
    }

    return ContentItem(
      id: doc.id,
      title: (data['title'] as String?)?.trim() ?? '',
      artists: artists,
      type: type,
      genre: (data['genre'] as String?)?.trim(),
      mood: (data['mood'] as String?)?.trim(),
      lyrics: lyrics,
      isrc: (data['isrc'] as String?)?.trim(),
      copyright: (data['copyright'] as String?)?.trim(),
      coverUrl: (data['coverUrl'] as String?)?.trim(),
      songUrl: (data['songUrl'] as String?)?.trim(),
      audioFileName: (data['audioFileName'] as String?)?.trim(),
      audioDurationSec: durationSec,
      audioBitrateKbps: data['audioBitrateKbps'] is int
          ? data['audioBitrateKbps'] as int
          : null,
      status: ContentStatusX.parse(data['status'] as String?),
      createdAt: _readDate(data['createdAt']),
      updatedAt: _readDate(data['updatedAt'] ?? data['createdAt']),
    );
  }

  /// Map for `songs` collection (SongModel-compatible + CMS fields).
  Map<String, dynamic> toSongFirestoreMap({
    required ContentStatus status,
    DateTime? createdAt,
  }) {
    final artistLabel = artistsLabel;
    return {
      'title': title,
      'artist': artistLabel,
      'artists': artists,
      'coverUrl': coverUrl ?? '',
      'songUrl': songUrl ?? '',
      'duration': audioDurationSec ?? 0,
      'lyrics': <Map<String, dynamic>>[],
      if (lyrics != null && lyrics!.trim().isNotEmpty) 'lyricsText': lyrics,
      'contentType': type.firestoreValue,
      'status': status.firestoreValue,
      if (genre != null && genre!.isNotEmpty) 'genre': genre,
      if (mood != null && mood!.isNotEmpty) 'mood': mood,
      if (isrc != null && isrc!.isNotEmpty) 'isrc': isrc,
      if (copyright != null && copyright!.isNotEmpty) 'copyright': copyright,
      if (audioFileName != null && audioFileName!.isNotEmpty)
        'audioFileName': audioFileName,
      if (audioBitrateKbps != null) 'audioBitrateKbps': audioBitrateKbps,
      'playCount': 0,
      'updatedAt': FieldValue.serverTimestamp(),
      if (createdAt != null)
        'createdAt': Timestamp.fromDate(createdAt)
      else
        'createdAt': FieldValue.serverTimestamp(),
    };
  }

  /// Map for `albums` collection (AlbumModel-compatible + CMS fields).
  Map<String, dynamic> toAlbumFirestoreMap({
    required ContentStatus status,
    DateTime? createdAt,
  }) {
    final artistLabel = artistsLabel;
    return {
      'title': title,
      'artist': artistLabel,
      'artists': artists,
      'coverUrl': coverUrl ?? '',
      'type': 'Album',
      'contentType': ContentType.album.firestoreValue,
      'status': status.firestoreValue,
      if (songUrl != null && songUrl!.isNotEmpty) 'songUrl': songUrl,
      if (genre != null && genre!.isNotEmpty) 'genre': genre,
      if (mood != null && mood!.isNotEmpty) 'mood': mood,
      if (isrc != null && isrc!.isNotEmpty) 'isrc': isrc,
      if (copyright != null && copyright!.isNotEmpty) 'copyright': copyright,
      if (lyrics != null && lyrics!.trim().isNotEmpty) 'lyricsText': lyrics,
      if (audioFileName != null && audioFileName!.isNotEmpty)
        'audioFileName': audioFileName,
      if (audioDurationSec != null) 'audioDurationSec': audioDurationSec,
      if (audioBitrateKbps != null) 'audioBitrateKbps': audioBitrateKbps,
      'updatedAt': FieldValue.serverTimestamp(),
      if (createdAt != null)
        'createdAt': Timestamp.fromDate(createdAt)
      else
        'createdAt': FieldValue.serverTimestamp(),
    };
  }
}

/// Mutable form state for Upload / Edit.
class ContentFormData {
  String? id;
  String title;
  List<String> artists;
  ContentType type;
  String genre;
  String mood;
  String lyrics;
  String isrc;
  String copyright;
  String? coverUrl;
  String? songUrl;
  String? audioFileName;
  int? audioDurationSec;
  int? audioBitrateKbps;
  ContentStatus? status;
  File? localCover;
  File? localAudio;

  ContentFormData({
    this.id,
    this.title = '',
    List<String>? artists,
    this.type = ContentType.song,
    this.genre = '',
    this.mood = '',
    this.lyrics = '',
    this.isrc = '',
    this.copyright = '',
    this.coverUrl,
    this.songUrl,
    this.audioFileName,
    this.audioDurationSec,
    this.audioBitrateKbps,
    this.status,
    this.localCover,
    this.localAudio,
  }) : artists = artists ?? [];

  bool get hasCover =>
      localCover != null ||
      (coverUrl != null && coverUrl!.trim().isNotEmpty);

  bool get hasAudio =>
      localAudio != null ||
      (audioFileName != null && audioFileName!.trim().isNotEmpty) ||
      (songUrl != null && songUrl!.trim().isNotEmpty);
}

/// Editorial playlist (UC-13c).
class EditorialPlaylist {
  final String id;
  final String title;
  final String description;
  final String? coverUrl;
  final bool publicOnHomeBanner;
  final List<EditorialTrack> tracks;
  final DateTime updatedAt;
  final DateTime? createdAt;

  const EditorialPlaylist({
    required this.id,
    required this.title,
    required this.description,
    this.coverUrl,
    required this.publicOnHomeBanner,
    required this.tracks,
    required this.updatedAt,
    this.createdAt,
  });

  int get trackCount => tracks.length;

  bool get hasCover => coverUrl != null && coverUrl!.trim().isNotEmpty;

  EditorialPlaylist copyWith({
    String? id,
    String? title,
    String? description,
    String? coverUrl,
    bool clearCover = false,
    bool? publicOnHomeBanner,
    List<EditorialTrack>? tracks,
    DateTime? updatedAt,
    DateTime? createdAt,
  }) {
    return EditorialPlaylist(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      coverUrl: clearCover ? null : (coverUrl ?? this.coverUrl),
      publicOnHomeBanner: publicOnHomeBanner ?? this.publicOnHomeBanner,
      tracks: tracks ?? this.tracks,
      updatedAt: updatedAt ?? this.updatedAt,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  factory EditorialPlaylist.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? <String, dynamic>{};
    final rawTracks = data['tracks'];
    final tracks = <EditorialTrack>[];
    if (rawTracks is List) {
      for (final item in rawTracks) {
        if (item is Map) {
          tracks.add(EditorialTrack.fromMap(Map<String, dynamic>.from(item)));
        }
      }
    }

    DateTime readDate(dynamic raw) {
      if (raw is Timestamp) return raw.toDate();
      if (raw is DateTime) return raw;
      return DateTime.now();
    }

    return EditorialPlaylist(
      id: doc.id,
      title: (data['title'] as String?)?.trim() ?? '',
      description: (data['description'] as String?)?.trim() ?? '',
      coverUrl: (data['coverUrl'] as String?)?.trim(),
      publicOnHomeBanner: data['publicOnHomeBanner'] == true,
      tracks: tracks,
      updatedAt: readDate(data['updatedAt'] ?? data['createdAt']),
      createdAt: data['createdAt'] != null ? readDate(data['createdAt']) : null,
    );
  }

  Map<String, dynamic> toFirestoreMap({bool isCreate = false}) {
    return {
      'title': title.trim(),
      'description': description.trim(),
      'coverUrl': coverUrl ?? '',
      'publicOnHomeBanner': publicOnHomeBanner,
      'tracks': tracks.map((t) => t.toMap()).toList(),
      'updatedAt': FieldValue.serverTimestamp(),
      if (isCreate) 'createdAt': FieldValue.serverTimestamp(),
    };
  }
}

enum EditorialBannerFilter { all, onBanner, offBanner }

class EditorialTrack {
  final String id;
  final String title;
  final String artist;
  final String? coverUrl;

  const EditorialTrack({
    required this.id,
    required this.title,
    required this.artist,
    this.coverUrl,
  });

  factory EditorialTrack.fromMap(Map<String, dynamic> map) {
    return EditorialTrack(
      id: (map['id'] as String?) ?? '',
      title: (map['title'] as String?) ?? '',
      artist: (map['artist'] as String?) ?? '',
      coverUrl: (map['coverUrl'] as String?)?.trim(),
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'title': title,
        'artist': artist,
        if (coverUrl != null && coverUrl!.isNotEmpty) 'coverUrl': coverUrl,
      };
}
