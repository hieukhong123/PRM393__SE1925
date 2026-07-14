import 'package:flutter/material.dart';

import '../models/song_model.dart';
import '../services/auth_service.dart';
import '../services/home_service.dart';
import '../services/library_service.dart';
import '../utils/app_theme.dart';
import '../widgets/suggested_song_row.dart';

enum _AddSongsTab { suggested, episodes, recentlyPlayed }

/// Bottom sheet "Thêm vào danh sách phát" — mở lên khi bấm nút "Thêm vào
/// danh sách phát này" ở PlaylistDetailScreen, hoặc nút "+" ở đầu trang.
/// Có 3 tab lọc (giống ảnh mẫu) + thanh tìm kiếm nhỏ ở đáy để lọc theo tên.
class AddSongsToPlaylistSheet extends StatefulWidget {
  const AddSongsToPlaylistSheet({super.key, required this.playlistId});

  final String playlistId;

  static Future<void> show(BuildContext context, {required String playlistId}) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => AddSongsToPlaylistSheet(playlistId: playlistId),
    );
  }

  @override
  State<AddSongsToPlaylistSheet> createState() => _AddSongsToPlaylistSheetState();
}

class _AddSongsToPlaylistSheetState extends State<AddSongsToPlaylistSheet> {
  final LibraryService _libraryService = LibraryService.instance;
  final HomeService _homeService = HomeService.instance;
  final TextEditingController _searchController = TextEditingController();

  _AddSongsTab _selectedTab = _AddSongsTab.suggested;
  String _query = '';

  String? get _uid => AuthService.instance.currentUser?.uid;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<SongModel> _applySearch(List<SongModel> songs) {
    if (_query.trim().isEmpty) return songs;
    final keyword = _query.trim().toLowerCase();
    return songs.where((song) {
      return song.title.toLowerCase().contains(keyword) || song.artist.toLowerCase().contains(keyword);
    }).toList();
  }

  Stream<List<SongModel>> get _currentSourceStream {
    final uid = _uid;
    switch (_selectedTab) {
      case _AddSongsTab.suggested:
        return _homeService.allSongsStream();
      case _AddSongsTab.recentlyPlayed:
        return uid == null ? const Stream.empty() : _homeService.recentlyPlayedStream(uid, limit: 20);
      case _AddSongsTab.episodes:
        return const Stream.empty(); // App chưa hỗ trợ Podcast/Tập
    }
  }

  @override
  Widget build(BuildContext context) {
    final uid = _uid;
    final mediaQuery = MediaQuery.of(context);

    return Padding(
      padding: EdgeInsets.only(bottom: mediaQuery.viewInsets.bottom),
      child: DraggableScrollableSheet(
        initialChildSize: 0.85,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        expand: false,
        builder: (context, scrollController) {
          return Column(
            children: [
              const SizedBox(height: 10),
              Container(width: 40, height: 4, decoration: BoxDecoration(color: AppColors.border, borderRadius: BorderRadius.circular(2))),
              const SizedBox(height: 16),
              const Text('Thêm vào danh sách phát', style: AppTextStyles.heading, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _buildTabChip('Bài hát đề xuất', _AddSongsTab.suggested),
                      const SizedBox(width: 8),
                      _buildTabChip('Tập được đề xuất', _AddSongsTab.episodes),
                      const SizedBox(width: 8),
                      _buildTabChip('Mới phát gần đây', _AddSongsTab.recentlyPlayed),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: StreamBuilder<List<SongModel>>(
                  stream: _currentSourceStream,
                  builder: (context, sourceSnapshot) {
                    final sourceSongs = _applySearch(sourceSnapshot.data ?? []);
                    return StreamBuilder<List<SongModel>>(
                      stream: uid == null
                          ? const Stream.empty()
                          : _libraryService.playlistSongsStream(uid, widget.playlistId),
                      builder: (context, playlistSnapshot) {
                        final addedIds = (playlistSnapshot.data ?? []).map((s) => s.id).toSet();

                        if (!sourceSnapshot.hasData) {
                          return const Center(child: CircularProgressIndicator(color: AppColors.primaryGreen));
                        }
                        if (sourceSongs.isEmpty) {
                          return const Center(
                            child: Padding(
                              padding: EdgeInsets.symmetric(horizontal: 24),
                              child: Text('Không có bài hát nào ở đây', style: AppTextStyles.subtitle),
                            ),
                          );
                        }
                        return ListView.builder(
                          controller: scrollController,
                          itemCount: sourceSongs.length,
                          itemBuilder: (context, index) {
                            final song = sourceSongs[index];
                            return SuggestedSongRow(
                              song: song,
                              isAdded: addedIds.contains(song.id),
                              onAddTap: () {
                                if (uid == null) return;
                                _libraryService.addSongToPlaylist(uid, widget.playlistId, song);
                              },
                            );
                          },
                        );
                      },
                    );
                  },
                ),
              ),
              _buildSearchField(),
              SizedBox(height: mediaQuery.padding.bottom + 8),
            ],
          );
        },
      ),
    );
  }

  Widget _buildTabChip(String label, _AddSongsTab tab) {
    final isSelected = _selectedTab == tab;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (_) => setState(() => _selectedTab = tab),
      showCheckmark: false,
      labelStyle: TextStyle(
        color: isSelected ? Colors.black : AppColors.textPrimary,
        fontWeight: FontWeight.w700,
        fontSize: 13,
      ),
      backgroundColor: AppColors.background,
      selectedColor: AppColors.primaryGreen,
      shape: StadiumBorder(side: BorderSide(color: isSelected ? AppColors.primaryGreen : AppColors.border)),
    );
  }

  Widget _buildSearchField() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: TextField(
        controller: _searchController,
        onChanged: (value) => setState(() => _query = value),
        style: const TextStyle(color: AppColors.textPrimary),
        cursorColor: AppColors.primaryGreen,
        decoration: InputDecoration(
          hintText: 'Bạn muốn thêm bài hát nào?',
          hintStyle: const TextStyle(color: AppColors.textSecondary),
          prefixIcon: const Icon(Icons.search, color: AppColors.textSecondary),
          filled: true,
          fillColor: AppColors.background,
          contentPadding: const EdgeInsets.symmetric(vertical: 12),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
        ),
      ),
    );
  }
}