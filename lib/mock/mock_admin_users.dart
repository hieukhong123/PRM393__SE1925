import '../models/app_user.dart';
import '../models/playlist_model.dart';
import '../models/song_model.dart';

class MockRecentTrack {
  final String title;
  final String artist;
  final String? coverUrl;
  final SongModel? song;

  const MockRecentTrack({
    required this.title,
    required this.artist,
    this.coverUrl,
    this.song,
  });
}

class MockPlaylistCard {
  final String name;
  final int trackCount;
  final String? coverUrl;
  final PlaylistModel? playlist;

  const MockPlaylistCard({
    required this.name,
    required this.trackCount,
    this.coverUrl,
    this.playlist,
  });
}

/// Demo users for UC-11/12 Admin (mock-first until Firestore/admin APIs).
List<AppUser> createMockAdminUsers() {
  final now = DateTime.now();
  return [
    AppUser(
      uid: 'u1',
      email: 'sarah.jenkins@email.com',
      username: 'sarah.jenkins',
      photoUrl:
          'https://avatar.imagik.app/_next/image?url=%2Fimages%2Favatar.webp&w=3840&q=75',
      role: 'artist',
      isBanned: false,
      createdAt: now.subtract(const Duration(days: 120)),
      lastLoginAt: now.subtract(const Duration(hours: 5)),
      gender: 'Female',
      phone: '+1 555-0199',
      dateOfBirth: DateTime(1990, 3, 22),
      country: 'United States',
    ),
    AppUser(
      uid: 'u2',
      email: 'michael.admin@novamusic.com',
      username: 'michael_admin',
      photoUrl: null,
      role: 'admin',
      isBanned: false,
      createdAt: now.subtract(const Duration(days: 200)),
      lastLoginAt: now.subtract(const Duration(minutes: 30)),
      gender: 'Male',
      phone: '+1 555-0100',
      dateOfBirth: DateTime(1985, 8, 10),
      country: 'United States',
    ),
    AppUser(
      uid: 'u3',
      email: 'alex.mercer@example.com',
      username: 'alex.mercer',
      photoUrl: null,
      role: 'artist',
      isBanned: false,
      createdAt: DateTime(2025, 1, 12),
      lastLoginAt: now.subtract(const Duration(hours: 2)),
      gender: 'Male',
      phone: '+1 555-0123',
      dateOfBirth: DateTime(1992, 5, 14),
      country: 'United States',
    ),
    AppUser(
      uid: 'u4',
      email: 'dj.shadow.fake@spam.com',
      username: 'dj_shadow_fake',
      photoUrl: null,
      role: 'user',
      isBanned: true,
      createdAt: now.subtract(const Duration(days: 30)),
      lastLoginAt: now.subtract(const Duration(days: 31)),
      gender: 'Male',
      phone: '+1 555-0999',
      dateOfBirth: DateTime(1988, 11, 3),
      country: 'Canada',
    ),
    AppUser(
      uid: 'u5',
      email: 'luna.beats@email.com',
      username: 'luna_beats',
      photoUrl: null,
      role: 'artist',
      isBanned: false,
      createdAt: now.subtract(const Duration(days: 90)),
      lastLoginAt: now.subtract(const Duration(hours: 12)),
      gender: 'Female',
      phone: '+44 20 7946 0958',
      dateOfBirth: DateTime(1995, 7, 1),
      country: 'United Kingdom',
    ),
    AppUser(
      uid: 'u_art_midnight',
      email: 'midnight@example.com',
      username: 'midnight_synth',
      photoUrl: null,
      role: 'user',
      isBanned: false,
      createdAt: now.subtract(const Duration(days: 10)),
      lastLoginAt: now.subtract(const Duration(hours: 8)),
      gender: 'Male',
      country: 'United Kingdom',
    ),
    AppUser(
      uid: 'u_art_shadow',
      email: 'spam@bot.net',
      username: 'dj_shadow_fake_app',
      photoUrl: null,
      role: 'user',
      isBanned: false,
      createdAt: now.subtract(const Duration(days: 20)),
      lastLoginAt: now.subtract(const Duration(days: 18)),
      gender: 'Male',
      country: 'Canada',
    ),
    AppUser(
      uid: 'u_art_luna',
      email: 'luna@echo-music.com',
      username: 'luna_echo',
      photoUrl: null,
      role: 'artist',
      isBanned: false,
      createdAt: now.subtract(const Duration(days: 50)),
      lastLoginAt: now.subtract(const Duration(days: 2)),
      gender: 'Female',
      country: 'United Kingdom',
    ),
    AppUser(
      uid: 'u6',
      email: 'tom.listener@email.com',
      username: 'tom_listener',
      photoUrl: null,
      role: 'user',
      isBanned: false,
      createdAt: now.subtract(const Duration(days: 14)),
      lastLoginAt: now.subtract(const Duration(days: 1)),
      gender: 'Male',
      phone: '+1 555-0144',
      dateOfBirth: DateTime(2000, 2, 18),
      country: 'United States',
    ),
    AppUser(
      uid: 'u7',
      email: 'banned.artist@email.com',
      username: 'ghost_producer',
      photoUrl: null,
      role: 'artist',
      isBanned: true,
      createdAt: now.subtract(const Duration(days: 60)),
      lastLoginAt: now.subtract(const Duration(days: 45)),
      gender: 'Non-binary',
      phone: '+1 555-0777',
      dateOfBirth: DateTime(1993, 9, 9),
      country: 'Germany',
    ),
    AppUser(
      uid: 'u8',
      email: 'priya.nair@email.com',
      username: 'priya_n',
      photoUrl: null,
      role: 'user',
      isBanned: false,
      createdAt: now.subtract(const Duration(days: 7)),
      lastLoginAt: now.subtract(const Duration(hours: 6)),
      gender: 'Female',
      phone: '+91 98765 43210',
      dateOfBirth: DateTime(1998, 12, 5),
      country: 'India',
    ),
    AppUser(
      uid: 'u9',
      email: 'ops.lead@novamusic.com',
      username: 'ops_lead',
      photoUrl: null,
      role: 'admin',
      isBanned: false,
      createdAt: now.subtract(const Duration(days: 300)),
      lastLoginAt: now.subtract(const Duration(hours: 1)),
      gender: 'Female',
      phone: '+1 555-0200',
      dateOfBirth: DateTime(1987, 4, 25),
      country: 'United States',
    ),
    AppUser(
      uid: 'u10',
      email: 'spam.bot99@mail.com',
      username: 'spam_bot99',
      photoUrl: null,
      role: 'user',
      isBanned: true,
      createdAt: now.subtract(const Duration(days: 3)),
      lastLoginAt: now.subtract(const Duration(days: 2)),
      gender: 'Unknown',
      phone: '+1 555-0000',
      dateOfBirth: DateTime(2005, 1, 1),
      country: 'Unknown',
    ),
  ];
}

List<MockRecentTrack> mockRecentlyPlayedFor(String uid) {
  if (uid == 'u3') {
    return const [
      MockRecentTrack(title: 'Midnight Synthesia', artist: 'Alex Mercer'),
      MockRecentTrack(title: 'Echoes in the Code', artist: 'Alex Mercer'),
      MockRecentTrack(title: 'System Overload', artist: 'Binary Dreams'),
      MockRecentTrack(title: 'Null Pointer', artist: 'Binary Dreams'),
    ];
  }
  return const [
    MockRecentTrack(title: 'Neon Pulse', artist: 'Nova Collective'),
    MockRecentTrack(title: 'Static Rain', artist: 'Echo Lane'),
  ];
}

List<MockPlaylistCard> mockPlaylistsFor(String uid) {
  if (uid == 'u3') {
    return const [
      MockPlaylistCard(name: 'Deep Focus', trackCount: 42),
      MockPlaylistCard(name: 'Synthwave Drive', trackCount: 18),
    ];
  }
  return const [
    MockPlaylistCard(name: 'Favorites', trackCount: 12),
    MockPlaylistCard(name: 'Chill Mix', trackCount: 24),
  ];
}
