import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../models/song_model.dart';
import '../utils/app_theme.dart';

/// Thẻ 1 bài hát dạng lưới — dùng cho section "Tất cả bài hát" ở Trang chủ.
/// Cùng kiểu trình bày với [AlbumCard] (ảnh vuông bo góc + tên + nghệ sĩ)
/// để đồng bộ giao diện, chỉ khác là không có nhãn loại ("Album"/"EP").
class SongGridCard extends StatelessWidget {
  const SongGridCard({super.key, required this.song, required this.onTap});

  final SongModel song;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 1,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: CachedNetworkImage(
                imageUrl: song.coverUrl,
                fit: BoxFit.cover,
                placeholder: (context, url) => Container(color: AppColors.surface),
                errorWidget: (context, url, error) => Container(
                  color: AppColors.surface,
                  child: const Icon(Icons.music_note, color: AppColors.textSecondary, size: 28),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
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
    );
  }
}
