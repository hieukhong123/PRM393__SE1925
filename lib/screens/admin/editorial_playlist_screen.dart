import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../models/content_item.dart';
import '../../services/admin_content_service.dart';
import '../../utils/admin_user_guards.dart';
import '../../utils/app_theme.dart';

enum EditorialFormMode { create, edit }

/// UC-13c — Editorial playlist create / edit (Firestore + Storage).
class EditorialPlaylistScreen extends StatefulWidget {
  const EditorialPlaylistScreen({
    super.key,
    required this.mode,
    this.playlistId,
  }) : assert(
          mode == EditorialFormMode.create || playlistId != null,
          'playlistId is required when editing',
        );

  final EditorialFormMode mode;
  final String? playlistId;

  @override
  State<EditorialPlaylistScreen> createState() =>
      _EditorialPlaylistScreenState();
}

class _EditorialPlaylistScreenState extends State<EditorialPlaylistScreen> {
  final _service = AdminContentService.instance;
  final _imagePicker = ImagePicker();
  final _titleCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _searchCtrl = TextEditingController();
  final _scrollController = ScrollController();
  final _titleKey = GlobalKey();
  final _descKey = GlobalKey();
  final _coverKey = GlobalKey();
  final _tracksKey = GlobalKey();

  late EditorialPlaylist _playlist;
  List<EditorialTrack> _results = const [];
  Timer? _searchDebounce;
  bool _saving = false;
  bool _ready = false;
  String? _titleError;
  String? _descError;
  String? _coverError;
  String? _tracksError;
  String? _coverUrl;
  File? _localCover;

  bool get _isCreate => widget.mode == EditorialFormMode.create;

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    if (_isCreate) {
      _playlist = EditorialPlaylist(
        id: '',
        title: '',
        description: '',
        coverUrl: null,
        publicOnHomeBanner: false,
        tracks: const [],
        updatedAt: DateTime.now(),
      );
      if (!mounted) return;
      setState(() => _ready = true);
      await _loadResults('');
      return;
    }

    final existing = await _service.getEditorialById(widget.playlistId!);
    if (existing == null) {
      _playlist = EditorialPlaylist(
        id: widget.playlistId!,
        title: '',
        description: '',
        publicOnHomeBanner: false,
        tracks: const [],
        updatedAt: DateTime.now(),
      );
    } else {
      _playlist = existing;
      _titleCtrl.text = existing.title;
      _descCtrl.text = existing.description;
      _coverUrl = existing.coverUrl;
    }
    if (!mounted) return;
    setState(() => _ready = true);
    await _loadResults('');
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _titleCtrl.dispose();
    _descCtrl.dispose();
    _searchCtrl.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadResults(String q) async {
    final results = await _service.searchSongsForEditorial(
      AdminUserGuards.sanitizeSearch(q),
    );
    if (!mounted) return;
    setState(() => _results = results);
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 300), () {
      _loadResults(value);
    });
  }

  Future<void> _scrollToFirstError() async {
    final key = _titleError != null
        ? _titleKey
        : _coverError != null
            ? _coverKey
            : _descError != null
                ? _descKey
                : _tracksError != null
                    ? _tracksKey
                    : null;
    final ctx = key?.currentContext;
    if (ctx == null) return;
    await Scrollable.ensureVisible(
      ctx,
      duration: const Duration(milliseconds: 280),
      alignment: 0.1,
    );
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _titleError = null;
      _descError = null;
      _coverError = null;
      _tracksError = null;
    });

    final next = _playlist.copyWith(
      title: _titleCtrl.text.trim(),
      description: _descCtrl.text.trim(),
      coverUrl: _coverUrl,
      clearCover: _coverUrl == null && _localCover == null,
    );

    final errors = await _service.saveEditorial(
      next,
      localCover: _localCover,
    );

    if (!mounted) return;
    setState(() {
      _saving = false;
      for (final e in errors) {
        switch (e.fieldKey) {
          case 'title':
            _titleError = e.message;
          case 'description':
            _descError = e.message;
          case 'cover':
            _coverError = e.message;
          case 'tracks':
            _tracksError = e.message;
        }
      }
    });

    if (errors.isNotEmpty) {
      await _scrollToFirstError();
      return;
    }

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          _isCreate ? 'Đã tạo danh sách chọn lọc.' : 'Đã lưu danh sách chọn lọc.',
        ),
      ),
    );
    Navigator.of(context).pop(true);
  }

  void _addTrack(EditorialTrack track) {
    if (_playlist.tracks.any((t) => t.id == track.id)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Bài này đã có trong danh sách.')),
      );
      return;
    }
    setState(() {
      _tracksError = null;
      _playlist = _playlist.copyWith(
        tracks: [..._playlist.tracks, track],
      );
    });
  }

  void _removeTrack(EditorialTrack track) {
    setState(() {
      _playlist = _playlist.copyWith(
        tracks: _playlist.tracks.where((t) => t.id != track.id).toList(),
      );
    });
  }

  Future<void> _pickCover() async {
    final picked = await _imagePicker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
      maxWidth: 1600,
    );
    if (picked == null) return;
    setState(() {
      _localCover = File(picked.path);
      _coverError = null;
    });
  }

  bool get _hasCoverPreview =>
      _localCover != null ||
      (_coverUrl != null &&
          _coverUrl!.isNotEmpty &&
          (_coverUrl!.startsWith('http://') ||
              _coverUrl!.startsWith('https://')));

  Widget _coverWidget() {
    if (_localCover != null) {
      return Image.file(
        _localCover!,
        width: 160,
        height: 160,
        fit: BoxFit.cover,
      );
    }
    final url = _coverUrl;
    if (url != null &&
        url.isNotEmpty &&
        (url.startsWith('http://') || url.startsWith('https://'))) {
      return Image.network(
        url,
        width: 160,
        height: 160,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => const Icon(
          Icons.broken_image_outlined,
          color: AppColors.textSecondary,
          size: 48,
        ),
      );
    }
    return const Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(Icons.photo_camera_outlined, color: AppColors.textSecondary),
        SizedBox(height: 6),
        Text('Thêm ảnh bìa', style: TextStyle(color: AppColors.textSecondary)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) {
      return const Scaffold(
        backgroundColor: AppColors.background,
        body: Center(
          child: CircularProgressIndicator(color: AppColors.spotifyGreen),
        ),
      );
    }

    final appBarTitle =
        _isCreate ? 'Danh sách chọn lọc mới' : 'Sửa danh sách chọn lọc';

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.textPrimary),
        title: Text(
          appBarTitle,
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : _save,
            child: Text(
              _saving ? 'Đang lưu…' : 'Lưu',
              style: const TextStyle(
                color: AppColors.spotifyGreen,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        controller: _scrollController,
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Center(
            child: Column(
              key: _coverKey,
              children: [
                GestureDetector(
                  onTap: _pickCover,
                  child: Container(
                    width: 160,
                    height: 160,
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(8),
                      border: !_hasCoverPreview
                          ? Border.all(
                              color: _coverError != null
                                  ? AppColors.banRed
                                  : AppColors.border,
                              style: BorderStyle.solid,
                              width: 1.5,
                            )
                          : null,
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: _coverWidget(),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  !_hasCoverPreview ? 'Chạm để thêm ảnh bìa' : 'CHẠM ĐỂ ĐỔI',
                  style: const TextStyle(
                    color: AppColors.spotifyGreen,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (_coverError != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    _coverError!,
                    style: const TextStyle(
                      color: AppColors.banRed,
                      fontSize: 12,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 20),
          KeyedSubtree(
            key: _titleKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'TIÊU ĐỀ',
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (_playlist.publicOnHomeBanner)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.spotifyGreen.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: const Text(
                          'BANNER TRANG CHỦ',
                          style: TextStyle(
                            color: AppColors.spotifyGreen,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.4,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _titleCtrl,
                  style: const TextStyle(color: AppColors.textPrimary),
                  decoration: InputDecoration(
                    hintText: 'Tên danh sách',
                    errorText: _titleError,
                    filled: true,
                    fillColor: AppColors.surface,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          KeyedSubtree(
            key: _descKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'MÔ TẢ',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _descCtrl,
                  minLines: 3,
                  maxLines: 5,
                  style: const TextStyle(color: AppColors.textPrimary),
                  decoration: InputDecoration(
                    hintText: 'Mô tả ngắn cho banner Trang chủ',
                    errorText: _descError,
                    filled: true,
                    fillColor: AppColors.surface,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(10),
            ),
            child: SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Công khai trên banner Trang chủ',
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              subtitle: const Text(
                'Hiển thị cho mọi người dùng trên feed chính',
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12,
                ),
              ),
              value: _playlist.publicOnHomeBanner,
              activeThumbColor: AppColors.spotifyGreen,
              onChanged: (v) {
                setState(() {
                  _playlist = _playlist.copyWith(publicOnHomeBanner: v);
                });
              },
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'THÊM BÀI HÁT',
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _searchCtrl,
            style: const TextStyle(color: AppColors.textPrimary),
            maxLength: AdminUserGuards.maxSearchLength,
            decoration: InputDecoration(
              counterText: '',
              hintText: 'Tìm bài hát để thêm',
              prefixIcon: const Icon(
                Icons.search,
                color: AppColors.textSecondary,
              ),
              filled: true,
              fillColor: AppColors.surface,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide.none,
              ),
            ),
            onChanged: _onSearchChanged,
          ),
          const SizedBox(height: 8),
          ..._results.map(
            (t) => ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Icon(
                  Icons.music_note,
                  color: AppColors.textSecondary,
                ),
              ),
              title: Text(
                t.title,
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              subtitle: Text(
                t.artist,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12,
                ),
              ),
              trailing: TextButton(
                onPressed: () => _addTrack(t),
                child: const Text(
                  'THÊM',
                  style: TextStyle(
                    color: AppColors.spotifyGreen,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          KeyedSubtree(
            key: _tracksKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'BÀI TRONG DANH SÁCH · ${_playlist.tracks.length} bài',
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (_tracksError != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    _tracksError!,
                    style: const TextStyle(
                      color: AppColors.banRed,
                      fontSize: 12,
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                if (_playlist.tracks.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Center(
                      child: Text(
                        'Thêm bài từ kết quả tìm kiếm',
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                    ),
                  )
                else
                  ReorderableListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: _playlist.tracks.length,
                    onReorder: (oldIndex, newIndex) {
                      setState(() {
                        final tracks =
                            List<EditorialTrack>.from(_playlist.tracks);
                        if (newIndex > oldIndex) newIndex -= 1;
                        final item = tracks.removeAt(oldIndex);
                        tracks.insert(newIndex, item);
                        _playlist = _playlist.copyWith(tracks: tracks);
                      });
                    },
                    itemBuilder: (context, index) {
                      final t = _playlist.tracks[index];
                      return ListTile(
                        key: ValueKey(t.id),
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(
                          Icons.drag_handle,
                          color: AppColors.textSecondary,
                        ),
                        title: Text(
                          t.title,
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Text(
                          t.artist,
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                        trailing: IconButton(
                          onPressed: () => _removeTrack(t),
                          icon: const Icon(
                            Icons.close,
                            color: AppColors.banRed,
                          ),
                        ),
                      );
                    },
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
