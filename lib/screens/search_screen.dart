import 'dart:async';

import 'package:flutter/material.dart';

import '../models/song_model.dart';
import '../services/audio_player_service.dart';
import '../services/auth_service.dart';
import '../services/home_service.dart';
import '../utils/app_theme.dart';
import '../widgets/bottom_nav_bar.dart';
import '../widgets/mini_player_bar.dart';
import '../widgets/recent_track_tile.dart';
import 'create_playlist_screen.dart';
import 'home_screen.dart';
import 'library_screen.dart';
import 'player_screen.dart';

/// Màn hình Tìm kiếm.
///
/// - Khi CHƯA gõ gì: hiển thị sẵn toàn bộ bài hát lấy từ Firestore
///   (collection `songs`) để người dùng duyệt/browse ngay.
/// - Khi BẮT ĐẦU gõ: tự động lọc dần theo tên bài hát (debounce 350ms để
///   tránh gọi Firestore liên tục trên từng ký tự).
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final TextEditingController _controller = TextEditingController();
  final HomeService _homeService = HomeService.instance;
  final AudioPlayerService _audioService = AudioPlayerService.instance;

  Timer? _debounce;
  List<SongModel> _searchResults = [];
  bool _isSearching = false;
  bool _hasTypedQuery = false;

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onQueryChanged(String query) {
    setState(() {}); // cập nhật icon "x" xoá ô tìm kiếm
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () => _runSearch(query));
  }

  Future<void> _runSearch(String query) async {
    final keyword = query.trim();
    if (keyword.isEmpty) {
      setState(() {
        _searchResults = [];
        _isSearching = false;
        _hasTypedQuery = false;
      });
      return;
    }

    setState(() {
      _isSearching = true;
      _hasTypedQuery = true;
    });

    final results = await _homeService.searchSongs(keyword);

    // Nếu người dùng đã gõ thêm chữ khác trong lúc chờ Firestore trả kết
    // quả, bỏ qua kết quả cũ (tránh hiện sai dữ liệu do race condition).
    if (!mounted || _controller.text.trim() != keyword) return;

    setState(() {
      _searchResults = results;
      _isSearching = false;
    });
  }

  Future<void> _playSong(List<SongModel> queue, int index) async {
    await _audioService.loadQueue(queue, initialIndex: index);
    final uid = AuthService.instance.currentUser?.uid;
    if (uid != null) {
      await _homeService.markSongAsPlayed(uid, queue[index]);
    }
    if (!mounted) return;
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PlayerScreen()));
  }

  void _onBottomNavTap(int index) {
    if (index == 1) return; // đang ở đúng tab Tìm kiếm rồi, không làm gì cả

    if (index == 0) {
      // Search Screen luôn được mở bằng Navigator.push từ Home -> quay lại
      // Home chỉ cần pop; nếu vì lý do nào đó không pop được (mở trực tiếp
      // Search Screen không qua Home) thì mở Home làm route mới.
      if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      } else {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const HomeScreen()),
        );
      }
      return;
    }

    if (index == 2) {
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const LibraryScreen()));
      return;
    }
    // index == 3: Tạo danh sách phát -> mở dạng fullscreen dialog.
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const CreatePlaylistScreen(), fullscreenDialog: true),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const MiniPlayerBar(),
          BottomNavBar(currentIndex: 1, onTap: _onBottomNavTap),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            _buildSearchField(),
            Expanded(child: _hasTypedQuery ? _buildSearchResults() : _buildAllSongsBrowseList()),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchField() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: TextField(
        controller: _controller,
        autofocus: true,
        onChanged: _onQueryChanged,
        // Nền ô search là màu trắng (AppColors.textPrimary) nên chữ nhập
        // vào PHẢI là màu đen, không dùng AppTextStyles.label (vốn là màu
        // trắng, thiết kế để hiển thị trên nền tối) — nếu không chữ sẽ
        // "biến mất" vì trùng màu nền trắng.
        style: const TextStyle(color: Colors.black, fontSize: 16, fontWeight: FontWeight.w500),
        cursorColor: AppColors.primaryGreen,
        decoration: InputDecoration(
          hintText: 'Bạn muốn nghe gì?',
          prefixIcon: const Icon(Icons.search, color: Colors.black),
          suffixIcon: _controller.text.isEmpty
              ? null
              : IconButton(
            icon: const Icon(Icons.close, color: Colors.black54),
            onPressed: () {
              _controller.clear();
              _onQueryChanged('');
            },
          ),
          filled: true,
          fillColor: AppColors.textPrimary,
          hintStyle: const TextStyle(color: Colors.black54),
          contentPadding: const EdgeInsets.symmetric(vertical: 14),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide.none,
          ),
        ),
      ),
    );
  }

  /// Danh sách toàn bộ bài hát từ Firestore — hiện sẵn khi chưa gõ tìm kiếm.
  Widget _buildAllSongsBrowseList() {
    return StreamBuilder<List<SongModel>>(
      stream: _homeService.allSongsStream(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator(color: AppColors.primaryGreen));
        }
        final songs = snapshot.data!;
        if (songs.isEmpty) {
          return const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Text('Chưa có bài hát nào trong thư viện', style: AppTextStyles.subtitle),
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          itemCount: songs.length,
          itemBuilder: (context, index) {
            return RecentTrackTile(
              song: songs[index],
              onTap: () => _playSong(songs, index),
            );
          },
        );
      },
    );
  }

  /// Kết quả tìm kiếm khi người dùng đã gõ chữ.
  Widget _buildSearchResults() {
    if (_isSearching) {
      return const Center(child: CircularProgressIndicator(color: AppColors.primaryGreen));
    }

    if (_searchResults.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Text(
          'Không tìm thấy bài hát nào khớp với "${_controller.text.trim()}"',
          style: AppTextStyles.subtitle,
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      itemCount: _searchResults.length,
      itemBuilder: (context, index) {
        return RecentTrackTile(
          song: _searchResults[index],
          onTap: () => _playSong(_searchResults, index),
        );
      },
    );
  }
}