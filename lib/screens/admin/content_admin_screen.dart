import 'dart:async';

import 'package:flutter/material.dart';

import '../../models/content_item.dart';
import '../../services/admin_content_service.dart';
import '../../utils/admin_user_guards.dart';
import '../../utils/app_theme.dart';
import '../../widgets/admin/content_item_tile.dart';
import '../../widgets/admin/content_status_chips.dart';
import '../../widgets/admin/content_type_tabs.dart';
import '../../widgets/admin/editorial_banner_chips.dart';
import '../../widgets/admin/editorial_playlist_tile.dart';
import 'content_form_screen.dart';
import 'editorial_playlist_screen.dart';

/// UC-13a — Admin Content list.
class ContentAdminScreen extends StatefulWidget {
  const ContentAdminScreen({super.key});

  @override
  State<ContentAdminScreen> createState() => _ContentAdminScreenState();
}

class _ContentAdminScreenState extends State<ContentAdminScreen> {
  static const _pageSize = 5;

  final _searchController = TextEditingController();
  final _service = AdminContentService.instance;
  Timer? _debounce;

  ContentListTab _tab = ContentListTab.songs;
  ContentStatusFilter _statusFilter = ContentStatusFilter.all;
  EditorialBannerFilter _bannerFilter = EditorialBannerFilter.all;
  final List<ContentItem> _items = [];
  final List<EditorialPlaylist> _editorials = [];
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = false;
  String _search = '';

  @override
  void initState() {
    super.initState();
    _reload();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      _search = AdminUserGuards.sanitizeSearch(value);
      _reload();
    });
  }

  Future<void> _reload() async {
    setState(() {
      _loading = true;
      _items.clear();
      _editorials.clear();
    });

    if (_tab == ContentListTab.editorials) {
      final list = await _service.listEditorials(
        search: _search,
        bannerFilter: _bannerFilter,
      );
      if (!mounted) return;
      setState(() {
        _editorials.addAll(list);
        _hasMore = false;
        _loading = false;
      });
      return;
    }

    final result = await _service.listContent(
      search: _search,
      tab: _tab,
      statusFilter: _statusFilter,
      limit: _pageSize,
      offset: 0,
    );

    if (!mounted) return;
    setState(() {
      _items.addAll(result.items);
      _hasMore = result.hasMore;
      _loading = false;
    });
  }

  Future<void> _loadMore() async {
    if (_loadingMore || !_hasMore) return;
    setState(() => _loadingMore = true);
    final result = await _service.listContent(
      search: _search,
      tab: _tab,
      statusFilter: _statusFilter,
      limit: _pageSize,
      offset: _items.length,
    );
    if (!mounted) return;
    setState(() {
      _items.addAll(result.items);
      _hasMore = result.hasMore;
      _loadingMore = false;
    });
  }

  ContentType get _defaultType {
    return switch (_tab) {
      ContentListTab.albums => ContentType.album,
      ContentListTab.singles => ContentType.single,
      ContentListTab.podcasts => ContentType.podcast,
      _ => ContentType.song,
    };
  }

  Future<void> _openCreate() async {
    if (_tab == ContentListTab.editorials) {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => const EditorialPlaylistScreen(
            mode: EditorialFormMode.create,
          ),
        ),
      );
      if (!mounted) return;
      await _reload();
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ContentFormScreen(
          mode: ContentFormMode.create,
          initialType: _defaultType,
        ),
      ),
    );
    if (!mounted) return;
    await _reload();
  }

  Future<void> _openEditorial(EditorialPlaylist playlist) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => EditorialPlaylistScreen(
          mode: EditorialFormMode.edit,
          playlistId: playlist.id,
        ),
      ),
    );
    if (!mounted) return;
    await _reload();
  }

  Future<void> _openEdit(ContentItem item) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ContentFormScreen(
          mode: ContentFormMode.edit,
          contentId: item.id,
        ),
      ),
    );
    if (!mounted) return;
    await _reload();
  }

  Future<void> _onMenu(ContentItem item, ContentItemMenuAction action) async {
    switch (action) {
      case ContentItemMenuAction.edit:
        await _openEdit(item);
      case ContentItemMenuAction.delete:
        final ok = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            backgroundColor: AppColors.surface,
            title: const Text(
              'Xóa nội dung?',
              style: TextStyle(color: AppColors.textPrimary),
            ),
            content: Text(
              'Xóa "${item.title}"? Thao tác này không thể hoàn tác.',
              style: const TextStyle(color: AppColors.textSecondary),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Hủy'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                style: TextButton.styleFrom(foregroundColor: AppColors.banRed),
                child: const Text('Xóa'),
              ),
            ],
          ),
        );
        if (ok != true || !mounted) return;
        await _service.delete(item.id);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Đã xóa ${item.title}')),
        );
        await _reload();
      case ContentItemMenuAction.approve:
        await _service.approve(item.id);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Đã duyệt ${item.title}.')),
        );
        await _reload();
      case ContentItemMenuAction.reject:
        await _service.reject(item.id);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Đã từ chối ${item.title}.')),
        );
        await _reload();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEditorials = _tab == ContentListTab.editorials;

    return Stack(
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Nội dung',
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _searchController,
                    style: const TextStyle(color: AppColors.textPrimary),
                    maxLength: AdminUserGuards.maxSearchLength,
                    decoration: InputDecoration(
                      counterText: '',
                      hintText: isEditorials
                          ? 'Tìm danh sách chọn lọc'
                          : 'Tìm theo tên bài hoặc nghệ sĩ',
                      hintStyle:
                          const TextStyle(color: AppColors.textSecondary),
                      prefixIcon: const Icon(
                        Icons.search,
                        color: AppColors.textSecondary,
                      ),
                      filled: true,
                      fillColor: AppColors.surface,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(
                          color: AppColors.spotifyGreen,
                          width: 1.5,
                        ),
                      ),
                    ),
                    onChanged: _onSearchChanged,
                  ),
                  const SizedBox(height: 12),
                  ContentTypeTabs(
                    selected: _tab,
                    onChanged: (tab) {
                      setState(() {
                        _tab = tab;
                        _searchController.clear();
                        _search = '';
                      });
                      _reload();
                    },
                  ),
                  const SizedBox(height: 12),
                  if (isEditorials)
                    EditorialBannerChips(
                      selected: _bannerFilter,
                      onChanged: (filter) {
                        setState(() => _bannerFilter = filter);
                        _reload();
                      },
                    )
                  else
                    ContentStatusChips(
                      selected: _statusFilter,
                      onChanged: (filter) {
                        setState(() => _statusFilter = filter);
                        _reload();
                      },
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Expanded(child: _buildBody()),
          ],
        ),
        Positioned(
          right: 16,
          bottom: 16,
          child: FloatingActionButton(
            onPressed: _openCreate,
            backgroundColor: AppColors.spotifyGreen,
            foregroundColor: Colors.black,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.add, size: 28),
          ),
        ),
      ],
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.spotifyGreen),
      );
    }

    if (_tab == ContentListTab.editorials) {
      if (_editorials.isEmpty) {
        return const Center(
          child: Text(
            'Không tìm thấy danh sách chọn lọc',
            style: TextStyle(color: AppColors.textSecondary),
          ),
        );
      }
      return ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 0, 8, 88),
        itemCount: _editorials.length,
        separatorBuilder: (_, _) =>
            const Divider(height: 1, color: AppColors.border),
        itemBuilder: (context, index) {
          final playlist = _editorials[index];
          return EditorialPlaylistTile(
            playlist: playlist,
            onTap: () => _openEditorial(playlist),
          );
        },
      );
    }

    if (_items.isEmpty) {
      return const Center(
        child: Text(
          'Không tìm thấy nội dung',
          style: TextStyle(color: AppColors.textSecondary),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 0, 8, 88),
      itemCount: _items.length + (_hasMore ? 1 : 0),
      separatorBuilder: (_, index) {
        if (index >= _items.length - 1 && _hasMore) {
          return const SizedBox.shrink();
        }
        return const Divider(height: 1, color: AppColors.border);
      },
      itemBuilder: (context, index) {
        if (index == _items.length) {
          return Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Center(
              child: OutlinedButton(
                onPressed: _loadingMore ? null : _loadMore,
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.textPrimary,
                  side: const BorderSide(color: AppColors.textPrimary),
                ),
                child: _loadingMore
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.spotifyGreen,
                        ),
                      )
                    : const Text('Tải thêm'),
              ),
            ),
          );
        }
        final item = _items[index];
        return ContentItemTile(
          item: item,
          onTap: () => _openEdit(item),
          onMenuAction: (action) => _onMenu(item, action),
        );
      },
    );
  }
}
