import 'package:cloud_firestore/cloud_firestore.dart';

import '../mock/mock_admin_users.dart';
import '../models/app_user.dart';
import '../models/playlist_model.dart';
import '../models/song_model.dart';

/// Filter chips on UC-11 Users admin screen.
enum AdminUserFilter { all, active, banned, user, artist, admin }

/// Result of a paginated list query.
class AdminUserListResult {
  final List<AppUser> users;
  final bool hasMore;

  const AdminUserListResult({required this.users, required this.hasMore});
}

/// Admin user operations backed by Firestore `users` collection (UC-11 / UC-12).
class AdminUserService {
  AdminUserService._internal();

  static final AdminUserService instance = AdminUserService._internal();

  final FirebaseFirestore _db = FirebaseFirestore.instance;
  CollectionReference<Map<String, dynamic>> get _users =>
      _db.collection('users');

  AppUser _fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? <String, dynamic>{};
    data.putIfAbsent('uid', () => doc.id);
    return AppUser.fromMap(data);
  }

  List<AppUser> _applyFilters({
    required List<AppUser> users,
    required String search,
    required AdminUserFilter filter,
  }) {
    final q = search.trim().toLowerCase();
    return users.where((u) {
      final matchesSearch = q.isEmpty ||
          u.username.toLowerCase().contains(q) ||
          u.email.toLowerCase().contains(q);

      final matchesFilter = switch (filter) {
        AdminUserFilter.all => true,
        AdminUserFilter.active => !u.isBanned,
        AdminUserFilter.banned => u.isBanned,
        AdminUserFilter.user => u.role == 'user',
        AdminUserFilter.artist => u.role == 'artist',
        AdminUserFilter.admin => u.role == 'admin',
      };

      return matchesSearch && matchesFilter;
    }).toList();
  }

  Future<AdminUserListResult> listUsers({
    String search = '',
    AdminUserFilter filter = AdminUserFilter.all,
    int limit = 5,
    int offset = 0,
  }) async {
    final snap = await _users.get();
    var users = snap.docs.map(_fromDoc).toList();
    users.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final filtered = _applyFilters(
      users: users,
      search: search,
      filter: filter,
    );
    final end = (offset + limit).clamp(0, filtered.length);
    final page = filtered.sublist(offset.clamp(0, filtered.length), end);
    return AdminUserListResult(
      users: page,
      hasMore: end < filtered.length,
    );
  }

  Future<AppUser?> getById(String uid) async {
    final doc = await _users.doc(uid).get();
    if (!doc.exists) return null;
    return _fromDoc(doc);
  }

  Future<void> banUser(String uid) async {
    await _users.doc(uid).update({'isBanned': true});
  }

  Future<void> unbanUser(String uid) async {
    await _users.doc(uid).update({'isBanned': false});
  }

  /// Returns the new role on success, or null if change is not allowed.
  Future<String?> changeRole(String uid, String newRole) async {
    if (newRole != 'user' && newRole != 'admin') return null;

    final current = await getById(uid);
    if (current == null) return null;
    if (current.role == 'artist') return null;
    if (current.role == newRole) return newRole;

    await _users.doc(uid).update({'role': newRole});
    return newRole;
  }

  /// Used by Artists (UC-15) after Approve.
  Future<bool> grantArtistRole(String uid) async {
    final current = await getById(uid);
    if (current == null || current.isBanned) return false;
    await _users.doc(uid).update({'role': 'artist'});
    return true;
  }

  Future<bool> revokeArtistRole(String uid) async {
    final current = await getById(uid);
    if (current == null || current.role != 'artist') return false;
    await _users.doc(uid).update({'role': 'user'});
    return true;
  }

  Future<List<MockRecentTrack>> getRecentlyPlayed(String uid) async {
    try {
      final snap = await _users
          .doc(uid)
          .collection('recently_played')
          .orderBy('playedAt', descending: true)
          .limit(10)
          .get();
      return snap.docs.map((doc) {
        final song = SongModel.fromFirestore(doc);
        return MockRecentTrack(
          title: song.title,
          artist: song.artist,
          coverUrl: song.coverUrl.isEmpty ? null : song.coverUrl,
          song: song,
        );
      }).toList();
    } catch (_) {
      return const [];
    }
  }

  Future<List<MockPlaylistCard>> getPlaylists(String uid) async {
    try {
      final snap = await _users
          .doc(uid)
          .collection('playlists')
          .orderBy('createdAt', descending: true)
          .limit(20)
          .get();
      return snap.docs.map((doc) {
        final pl = PlaylistModel.fromFirestore(doc);
        return MockPlaylistCard(
          name: pl.title,
          trackCount: pl.songCount,
          coverUrl: pl.coverUrl.isEmpty ? null : pl.coverUrl,
          playlist: pl,
        );
      }).toList();
    } catch (_) {
      return const [];
    }
  }

}
