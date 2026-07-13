import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../models/song_model.dart';
import '../utils/app_theme.dart';

/// Dòng bài hát trong danh sách gợi ý để thêm vào playlist — ảnh bìa nhỏ
/// (bo góc nhẹ, có icon play mờ đè lên giống ảnh mẫu Spotify), tên bài hát,
/// nghệ sĩ, và nút tròn "+" ở cuối (đổi thành dấu tick xanh nếu bài hát đã
/// có sẵn trong playlist).
class SuggestedSongRow extends StatelessWidget {
  const SuggestedSongRow({
    super.key,
    required this.song,
    required this.isAdded,
    required this.onAddTap,
    this.onTitleTap,
  });

  final SongModel song;
  final bool isAdded;
  final VoidCallback onAddTap;
  final VoidCallback? onTitleTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTitleTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  CachedNetworkImage(
                    imageUrl: song.coverUrl,
                    width: 48,
                    height: 48,
                    fit: BoxFit.cover,
                    placeholder: (context, url) => Container(width: 48, height: 48, color: AppColors.surface),
                    errorWidget: (context, url, error) => Container(
                      width: 48,
                      height: 48,
                      color: AppColors.surface,
                      child: const Icon(Icons.music_note, color: AppColors.textSecondary, size: 20),
                    ),
                  ),
                  Container(
                    width: 48,
                    height: 48,
                    color: Colors.black26,
                    child: const Icon(Icons.play_arrow, color: Colors.white, size: 20),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    song.title,
                    style: AppTextStyles.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    song.artist,
                    style: AppTextStyles.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            IconButton(
              icon: Icon(
                isAdded ? Icons.check_circle : Icons.add_circle_outline,
                color: isAdded ? AppColors.primaryGreen : AppColors.textPrimary,
              ),
              onPressed: isAdded ? null : onAddTap,
            ),
          ],
        ),
      ),
    );
  }
}
