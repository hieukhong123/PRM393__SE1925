import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../services/library_service.dart';
import '../utils/app_theme.dart';
import 'playlist_detail_screen.dart';

/// Màn hình "Đặt tên cho danh sách phát của bạn" — mở dạng fullscreen dialog
/// khi bấm tab "Tạo" ở thanh điều hướng dưới. Tên mặc định tự đánh số thứ
/// tự theo số playlist hiện có, giống hành vi của Spotify.
class CreatePlaylistScreen extends StatefulWidget {
  const CreatePlaylistScreen({super.key});

  @override
  State<CreatePlaylistScreen> createState() => _CreatePlaylistScreenState();
}

class _CreatePlaylistScreenState extends State<CreatePlaylistScreen> {
  late final TextEditingController _controller;
  bool _isCreating = false;

  String? get _uid => AuthService.instance.currentUser?.uid;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: 'Danh sách phát mới của tôi');
    _prefillDefaultName();
  }

  /// Đếm số playlist hiện có để đặt tên mặc định kiểu "Danh sách phát thứ
  /// N của tôi" — chỉ để trải nghiệm giống Spotify hơn, không bắt buộc
  /// người dùng phải giữ tên này.
  Future<void> _prefillDefaultName() async {
    final uid = _uid;
    if (uid == null) return;
    try {
      final snapshot = await LibraryService.instance.userPlaylistsStream(uid).first;
      final nextIndex = snapshot.length + 1;
      if (mounted) {
        final defaultName = 'Danh sách phát thứ $nextIndex của tôi';
        _controller.value = TextEditingValue(
          text: defaultName,
          selection: TextSelection(baseOffset: 0, extentOffset: defaultName.length),
        );
      }
    } catch (_) {
      // Giữ tên mặc định ban đầu nếu không đếm được, không chặn luồng tạo.
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _handleCreate() async {
    final uid = _uid;
    if (uid == null || _isCreating) return;

    setState(() => _isCreating = true);
    final user = AuthService.instance.currentUser;
    final ownerName = (user?.displayName?.isNotEmpty ?? false) ? user!.displayName! : (user?.email ?? '');

    final playlist = await LibraryService.instance.createPlaylist(
      uid,
      _controller.text,
      ownerName: ownerName,
    );

    if (!mounted) return;
    // Thay hẳn màn hình đặt tên bằng PlaylistDetailScreen — bấm back từ đó
    // sẽ quay lại đúng nơi người dùng bấm tab "Tạo" ban đầu (không quay lại
    // màn nhập tên nữa).
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => PlaylistDetailScreen(playlist: playlist)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Align(
              alignment: Alignment.topRight,
              child: IconButton(
                icon: const Icon(Icons.close, color: AppColors.textPrimary, size: 28),
                onPressed: () => Navigator.of(context).maybePop(),
              ),
            ),
            const SizedBox(height: 24),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 24),
              child: Text(
                'Đặt tên cho danh sách phát của bạn',
                style: TextStyle(color: AppColors.textPrimary, fontSize: 24, fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(height: 32),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: TextField(
                controller: _controller,
                autofocus: true,
                style: const TextStyle(color: AppColors.textPrimary, fontSize: 22, fontWeight: FontWeight.w700),
                cursorColor: AppColors.primaryGreen,
                decoration: const InputDecoration(
                  border: UnderlineInputBorder(borderSide: BorderSide(color: AppColors.border)),
                  enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: AppColors.border)),
                  focusedBorder: UnderlineInputBorder(borderSide: BorderSide(color: AppColors.primaryGreen, width: 2)),
                ),
                onSubmitted: (_) => _handleCreate(),
              ),
            ),
            const SizedBox(height: 40),
            Center(
              child: ElevatedButton(
                onPressed: _isCreating ? null : _handleCreate,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryGreen,
                  padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 14),
                  shape: const StadiumBorder(),
                ),
                child: _isCreating
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black),
                      )
                    : const Text('Tạo', style: TextStyle(color: Colors.black, fontWeight: FontWeight.w700, fontSize: 16)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
