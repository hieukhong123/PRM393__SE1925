import '../models/admin_artist.dart';

/// Demo artists for UC-15/16 Admin (mock-first).
List<AdminArtist> createMockAdminArtists() {
  final now = DateTime.now();
  return [
    AdminArtist(
      id: 'a1',
      stageName: 'Midnight Synth',
      linkedUserId: 'u_art_midnight',
      linkedEmail: 'midnight@example.com',
      status: ArtistApprovalStatus.pending,
      isVerified: false,
      allowUploads: false,
      biography: '',
      avatarUrl: 'mock://avatar/midnight',
      bannerUrl: null,
      createdAt: now.subtract(const Duration(days: 2)),
      updatedAt: now.subtract(const Duration(hours: 6)),
    ),
    AdminArtist(
      id: 'a2',
      stageName: 'Alex Mercer',
      linkedUserId: 'u3',
      linkedEmail: 'alex.mercer@example.com',
      status: ArtistApprovalStatus.approved,
      isVerified: true,
      allowUploads: true,
      biography:
          "Emerging synth-pop artist from London. Blending retro 80s aesthetics with modern electronic production. Debut EP 'Neon Nights' reached top 50 in electronic charts.",
      avatarUrl: 'mock://avatar/alex',
      bannerUrl: 'mock://banner/alex',
      createdAt: now.subtract(const Duration(days: 90)),
      updatedAt: now.subtract(const Duration(days: 1)),
    ),
    AdminArtist(
      id: 'a3',
      stageName: 'DJ Shadow Fake',
      linkedUserId: 'u_art_shadow',
      linkedEmail: 'spam@bot.net',
      status: ArtistApprovalStatus.rejected,
      isVerified: false,
      allowUploads: false,
      biography: '',
      avatarUrl: null,
      bannerUrl: null,
      rejectionReason: 'Thông tin không hợp lệ / nghi spam.',
      createdAt: now.subtract(const Duration(days: 14)),
      updatedAt: now.subtract(const Duration(days: 10)),
    ),
    AdminArtist(
      id: 'a4',
      stageName: 'Luna Echo',
      linkedUserId: 'u_art_luna',
      linkedEmail: 'luna@echo-music.com',
      status: ArtistApprovalStatus.approved,
      isVerified: false,
      allowUploads: false,
      biography: 'Electronic vocalist exploring ambient pop and late-night sets.',
      avatarUrl: 'mock://avatar/luna',
      bannerUrl: 'mock://banner/luna',
      createdAt: now.subtract(const Duration(days: 45)),
      updatedAt: now.subtract(const Duration(days: 4)),
    ),
  ];
}
