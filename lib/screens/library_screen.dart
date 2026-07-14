import 'package:flutter/material.dart';
import 'package:rxdart/rxdart.dart';

import '../models/album_model.dart';
import '../models/artist_model.dart';
import '../models/playlist_model.dart';
import '../services/auth_service.dart';
import '../services/library_service.dart';
import '../utils/app_theme.dart';
import '../widgets/bottom_nav_bar.dart';
import '../widgets/library_list_tile.dart';
import '../widgets/mini_player_bar.dart';
import 'album_detail_screen.dart';
import 'artist_detail_screen.dart';
import 'create_playlist_screen.dart';
import 'home_screen.dart';
import 'playlist_detail_screen.dart';
import 'profile_screen.dart';
import 'search_screen.dart';

enum _LibraryFilter { playlist, artist, album }

enum _LibraryItemType { playlist, artist, album }

/// Đại diện chung cho 1 dòng trong Thư viện, gộp lại từ 3 nguồn dữ liệu
/// khác nhau (playlist tự tạo / nghệ sĩ đã theo dõi / album đã lưu) để có
/// thể hiển thị và sắp xếp chung theo thời gian gần đây, giống ảnh 4.
class _LibraryItem {
  final _LibraryItemType type;
  final String title;
  final String subtitle;
  final String imageUrl;
  final DateTime? sortDate;
  final PlaylistModel? playlist;
  final ArtistModel? artist;
  final AlbumModel? album;

  const _LibraryItem({
    required this.type,
    required this.title,
    required this.subtitle,
    required this.imageUrl,
    this.sortDate,
    this.playlist,
    this.artist,
    this.album,
  });
}

/// Tab "Thư viện" — hiển thị danh sách phát do người dùng tự tạo, nghệ sĩ
/// đã theo dõi, và album đã lưu, gộp chung theo thời gian gần đây (giống
/// ảnh 4). Có chip lọc theo loại nội dung ở trên.
class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key});

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  final LibraryService _libraryService = LibraryService.instance;

  _LibraryFilter? _selectedFilter;
  bool _isGridView = false;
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

  Future<void> _openProfile() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const ProfileScreen()),
    );
    await _loadPhotoUrl();
  }

  void _openCreatePlaylist() {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CreatePlaylistScreen(), fullscreenDialog: true));
  }

  void _onBottomNavTap(int index) {
    if (index == 2) return; // đang ở đúng tab Thư viện rồi

    if (index == 0) {
      if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      } else {
        Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const HomeScreen()));
      }
      return;
    }
    if (index == 1) {
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SearchScreen()));
      return;
    }
    // index == 3: Tạo
    _openCreatePlaylist();
  }

  Stream<List<_LibraryItem>> get _combinedLibraryStream {
    final uid = _uid;
    if (uid == null) return Stream.value(const []);

    return Rx.combineLatest3<List<PlaylistModel>, List<ArtistModel>, List<AlbumModel>, List<_LibraryItem>>(
      _libraryService.userPlaylistsStream(uid),
      _libraryService.followedArtistsStream(uid),
      _libraryService.savedAlbumsStream(uid),
      (playlists, artists, albums) {
        final items = <_LibraryItem>[
          ...playlists.map((p) => _LibraryItem(
                type: _LibraryItemType.playlist,
                title: p.title,
                subtitle: 'Danh sách phát • ${p.ownerName}',
                imageUrl: p.coverUrl,
                sortDate: p.createdAt,
                playlist: p,
              )),
          ...artists.map((a) => _LibraryItem(
                type: _LibraryItemType.artist,
                title: a.name,
                subtitle: 'Nghệ sĩ',
                imageUrl: a.avatarUrl,
                artist: a,
              )),
          ...albums.map((al) => _LibraryItem(
                type: _LibraryItemType.album,
                title: al.title,
                subtitle: '${al.type} • ${al.artist}',
                imageUrl: al.coverUrl,
                sortDate: al.releaseDate,
                album: al,
              )),
        ];
        items.sort((a, b) {
          if (a.sortDate == null && b.sortDate == null) return 0;
          if (a.sortDate == null) return 1;
          if (b.sortDate == null) return -1;
          return b.sortDate!.compareTo(a.sortDate!);
        });
        return items;
      },
    );
  }

  List<_LibraryItem> _applyFilter(List<_LibraryItem> items) {
    if (_selectedFilter == null) return items;
    final wantedType = switch (_selectedFilter!) {
      _LibraryFilter.playlist => _LibraryItemType.playlist,
      _LibraryFilter.artist => _LibraryItemType.artist,
      _LibraryFilter.album => _LibraryItemType.album,
    };
    return items.where((item) => item.type == wantedType).toList();
  }

  void _openItem(_LibraryItem item) {
    switch (item.type) {
      case _LibraryItemType.playlist:
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => PlaylistDetailScreen(playlist: item.playlist!)));
        return;
      case _LibraryItemType.artist:
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => ArtistDetailScreen(artist: item.artist!)));
        return;
      case _LibraryItemType.album:
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => AlbumDetailScreen(album: item.album!)));
        return;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const MiniPlayerBar(),
          BottomNavBar(currentIndex: 2, onTap: _onBottomNavTap),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            _buildTopBar(),
            const SizedBox(height: 12),
            _buildFilterRow(),
            const SizedBox(height: 8),
            _buildSortRow(),
            Expanded(child: _buildLibraryList()),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          GestureDetector(
            onTap: _openProfile,
            child: CircleAvatar(
              radius: 16,
              backgroundColor: AppColors.primaryGreen,
              backgroundImage:
                  _photoUrl != null ? NetworkImage(_photoUrl!) : null,
              child: _photoUrl == null
                  ? Text(
                      _avatarLetter,
                      style: const TextStyle(
                        color: Colors.black,
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    )
                  : null,
            ),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Text('Thư viện', style: TextStyle(color: AppColors.textPrimary, fontSize: 24, fontWeight: FontWeight.w800)),
          ),
          IconButton(
            icon: const Icon(Icons.search, color: AppColors.textPrimary),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SearchScreen())),
          ),
          IconButton(
            icon: const Icon(Icons.add, color: AppColors.textPrimary),
            onPressed: _openCreatePlaylist,
          ),
        ],
      ),
    );
  }

  Widget _buildFilterRow() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          _buildFilterChip('Danh sách phát', _LibraryFilter.playlist),
          const SizedBox(width: 8),
          _buildFilterChip('Nghệ sĩ', _LibraryFilter.artist),
          const SizedBox(width: 8),
          _buildFilterChip('Album', _LibraryFilter.album),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String label, _LibraryFilter value) {
    final isSelected = _selectedFilter == value;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (_) => setState(() => _selectedFilter = isSelected ? null : value),
      showCheckmark: false,
      labelStyle: TextStyle(
        color: isSelected ? Colors.black : AppColors.textPrimary,
        fontWeight: FontWeight.w700,
        fontSize: 13,
      ),
      backgroundColor: AppColors.surface,
      selectedColor: AppColors.primaryGreen,
      shape: StadiumBorder(side: BorderSide(color: isSelected ? AppColors.primaryGreen : AppColors.border)),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
    );
  }

  Widget _buildSortRow() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          const Icon(Icons.swap_vert, color: AppColors.textPrimary, size: 18),
          const SizedBox(width: 6),
          const Text('Gần đây', style: AppTextStyles.label),
          const Spacer(),
          IconButton(
            icon: Icon(_isGridView ? Icons.view_list : Icons.grid_view, color: AppColors.textPrimary, size: 20),
            onPressed: () => setState(() => _isGridView = !_isGridView),
          ),
        ],
      ),
    );
  }

  Widget _buildLibraryList() {
    return StreamBuilder<List<_LibraryItem>>(
      stream: _combinedLibraryStream,
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator(color: AppColors.primaryGreen));
        }
        final items = _applyFilter(snapshot.data!);
        if (items.isEmpty) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 24),
              child: Text(
                'Thư viện của bạn còn trống.\nTạo danh sách phát hoặc theo dõi nghệ sĩ để bắt đầu.',
                style: AppTextStyles.subtitle,
                textAlign: TextAlign.center,
              ),
            ),
          );
        }

        if (_isGridView) {
          return GridView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: items.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 16,
              crossAxisSpacing: 16,
              childAspectRatio: 0.8,
            ),
            itemBuilder: (context, index) {
              final item = items[index];
              return _buildGridTile(item);
            },
          );
        }

        return ListView.builder(
          itemCount: items.length,
          itemBuilder: (context, index) {
            final item = items[index];
            return LibraryListTile(
              title: item.title,
              subtitle: item.subtitle,
              imageUrl: item.imageUrl,
              isCircle: item.type == _LibraryItemType.artist,
              placeholderIcon: item.type == _LibraryItemType.artist ? Icons.person : Icons.music_note,
              onTap: () => _openItem(item),
            );
          },
        );
      },
    );
  }

  Widget _buildGridTile(_LibraryItem item) {
    final image = item.imageUrl.isEmpty
        ? Container(
            color: AppColors.surface,
            child: Icon(
              item.type == _LibraryItemType.artist ? Icons.person : Icons.music_note,
              color: AppColors.textSecondary,
            ),
          )
        : Image.network(
            item.imageUrl,
            fit: BoxFit.cover,
            errorBuilder: (context, error, stack) => Container(
              color: AppColors.surface,
              child: const Icon(Icons.music_note, color: AppColors.textSecondary),
            ),
          );

    return GestureDetector(
      onTap: () => _openItem(item),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: AspectRatio(
              aspectRatio: 1,
              child: item.type == _LibraryItemType.artist
                  ? ClipOval(child: image)
                  : ClipRRect(borderRadius: BorderRadius.circular(6), child: image),
            ),
          ),
          const SizedBox(height: 6),
          Text(item.title, style: AppTextStyles.label, maxLines: 1, overflow: TextOverflow.ellipsis),
          Text(item.subtitle, style: AppTextStyles.subtitle, maxLines: 1, overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }
}
