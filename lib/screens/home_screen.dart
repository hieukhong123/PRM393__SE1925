import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../models/album_model.dart';
import '../models/artist_model.dart';
import '../models/content_item.dart';
import '../models/song_model.dart';
import '../services/artist_service.dart';
import '../services/audio_player_service.dart';
import '../services/auth_service.dart';
import '../services/home_service.dart';
import '../utils/app_theme.dart';
import '../widgets/album_card.dart';
import '../widgets/artist_circle_card.dart';
import '../widgets/bottom_nav_bar.dart';
import '../widgets/mini_player_bar.dart';
import '../widgets/recent_track_tile.dart';
import '../widgets/song_grid_card.dart';
import 'album_detail_screen.dart';
import 'artist_detail_screen.dart';
import 'create_playlist_screen.dart';
import 'library_screen.dart';
import 'player_screen.dart';
import 'profile_screen.dart';
import 'search_screen.dart';

enum _HomeFilter { all, music }

/// Trang chủ (Home) — hiển thị:
/// - Thanh trên cùng: avatar user (bấm vào mở Hồ sơ/Tài khoản) + bộ lọc
///   "Tất cả / Nhạc"
/// - "Nội dung bạn hay nghe gần đây": danh sách dọc các bài hát gần đây
/// - "Album và đĩa đơn nổi tiếng": card cuộn ngang
/// - "Tất cả bài hát": lưới toàn bộ bài hát từ collection `songs`
/// - "Gần đây": lưới ảnh nhỏ cuộn ngang + nút "Hiện tất cả"
/// - Thanh điều hướng dưới cùng (4 tab: Trang chủ/Tìm kiếm/Thư viện/Tạo)
///
/// Toàn bộ dữ liệu lấy qua Stream từ [HomeService], không tự query
/// Firestore trực tiếp trong widget (giữ đúng Clean Architecture).
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final HomeService _homeService = HomeService.instance;
  final ArtistService _artistService = ArtistService.instance;
  final AudioPlayerService _audioService = AudioPlayerService.instance;

  _HomeFilter _selectedFilter = _HomeFilter.all;
  int _bottomNavIndex = 0;
  String? _photoUrl;

  String? get _uid => AuthService.instance.currentUser?.uid;

  String get _avatarLetter {
    final user = AuthService.instance.currentUser;
    final name = user?.displayName ?? user?.email ?? 'K';
    return name.isNotEmpty ? name[0].toUpperCase() : 'K';
  }

  @override
  void initState() {
    super.initState();
    _loadPhotoUrl();
  }

  /// Ưu tiên Firestore `photoUrl` (Cloudinary / Storage), fallback Auth.
  Future<void> _loadPhotoUrl() async {
    final authUrl = AuthService.instance.currentUser?.photoURL;
    final appUser = await AuthService.instance.fetchAppUser();
    if (!mounted) return;
    final firestoreUrl = appUser?.photoUrl;
    setState(() {
      _photoUrl = (firestoreUrl != null && firestoreUrl.isNotEmpty)
          ? firestoreUrl
          : (authUrl != null && authUrl.isNotEmpty ? authUrl : null);
    });
  }

  /// Bấm vào 1 bài hát: nạp toàn bộ list hiện tại vào hàng đợi phát nhạc,
  /// ghi lại lịch sử "đã nghe", rồi mở Player Screen.
  Future<void> _playSong(List<SongModel> queue, int index) async {
    await _audioService.loadQueue(queue, initialIndex: index);
    final uid = _uid;
    if (uid != null) {
      await _homeService.markSongAsPlayed(uid, queue[index]);
    }
    if (!mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const PlayerScreen()),
    );
  }

  void _onBottomNavTap(int index) {
    if (index == 0) {
      setState(() => _bottomNavIndex = index);
      return;
    }
    if (index == 1) {
      // Không cần setState đổi _bottomNavIndex vì Search Screen mở dạng
      // trang riêng (push) rồi quay lại Trang chủ khi bấm back.
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const SearchScreen()),
      );
      return;
    }
    if (index == 2) {
      // Thư viện cũng mở dạng trang riêng, tự quản lý currentIndex = 2
      // trên BottomNavBar của chính nó.
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const LibraryScreen()),
      );
      return;
    }
    // index == 3: Tạo danh sách phát -> mở dạng fullscreen dialog (giống
    // ảnh mẫu, không có thanh điều hướng dưới ở màn hình này).
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const CreatePlaylistScreen(), fullscreenDialog: true),
    );
  }

  Future<void> _openProfile() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const ProfileScreen()),
    );
    await _loadPhotoUrl();
  }

  @override
  Widget build(BuildContext context) {
    final uid = _uid;

    return Scaffold(
      backgroundColor: AppColors.background,
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const MiniPlayerBar(),
          BottomNavBar(
            currentIndex: _bottomNavIndex,
            onTap: _onBottomNavTap,
          ),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          color: AppColors.primaryGreen,
          backgroundColor: AppColors.surface,
          onRefresh: () async => setState(() {}),
          child: ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              _buildTopBar(),
              const SizedBox(height: 20),
              if (_selectedFilter == _HomeFilter.music) ...[
                // Tab "Nhạc" -> CHỈ hiện danh sách toàn bộ bài hát, không
                // hiện các section khác (nghe gần đây / album / gần đây).
                _buildAllSongsGrid(),
              ] else ...[
                _buildSectionTitle('Nội dung bạn hay nghe gần đây'),
                const SizedBox(height: 8),
                _buildRecentlyPlayedList(uid),
                _buildEditorialBannerSection(),
                const SizedBox(height: 28),
                _buildSectionTitle('Nghệ sĩ phổ biến'),
                const SizedBox(height: 12),
                _buildPopularArtistsRow(),
                const SizedBox(height: 28),
                _buildSectionTitle('Album và đĩa đơn nổi tiếng'),
                const SizedBox(height: 12),
                _buildFeaturedAlbumsRow(),
                const SizedBox(height: 28),
                _buildSectionTitle('Tất cả bài hát'),
                const SizedBox(height: 12),
                _buildAllSongsGrid(),
                const SizedBox(height: 28),
                _buildSectionTitle('Gần đây', trailing: 'Hiện tất cả'),
                const SizedBox(height: 12),
                _buildRecentGridRow(uid),
              ],
            ],
          ),
        ),
      ),
    );
  }

  // --------------------------- THANH TRÊN CÙNG ---------------------------

  Widget _buildTopBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          GestureDetector(
            onTap: _openProfile,
            child: CircleAvatar(
              radius: 18,
              backgroundColor: AppColors.primaryGreen,
              backgroundImage:
                  _photoUrl != null ? NetworkImage(_photoUrl!) : null,
              child: _photoUrl == null
                  ? Text(
                      _avatarLetter,
                      style: const TextStyle(
                        color: Colors.black,
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    )
                  : null,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _buildFilterChip('Tất cả', _HomeFilter.all),
                  const SizedBox(width: 8),
                  _buildFilterChip('Nhạc', _HomeFilter.music),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String label, _HomeFilter value) {
    final isSelected = _selectedFilter == value;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (_) => setState(() => _selectedFilter = value),
      showCheckmark: false,
      labelStyle: TextStyle(
        color: isSelected ? Colors.black : AppColors.textPrimary,
        fontWeight: FontWeight.w700,
        fontSize: 14,
      ),
      backgroundColor: AppColors.surface,
      selectedColor: AppColors.primaryGreen,
      shape: StadiumBorder(
        side: BorderSide(color: isSelected ? AppColors.primaryGreen : AppColors.border),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
    );
  }

  Widget _buildSectionTitle(String title, {String? trailing}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(title, style: AppTextStyles.heading.copyWith(fontSize: 20)),
          if (trailing != null)
            TextButton(
              onPressed: () {},
              style: TextButton.styleFrom(padding: EdgeInsets.zero),
              child: Text(trailing, style: AppTextStyles.link.copyWith(color: AppColors.textSecondary)),
            ),
        ],
      ),
    );
  }

  // ------------------- EDITORIAL HOME BANNER (UC-13c) -------------------

  Widget _buildEditorialBannerSection() {
    return StreamBuilder<List<EditorialPlaylist>>(
      stream: _homeService.homeBannerEditorialsStream(),
      builder: (context, snapshot) {
        if (!snapshot.hasData || snapshot.data!.isEmpty) {
          return const SizedBox.shrink();
        }
        final editorials = snapshot.data!;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 28),
            _buildSectionTitle('Danh sách chọn lọc'),
            const SizedBox(height: 12),
            SizedBox(
              height: 168,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: editorials.length,
                separatorBuilder: (_, __) => const SizedBox(width: 12),
                itemBuilder: (context, index) {
                  final editorial = editorials[index];
                  return _EditorialBannerCard(
                    editorial: editorial,
                    onTap: () => _openEditorialSheet(editorial),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _openEditorialSheet(EditorialPlaylist editorial) async {
    final ids = editorial.tracks.map((t) => t.id).toList();
    final songs = await _homeService.songsByIds(ids);
    if (!mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  editorial.title,
                  style: AppTextStyles.heading.copyWith(fontSize: 18),
                ),
                if (editorial.description.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    editorial.description,
                    style: AppTextStyles.subtitle,
                  ),
                ],
                const SizedBox(height: 16),
                if (songs.isEmpty)
                  const Text(
                    'Chưa có bài hát khả dụng trong playlist này.',
                    style: AppTextStyles.subtitle,
                  )
                else
                  Flexible(
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: songs.length,
                      itemBuilder: (_, i) {
                        final song = songs[i];
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: song.coverUrl.isNotEmpty
                                ? CachedNetworkImage(
                                    imageUrl: song.coverUrl,
                                    width: 48,
                                    height: 48,
                                    fit: BoxFit.cover,
                                  )
                                : Container(
                                    width: 48,
                                    height: 48,
                                    color: AppColors.border,
                                    child: const Icon(Icons.music_note),
                                  ),
                          ),
                          title: Text(
                            song.title,
                            style: const TextStyle(
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          subtitle: Text(
                            song.artist,
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                            ),
                          ),
                          onTap: () {
                            Navigator.of(ctx).pop();
                            _playSong(songs, i);
                          },
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ------------------- NỘI DUNG BẠN HAY NGHE GẦN ĐÂY -------------------

  Widget _buildRecentlyPlayedList(String? uid) {
    if (uid == null) return const SizedBox.shrink();

    return StreamBuilder<List<SongModel>>(
      stream: _homeService.recentlyPlayedStream(uid),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Center(child: CircularProgressIndicator(color: AppColors.primaryGreen)),
          );
        }
        final songs = snapshot.data!;
        if (songs.isEmpty) {
          return const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Text('Bạn chưa nghe bài hát nào gần đây', style: AppTextStyles.subtitle),
          );
        }
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            children: List.generate(songs.length, (index) {
              return RecentTrackTile(
                song: songs[index],
                onTap: () => _playSong(songs, index),
                onMoreTap: () {},
              );
            }),
          ),
        );
      },
    );
  }

  // ------------------------------- NGHỆ SĨ PHỔ BIẾN -------------------------------

  Widget _buildPopularArtistsRow() {
    return SizedBox(
      height: 150,
      child: StreamBuilder<List<ArtistModel>>(
        stream: _artistService.popularArtistsStream(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator(color: AppColors.primaryGreen));
          }
          final artists = snapshot.data!;
          if (artists.isEmpty) {
            return const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Text('Chưa có nghệ sĩ nào', style: AppTextStyles.subtitle),
            );
          }
          return ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: artists.length,
            separatorBuilder: (context, index) => const SizedBox(width: 16),
            itemBuilder: (context, index) {
              final artist = artists[index];
              return ArtistCircleCard(
                artist: artist,
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => ArtistDetailScreen(artist: artist)),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }

  // ------------------- ALBUM VÀ ĐĨA ĐƠN NỔI TIẾNG -------------------

  Widget _buildFeaturedAlbumsRow() {
    return SizedBox(
      height: 240,
      child: StreamBuilder<List<AlbumModel>>(
        stream: _homeService.featuredAlbumsStream(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator(color: AppColors.primaryGreen));
          }
          final albums = snapshot.data!;
          if (albums.isEmpty) {
            return const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Text('Chưa có album nào', style: AppTextStyles.subtitle),
            );
          }
          return ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: albums.length,
            separatorBuilder: (context, index) => const SizedBox(width: 16),
            itemBuilder: (context, index) {
              final album = albums[index];
              return AlbumCard(
                album: album,
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => AlbumDetailScreen(album: album)),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }

  // ------------------------------- TẤT CẢ BÀI HÁT -------------------------------

  /// Lưới toàn bộ bài hát lấy từ collection `songs`. Hiển thị khi filter
  /// đang chọn là "Tất cả" hoặc "Nhạc" — vì đã bỏ tab "Podcast" nên thực
  /// chất 2 filter còn lại đều hiển thị cùng 1 nguồn dữ liệu nhạc, giữ lại
  /// state `_selectedFilter` để dễ mở rộng sau này (ví dụ thêm lại Podcast
  /// hoặc thêm filter khác mà không cần đổi cấu trúc).
  Widget _buildAllSongsGrid() {
    return StreamBuilder<List<SongModel>>(
      stream: _homeService.allSongsStream(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Center(child: CircularProgressIndicator(color: AppColors.primaryGreen)),
          );
        }
        final songs = snapshot.data!;
        if (songs.isEmpty) {
          return const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Text('Chưa có bài hát nào trong thư viện', style: AppTextStyles.subtitle),
          );
        }
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: songs.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 16,
              crossAxisSpacing: 16,
              childAspectRatio: 0.72,
            ),
            itemBuilder: (context, index) {
              return SongGridCard(
                song: songs[index],
                onTap: () => _playSong(songs, index),
              );
            },
          ),
        );
      },
    );
  }

  // ------------------------------- GẦN ĐÂY -------------------------------

  Widget _buildRecentGridRow(String? uid) {
    if (uid == null) return const SizedBox.shrink();

    return SizedBox(
      height: 120,
      child: StreamBuilder<List<SongModel>>(
        stream: _homeService.recentlyPlayedStream(uid, limit: 8),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator(color: AppColors.primaryGreen));
          }
          final songs = snapshot.data!;
          if (songs.isEmpty) {
            return const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Text('Chưa có nội dung gần đây', style: AppTextStyles.subtitle),
            );
          }
          return ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: songs.length,
            separatorBuilder: (context, index) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final song = songs[index];
              return GestureDetector(
                onTap: () => _playSong(songs, index),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.network(
                    song.coverUrl,
                    width: 120,
                    height: 120,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stack) => Container(
                      width: 120,
                      height: 120,
                      color: AppColors.surface,
                      child: const Icon(Icons.music_note, color: AppColors.textSecondary),
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _EditorialBannerCard extends StatelessWidget {
  const _EditorialBannerCard({
    required this.editorial,
    required this.onTap,
  });

  final EditorialPlaylist editorial;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cover = editorial.coverUrl;
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: 280,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: cover != null &&
                        cover.isNotEmpty &&
                        (cover.startsWith('http://') ||
                            cover.startsWith('https://'))
                    ? CachedNetworkImage(
                        imageUrl: cover,
                        width: double.infinity,
                        fit: BoxFit.cover,
                        errorWidget: (_, __, ___) => Container(
                          color: AppColors.surface,
                          child: const Icon(
                            Icons.queue_music,
                            color: AppColors.textSecondary,
                            size: 40,
                          ),
                        ),
                      )
                    : Container(
                        width: double.infinity,
                        color: AppColors.surface,
                        child: const Icon(
                          Icons.queue_music,
                          color: AppColors.textSecondary,
                          size: 40,
                        ),
                      ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              editorial.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w700,
                fontSize: 14,
              ),
            ),
            if (editorial.description.isNotEmpty)
              Text(
                editorial.description,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
