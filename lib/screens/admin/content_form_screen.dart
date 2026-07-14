import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;

import '../../models/content_item.dart';
import '../../services/admin_content_service.dart';
import '../../utils/app_theme.dart';
import '../../utils/content_validators.dart';

enum ContentFormMode { create, edit }

/// UC-13b — Upload / Edit content form with draft vs submit validation.
class ContentFormScreen extends StatefulWidget {
  const ContentFormScreen({
    super.key,
    required this.mode,
    this.contentId,
    this.initialType = ContentType.song,
  });

  final ContentFormMode mode;
  final String? contentId;
  final ContentType initialType;

  @override
  State<ContentFormScreen> createState() => _ContentFormScreenState();
}

class _ContentFormScreenState extends State<ContentFormScreen> {
  final _service = AdminContentService.instance;
  final _imagePicker = ImagePicker();
  final _titleCtrl = TextEditingController();
  final _genreCtrl = TextEditingController();
  final _moodCtrl = TextEditingController();
  final _lyricsCtrl = TextEditingController();
  final _isrcCtrl = TextEditingController();
  final _copyrightCtrl = TextEditingController();
  final _scrollController = ScrollController();

  final _titleKey = GlobalKey();
  final _artistsKey = GlobalKey();
  final _genreKey = GlobalKey();
  final _isrcKey = GlobalKey();
  final _copyrightKey = GlobalKey();
  final _coverKey = GlobalKey();
  final _audioKey = GlobalKey();

  late ContentType _type;
  final List<String> _artists = [];
  String? _coverUrl;
  String? _songUrl;
  String? _audioFileName;
  int? _audioDurationSec;
  int? _audioBitrateKbps;
  File? _localCover;
  File? _localAudio;
  ContentStatus? _status;
  String? _id;
  bool _loading = false;
  bool _saving = false;
  Map<String, String> _errors = {};

  @override
  void initState() {
    super.initState();
    _type = widget.initialType;
    if (widget.mode == ContentFormMode.edit && widget.contentId != null) {
      _loadExisting();
    }
  }

  Future<void> _loadExisting() async {
    setState(() => _loading = true);
    final item = await _service.getById(widget.contentId!);
    if (item == null) {
      if (!mounted) return;
      setState(() => _loading = false);
      return;
    }
    final data = item.toFormData();
    _id = data.id;
    _titleCtrl.text = data.title;
    _genreCtrl.text = data.genre;
    _moodCtrl.text = data.mood;
    _lyricsCtrl.text = data.lyrics;
    _isrcCtrl.text = data.isrc;
    _copyrightCtrl.text = _copyrightForInput(data.copyright);
    _artists
      ..clear()
      ..addAll(data.artists);
    _type = data.type;
    _coverUrl = data.coverUrl;
    _songUrl = data.songUrl;
    _audioFileName = data.audioFileName ??
        (data.songUrl != null && data.songUrl!.isNotEmpty ? 'audio.mp3' : null);
    _audioDurationSec = data.audioDurationSec;
    _audioBitrateKbps = data.audioBitrateKbps;
    _status = data.status;
    if (!mounted) return;
    setState(() => _loading = false);
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _genreCtrl.dispose();
    _moodCtrl.dispose();
    _lyricsCtrl.dispose();
    _isrcCtrl.dispose();
    _copyrightCtrl.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  String _copyrightForInput(String stored) {
    var text = stored.trim();
    if (text.startsWith('©')) {
      text = text.substring(1).trim();
    } else if (text.toLowerCase().startsWith('(c)')) {
      text = text.substring(3).trim();
    }
    return text;
  }

  ContentFormData _buildData() {
    return ContentFormData(
      id: _id,
      title: _titleCtrl.text,
      artists: List<String>.from(_artists),
      type: _type,
      genre: _genreCtrl.text,
      mood: _moodCtrl.text,
      lyrics: _lyricsCtrl.text,
      isrc: _isrcCtrl.text,
      copyright: _copyrightCtrl.text,
      coverUrl: _coverUrl,
      songUrl: _songUrl,
      audioFileName: _audioFileName,
      audioDurationSec: _audioDurationSec,
      audioBitrateKbps: _audioBitrateKbps,
      status: _status,
      localCover: _localCover,
      localAudio: _localAudio,
    );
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
      _errors.remove('cover');
    });
  }

  Future<void> _pickAudio() async {
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['mp3', 'aac', 'm4a'],
    );
    if (result == null || result.files.isEmpty) return;
    final path = result.files.single.path;
    if (path == null) return;
    setState(() {
      _localAudio = File(path);
      _audioFileName = p.basename(path);
      _audioDurationSec = null;
      _audioBitrateKbps = null;
      _errors.remove('audio');
    });
  }

  Widget _coverPreview() {
    if (_localCover != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Image.file(
          _localCover!,
          width: 120,
          height: 120,
          fit: BoxFit.cover,
        ),
      );
    }
    final url = _coverUrl;
    if (url != null &&
        url.trim().isNotEmpty &&
        (url.startsWith('http://') || url.startsWith('https://'))) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Image.network(
          url,
          width: 120,
          height: 120,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => const Icon(
            Icons.broken_image_outlined,
            color: AppColors.textSecondary,
            size: 40,
          ),
        ),
      );
    }
    return const Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(Icons.photo_camera_outlined, color: AppColors.textSecondary),
        SizedBox(height: 6),
        Text(
          'Thêm ảnh bìa',
          style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
        ),
      ],
    );
  }

  void _applyErrors(List<FieldError> errors) {
    setState(() {
      _errors = {for (final e in errors) e.fieldKey: e.message};
    });
    final order = [
      'title',
      'artists',
      'genre',
      'mood',
      'lyrics',
      'isrc',
      'copyright',
      'cover',
      'audio',
    ];
    for (final key in order) {
      if (!_errors.containsKey(key)) continue;
      final gk = switch (key) {
        'title' => _titleKey,
        'artists' => _artistsKey,
        'genre' => _genreKey,
        'isrc' => _isrcKey,
        'copyright' => _copyrightKey,
        'cover' => _coverKey,
        'audio' => _audioKey,
        _ => null,
      };
      if (gk?.currentContext != null) {
        Scrollable.ensureVisible(
          gk!.currentContext!,
          duration: const Duration(milliseconds: 300),
          alignment: 0.1,
        );
      }
      break;
    }
  }

  Future<void> _save(ContentSubmitMode mode) async {
    if (_saving) return;
    setState(() => _saving = true);
    final result = mode == ContentSubmitMode.draft
        ? await _service.saveDraft(_buildData())
        : await _service.submitForReview(_buildData());
    if (!mounted) return;
    setState(() => _saving = false);
    if (!result.ok) {
      _applyErrors(result.errors);
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          mode == ContentSubmitMode.draft
              ? 'Đã lưu nháp.'
              : 'Đã gửi duyệt.',
        ),
      ),
    );
    Navigator.of(context).pop(result.item);
  }

  Future<void> _addArtist() async {
    final name = await showDialog<String>(
      context: context,
      builder: (context) => _AddArtistDialog(
        existingArtists: List<String>.from(_artists),
      ),
    );
    if (name == null || !mounted) return;
    setState(() {
      _artists.add(name);
      _errors.remove('artists');
    });
  }

  InputDecoration _fieldDecoration(String hint, {String? errorText}) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: AppColors.textSecondary),
      errorText: errorText,
      filled: true,
      fillColor: AppColors.surface,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: AppColors.spotifyGreen, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: AppColors.banRed),
      ),
    );
  }

  Widget _label(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6, top: 14),
      child: Text(
        text.toUpperCase(),
        style: const TextStyle(
          color: AppColors.textSecondary,
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.6,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.mode == ContentFormMode.edit;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.textPrimary),
        title: Text(
          isEdit ? 'Sửa nội dung' : 'Tải lên nội dung',
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.spotifyGreen),
            )
          : Column(
              children: [
                Expanded(
                  child: ListView(
                    controller: _scrollController,
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    children: [
                      if (isEdit && _status != null) ...[
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: _status == ContentStatus.pendingReview
                                  ? AppColors.pendingOrange
                                  : _status == ContentStatus.rejected
                                      ? AppColors.banRed
                                      : _status == ContentStatus.approved
                                          ? AppColors.spotifyGreen
                                          : AppColors.border,
                            ),
                          ),
                          child: Text(
                            '• ${_status!.bannerLabel}',
                            style: TextStyle(
                              color: _status == ContentStatus.pendingReview
                                  ? AppColors.pendingOrange
                                  : _status == ContentStatus.rejected
                                      ? AppColors.banRed
                                      : _status == ContentStatus.approved
                                          ? AppColors.spotifyGreen
                                          : AppColors.textPrimary,
                              fontWeight: FontWeight.w800,
                              fontSize: 12,
                              letterSpacing: 0.4,
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],
                      Center(
                        key: _coverKey,
                        child: Column(
                          children: [
                            GestureDetector(
                              onTap: _pickCover,
                              child: Container(
                                width: 120,
                                height: 120,
                                decoration: BoxDecoration(
                                  color: AppColors.surface,
                                  borderRadius: BorderRadius.circular(8),
                                  border: _errors['cover'] != null
                                      ? Border.all(color: AppColors.banRed)
                                      : null,
                                ),
                                clipBehavior: Clip.antiAlias,
                                child: _coverPreview(),
                              ),
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              'Chạm để đổi',
                              style: TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 12,
                              ),
                            ),
                            if (_errors['cover'] != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text(
                                  _errors['cover']!,
                                  style: const TextStyle(
                                    color: AppColors.banRed,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      _label('Tiêu đề'),
                      KeyedSubtree(
                        key: _titleKey,
                        child: TextField(
                          controller: _titleCtrl,
                          style: const TextStyle(color: AppColors.textPrimary),
                          decoration: _fieldDecoration(
                            'Tên bài hát',
                            errorText: _errors['title'],
                          ),
                        ),
                      ),
                      _label('Nghệ sĩ'),
                      Container(
                        key: _artistsKey,
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(10),
                          border: _errors['artists'] != null
                              ? Border.all(color: AppColors.banRed)
                              : null,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (_artists.isNotEmpty)
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  for (final a in _artists)
                                    InputChip(
                                      key: ValueKey(a),
                                      label: Text(a),
                                      deleteIconColor: Colors.black87,
                                      backgroundColor: AppColors.spotifyGreen,
                                      labelStyle: const TextStyle(
                                        color: Colors.black,
                                        fontWeight: FontWeight.w600,
                                      ),
                                      onDeleted: () {
                                        setState(() => _artists.remove(a));
                                      },
                                    ),
                                ],
                              ),
                            TextButton.icon(
                              onPressed: _addArtist,
                              icon: const Icon(
                                Icons.add,
                                color: AppColors.spotifyGreen,
                                size: 18,
                              ),
                              label: const Text(
                                'Thêm nghệ sĩ',
                                style: TextStyle(
                                  color: AppColors.spotifyGreen,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            if (_errors['artists'] != null)
                              Text(
                                _errors['artists']!,
                                style: const TextStyle(
                                  color: AppColors.banRed,
                                  fontSize: 12,
                                ),
                              ),
                          ],
                        ),
                      ),
                      _label('Loại'),
                      Wrap(
                        spacing: 8,
                        children: ContentType.values.map((t) {
                          final selected = t == _type;
                          return ChoiceChip(
                            label: Text(t.label),
                            selected: selected,
                            onSelected: (_) => setState(() => _type = t),
                            selectedColor: AppColors.spotifyGreen,
                            labelStyle: TextStyle(
                              color: selected
                                  ? Colors.black
                                  : AppColors.textPrimary,
                              fontWeight: FontWeight.w700,
                            ),
                            backgroundColor: AppColors.surface,
                            side: BorderSide(
                              color: selected
                                  ? AppColors.spotifyGreen
                                  : AppColors.border,
                            ),
                          );
                        }).toList(),
                      ),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _label('Thể loại'),
                                KeyedSubtree(
                                  key: _genreKey,
                                  child: TextField(
                                    controller: _genreCtrl,
                                    style: const TextStyle(
                                      color: AppColors.textPrimary,
                                    ),
                                    decoration: _fieldDecoration(
                                      'vd: Electronic',
                                      errorText: _errors['genre'],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _label('Tâm trạng (tuỳ chọn)'),
                                TextField(
                                  controller: _moodCtrl,
                                  style: const TextStyle(
                                    color: AppColors.textPrimary,
                                  ),
                                  decoration: _fieldDecoration(
                                    'vd: Night drive — để trống nếu không có',
                                    errorText: _errors['mood'],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      _label('Lời bài hát'),
                      TextField(
                        controller: _lyricsCtrl,
                        minLines: 4,
                        maxLines: 8,
                        style: const TextStyle(color: AppColors.textPrimary),
                        decoration: _fieldDecoration(
                          'Dán lời bài hát',
                          errorText: _errors['lyrics'],
                        ),
                      ),
                      _label('ISRC'),
                      KeyedSubtree(
                        key: _isrcKey,
                        child: TextField(
                          controller: _isrcCtrl,
                          style: const TextStyle(color: AppColors.textPrimary),
                          textCapitalization: TextCapitalization.characters,
                          decoration: _fieldDecoration(
                            'vd: USRC17607839',
                            errorText: _errors['isrc'],
                          ),
                        ),
                      ),
                      _label('Bản quyền'),
                      KeyedSubtree(
                        key: _copyrightKey,
                        child: TextField(
                          controller: _copyrightCtrl,
                          style: const TextStyle(color: AppColors.textPrimary),
                          decoration: _fieldDecoration(
                            '2026 Tên nhãn',
                            errorText: _errors['copyright'],
                          ).copyWith(
                            prefixText: '© ',
                            prefixStyle: const TextStyle(
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                            helperText:
                                'Chỉ nhập năm + tên. Ví dụ: 2026 NovaMusic',
                            helperStyle: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 11,
                            ),
                          ),
                        ),
                      ),
                      _label('File âm thanh'),
                      GestureDetector(
                        key: _audioKey,
                        onTap: _pickAudio,
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: _errors['audio'] != null
                                  ? AppColors.banRed
                                  : AppColors.border,
                            ),
                          ),
                          child: _audioFileName == null && _localAudio == null
                              ? const Column(
                                  children: [
                                    Icon(
                                      Icons.upload_file,
                                      color: AppColors.spotifyGreen,
                                      size: 32,
                                    ),
                                    SizedBox(height: 8),
                                    Text(
                                      'Chạm để tải lên MP3/AAC',
                                      style: TextStyle(
                                        color: AppColors.textPrimary,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    SizedBox(height: 4),
                                    Text(
                                      'Khuyến nghị chất lượng cao (320kbps)',
                                      style: TextStyle(
                                        color: AppColors.textSecondary,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                )
                              : Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _audioFileName ??
                                          p.basename(_localAudio!.path),
                                      style: const TextStyle(
                                        color: AppColors.textPrimary,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    if (_audioDurationSec != null) ...[
                                      const SizedBox(height: 4),
                                      Text(
                                        'Thời lượng ${_fmtDuration(_audioDurationSec!)}'
                                        '${_audioBitrateKbps != null ? '  ·  Bitrate $_audioBitrateKbps kbps' : ''}',
                                        style: const TextStyle(
                                          color: AppColors.textSecondary,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                    TextButton(
                                      onPressed: _pickAudio,
                                      child: const Text(
                                        'Đổi file',
                                        style: TextStyle(
                                          color: AppColors.spotifyGreen,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                        ),
                      ),
                      if (_errors['audio'] != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            _errors['audio']!,
                            style: const TextStyle(
                              color: AppColors.banRed,
                              fontSize: 12,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                SafeArea(
                  top: false,
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                    decoration: const BoxDecoration(
                      color: AppColors.surface,
                      border: Border(
                        top: BorderSide(color: AppColors.border),
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: _saving
                                ? null
                                : () => _save(ContentSubmitMode.draft),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.textPrimary,
                              side: const BorderSide(
                                color: AppColors.textPrimary,
                              ),
                              padding:
                                  const EdgeInsets.symmetric(vertical: 14),
                            ),
                            child: const Text(
                              'Lưu nháp',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: FilledButton(
                            onPressed: _saving
                                ? null
                                : () => _save(
                                      ContentSubmitMode.submitForReview,
                                    ),
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.spotifyGreen,
                              foregroundColor: Colors.black,
                              padding:
                                  const EdgeInsets.symmetric(vertical: 14),
                            ),
                            child: _saving
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.black,
                                    ),
                                  )
                                : const Text(
                                    'Gửi duyệt',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  String _fmtDuration(int seconds) {
    final m = seconds ~/ 60;
    final s = seconds % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }
}

/// Owns its TextEditingController so dialog dispose is safe.
class _AddArtistDialog extends StatefulWidget {
  const _AddArtistDialog({required this.existingArtists});

  final List<String> existingArtists;

  @override
  State<_AddArtistDialog> createState() => _AddArtistDialogState();
}

class _AddArtistDialogState extends State<_AddArtistDialog> {
  final _ctrl = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _submit() {
    final err = ContentValidators.validateArtistName(_ctrl.text);
    if (err != null) {
      setState(() => _error = err);
      return;
    }
    final trimmed = _ctrl.text.trim();
    if (widget.existingArtists.any(
      (a) => a.toLowerCase() == trimmed.toLowerCase(),
    )) {
      setState(() => _error = 'Nghệ sĩ đã được thêm.');
      return;
    }
    if (widget.existingArtists.length >= 5) {
      setState(() => _error = 'Tối đa 5 nghệ sĩ.');
      return;
    }
    Navigator.of(context).pop(trimmed);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.surface,
      title: const Text(
        'Thêm nghệ sĩ',
        style: TextStyle(color: AppColors.textPrimary),
      ),
      content: TextField(
        controller: _ctrl,
        autofocus: true,
        style: const TextStyle(color: AppColors.textPrimary),
        onSubmitted: (_) => _submit(),
        decoration: InputDecoration(
          hintText: 'Tên nghệ sĩ',
          errorText: _error,
          filled: true,
          fillColor: AppColors.background,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Hủy'),
        ),
        TextButton(
          onPressed: _submit,
          child: const Text(
            'Thêm',
            style: TextStyle(color: AppColors.spotifyGreen),
          ),
        ),
      ],
    );
  }
}
