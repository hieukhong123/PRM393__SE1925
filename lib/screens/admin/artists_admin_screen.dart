import 'dart:async';

import 'package:flutter/material.dart';

import '../../models/admin_artist.dart';
import '../../models/app_user.dart';
import '../../services/admin_artist_service.dart';
import '../../services/admin_user_service.dart';
import '../../utils/admin_user_guards.dart';
import '../../utils/app_theme.dart';
import '../../widgets/admin/artist_status_chips.dart';
import '../../widgets/admin/artist_tile.dart';
import '../../widgets/admin/artist_review_dialogs.dart';
import 'artist_detail_screen.dart';

/// UC-15 — Danh sách nghệ sĩ (admin).
class ArtistsAdminScreen extends StatefulWidget {
  const ArtistsAdminScreen({super.key});

  @override
  State<ArtistsAdminScreen> createState() => _ArtistsAdminScreenState();
}

class _ArtistsAdminScreenState extends State<ArtistsAdminScreen> {
  static const _pageSize = 5;

  final _searchController = TextEditingController();
  final _service = AdminArtistService.instance;
  Timer? _debounce;

  ArtistListFilter _filter = ArtistListFilter.all;
  final List<AdminArtist> _artists = [];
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
      _artists.clear();
    });

    final result = await _service.listArtists(
      search: _search,
      filter: _filter,
      limit: _pageSize,
      offset: 0,
    );

    if (!mounted) return;
    setState(() {
      _artists.addAll(result.artists);
      _hasMore = result.hasMore;
      _loading = false;
    });
  }

  Future<void> _loadMore() async {
    if (_loadingMore || !_hasMore) return;
    setState(() => _loadingMore = true);

    final result = await _service.listArtists(
      search: _search,
      filter: _filter,
      limit: _pageSize,
      offset: _artists.length,
    );

    if (!mounted) return;
    setState(() {
      _artists.addAll(result.artists);
      _hasMore = result.hasMore;
      _loadingMore = false;
    });
  }

  Future<void> _openDetail(AdminArtist artist) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ArtistDetailScreen(artistId: artist.id),
      ),
    );
    if (!mounted) return;
    await _reload();
  }

  Future<void> _openCreate() async {
    final created = await showDialog<bool>(
      context: context,
      builder: (_) => const _CreateArtistApplicationDialog(),
    );
    if (created == true && mounted) await _reload();
  }

  Future<void> _onMenuAction(
    AdminArtist artist,
    ArtistMenuAction action,
  ) async {
    switch (action) {
      case ArtistMenuAction.viewDetail:
        await _openDetail(artist);
      case ArtistMenuAction.approve:
        final confirmed =
            await ArtistReviewDialogs.confirmApprove(context, artist);
        if (!confirmed || !mounted) return;
        final result = await _service.approve(artist.id);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              result.ok
                  ? 'Đã duyệt ${artist.stageName}.'
                  : (result.error ?? 'Duyệt thất bại.'),
            ),
          ),
        );
        if (result.ok) await _reload();
      case ArtistMenuAction.reject:
        final reason =
            await ArtistReviewDialogs.confirmReject(context, artist);
        if (reason == null || !mounted) return;
        final result = await _service.reject(artist.id, reason: reason);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              result.ok
                  ? 'Đã từ chối ${artist.stageName}.'
                  : (result.error ?? 'Từ chối thất bại.'),
            ),
          ),
        );
        if (result.ok) await _reload();
    }
  }

  @override
  Widget build(BuildContext context) {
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
                    'Nghệ sĩ',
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
                      hintText: 'Tìm theo nghệ danh hoặc email',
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
                  ArtistStatusChips(
                    selected: _filter,
                    onChanged: (filter) {
                      setState(() => _filter = filter);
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
    if (_artists.isEmpty) {
      return const Center(
        child: Text(
          'Không tìm thấy nghệ sĩ',
          style: TextStyle(color: AppColors.textSecondary),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 0, 8, 88),
      itemCount: _artists.length + (_hasMore ? 1 : 0),
      separatorBuilder: (_, index) {
        if (index >= _artists.length - 1 && _hasMore) {
          return const SizedBox.shrink();
        }
        return const Divider(height: 1, color: AppColors.border);
      },
      itemBuilder: (context, index) {
        if (index == _artists.length) {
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
        final artist = _artists[index];
        return ArtistTile(
          artist: artist,
          onTap: () => _openDetail(artist),
          onMenuAction: (action) => _onMenuAction(artist, action),
        );
      },
    );
  }
}

class _CreateArtistApplicationDialog extends StatefulWidget {
  const _CreateArtistApplicationDialog();

  @override
  State<_CreateArtistApplicationDialog> createState() =>
      _CreateArtistApplicationDialogState();
}

class _CreateArtistApplicationDialogState
    extends State<_CreateArtistApplicationDialog> {
  final _users = AdminUserService.instance;
  final _artists = AdminArtistService.instance;
  final _searchCtrl = TextEditingController();
  final _stageCtrl = TextEditingController();
  Timer? _debounce;

  List<AppUser> _results = const [];
  AppUser? _selected;
  String? _stageError;
  String? _userError;
  bool _searching = false;
  bool _submitting = false;

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    _stageCtrl.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () async {
      final q = AdminUserGuards.sanitizeSearch(value);
      if (q.isEmpty) {
        if (!mounted) return;
        setState(() {
          _results = const [];
          _searching = false;
        });
        return;
      }
      setState(() => _searching = true);
      final result = await _users.listUsers(
        search: q,
        filter: AdminUserFilter.all,
        limit: 20,
        offset: 0,
      );
      if (!mounted) return;
      setState(() {
        _results = result.users
            .where((u) => !u.isBanned && u.role != 'admin')
            .toList();
        _searching = false;
      });
    });
  }

  Future<void> _submit() async {
    if (_submitting) return;
    setState(() {
      _stageError = null;
      _userError = null;
      _submitting = true;
    });

    if (_selected == null) {
      setState(() {
        _userError = 'Chọn một tài khoản người dùng.';
        _submitting = false;
      });
      return;
    }

    final result = await _artists.createApplication(
      user: _selected!,
      stageName: _stageCtrl.text,
    );

    if (!mounted) return;
    if (!result.ok) {
      setState(() {
        _submitting = false;
        for (final e in result.errors) {
          if (e.fieldKey == 'stageName') _stageError = e.message;
          if (e.fieldKey == 'linkedUser') _userError = e.message;
        }
        if (_stageError == null &&
            _userError == null &&
            result.errors.isNotEmpty) {
          _stageError = result.errors.first.message;
        }
      });
      return;
    }

    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.surface,
      title: const Text(
        'Tạo hồ sơ nghệ sĩ',
        style: TextStyle(color: AppColors.textPrimary),
      ),
      content: SizedBox(
        width: 360,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _stageCtrl,
                style: const TextStyle(color: AppColors.textPrimary),
                decoration: InputDecoration(
                  labelText: 'Nghệ danh',
                  labelStyle: const TextStyle(color: AppColors.textSecondary),
                  errorText: _stageError,
                  filled: true,
                  fillColor: AppColors.background,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _searchCtrl,
                style: const TextStyle(color: AppColors.textPrimary),
                onChanged: _onSearchChanged,
                decoration: InputDecoration(
                  labelText: 'Tìm người dùng',
                  labelStyle: const TextStyle(color: AppColors.textSecondary),
                  hintText: 'Email hoặc tên',
                  hintStyle: const TextStyle(color: AppColors.textSecondary),
                  errorText: _userError,
                  filled: true,
                  fillColor: AppColors.background,
                ),
              ),
              if (_selected != null) ...[
                const SizedBox(height: 8),
                Text(
                  'Đã chọn: ${_selected!.username} (${_selected!.email})',
                  style: const TextStyle(
                    color: AppColors.spotifyGreen,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              const SizedBox(height: 8),
              if (_searching)
                const Padding(
                  padding: EdgeInsets.all(12),
                  child: Center(
                    child: CircularProgressIndicator(
                      color: AppColors.spotifyGreen,
                    ),
                  ),
                )
              else if (_results.isNotEmpty)
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 180),
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: _results.length,
                    itemBuilder: (context, index) {
                      final u = _results[index];
                      final selected = _selected?.uid == u.uid;
                      return ListTile(
                        dense: true,
                        selected: selected,
                        selectedTileColor:
                            AppColors.spotifyGreen.withValues(alpha: 0.12),
                        title: Text(
                          u.username,
                          style: const TextStyle(color: AppColors.textPrimary),
                        ),
                        subtitle: Text(
                          u.email,
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                        onTap: () => setState(() {
                          _selected = u;
                          _userError = null;
                        }),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _submitting ? null : () => Navigator.pop(context, false),
          child: const Text('Hủy'),
        ),
        TextButton(
          onPressed: _submitting ? null : _submit,
          child: Text(
            _submitting ? 'Đang tạo…' : 'Tạo',
            style: const TextStyle(
              color: AppColors.spotifyGreen,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}
