import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../models/song_model.dart';
import '../services/audio_player_service.dart';
import '../services/auth_service.dart';
import '../utils/app_theme.dart';
import 'player_screen.dart';

/// Màn hình chính sau khi đăng nhập thành công (Home / UC-01).
///
/// Hiện tại chỉ hiển thị danh sách bài hát lấy từ collection `songs` trên
/// Firestore. Khi người dùng chạm vào 1 bài hát, cả danh sách sẽ được nạp
/// vào [AudioPlayerService] làm hàng đợi phát, sau đó mở [PlayerScreen].
///
/// TODO: thay bằng giao diện Home thật (banner, playlist gợi ý...) khi có
/// thiết kế chi tiết hơn.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.user});

  final User user;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        title: Text(
          'Xin chào, ${user.displayName ?? user.email ?? ''}',
          style: AppTextStyles.heading.copyWith(fontSize: 18),
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout, color: AppColors.textPrimary),
            onPressed: () => AuthService.instance.signOut(),
          ),
        ],
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        // Đổi tên collection nếu project của bạn đặt khác 'songs'.
        stream: FirebaseFirestore.instance.collection('songs').snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: AppColors.primaryGreen),
            );
          }
          if (snapshot.hasError) {
            return Center(
              child: Text(
                'Không tải được danh sách bài hát.',
                style: AppTextStyles.subtitle,
              ),
            );
          }

          final docs = snapshot.data?.docs ?? [];
          if (docs.isEmpty) {
            return const Center(
              child: Text('Chưa có bài hát nào.', style: AppTextStyles.subtitle),
            );
          }

          final songs = docs.map(SongModel.fromFirestore).toList();

          return ListView.separated(
            padding: const EdgeInsets.symmetric(vertical: 8),
            itemCount: songs.length,
            separatorBuilder: (_, __) => const Divider(
              color: AppColors.border,
              height: 1,
              indent: 72,
            ),
            itemBuilder: (context, index) {
              final song = songs[index];
              return ListTile(
                leading: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: CachedNetworkImage(
                    imageUrl: song.coverUrl,
                    width: 48,
                    height: 48,
                    fit: BoxFit.cover,
                    placeholder: (context, url) => Container(
                      width: 48,
                      height: 48,
                      color: AppColors.surface,
                    ),
                    errorWidget: (context, url, error) => Container(
                      width: 48,
                      height: 48,
                      color: AppColors.surface,
                      child: const Icon(Icons.music_note, color: AppColors.textSecondary),
                    ),
                  ),
                ),
                title: Text(
                  song.title,
                  style: AppTextStyles.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  song.artist,
                  style: AppTextStyles.subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                onTap: () async {
                  // Nạp cả danh sách hiện tại vào hàng đợi, bắt đầu phát từ
                  // đúng bài hát vừa chọn (initialIndex = index) rồi mở
                  // PlayerScreen để xem chi tiết + lyrics.
                  await AudioPlayerService.instance.loadQueue(
                    songs,
                    initialIndex: index,
                  );
                  if (context.mounted) {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const PlayerScreen()),
                    );
                  }
                },
              );
            },
          );
        },
      ),
    );
  }
}
