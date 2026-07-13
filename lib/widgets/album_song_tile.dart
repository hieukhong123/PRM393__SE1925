import 'package:flutter/material.dart';

import '../models/song_model.dart';
import '../utils/app_theme.dart';

/// Dòng bài hát trong danh sách bài hát của Album — chỉ hiện tên bài hát
/// (trắng, đậm) và tên nghệ sĩ (xám), không có ảnh bìa/số thứ tự (vì cả
/// danh sách đã dùng chung 1 ảnh bìa album lớn ở đầu trang rồi).
class AlbumSongTile extends StatelessWidget {
  const AlbumSongTile({
    super.key,
    required this.song,
    required this.onTap,
    this.onMoreTap,
  });

  final SongModel song;
  final VoidCallback onTap;
  final VoidCallback? onMoreTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    song.title,
                    style: AppTextStyles.label.copyWith(fontSize: 16),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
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
              icon: const Icon(Icons.more_vert, color: AppColors.textSecondary),
              onPressed: onMoreTap,
            ),
          ],
        ),
      ),
    );
  }
}
