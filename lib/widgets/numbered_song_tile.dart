import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../models/song_model.dart';
import '../utils/app_theme.dart';

/// Dòng bài hát có đánh số thứ tự (1, 2, 3...) + ảnh bìa vuông nhỏ + tên
/// bài hát + số lượt nghe + icon "...". Dùng cho danh sách "Phổ biến"
/// ở ArtistDetailScreen (giống danh sách top bài hát của nghệ sĩ trên Spotify).
class NumberedSongTile extends StatelessWidget {
  const NumberedSongTile({
    super.key,
    required this.index,
    required this.song,
    required this.onTap,
    this.onMoreTap,
  });

  final int index;
  final SongModel song;
  final VoidCallback onTap;
  final VoidCallback? onMoreTap;

  /// "8.505.336" — định dạng số có dấu chấm ngăn cách hàng nghìn.
  String get _formattedPlayCount {
    final raw = song.playCount.toString();
    final buffer = StringBuffer();
    for (int i = 0; i < raw.length; i++) {
      final remaining = raw.length - i;
      buffer.write(raw[i]);
      if (remaining > 1 && remaining % 3 == 1) buffer.write('.');
    }
    return buffer.toString();
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          children: [
            SizedBox(
              width: 28,
              child: Text(
                '$index',
                style: AppTextStyles.subtitle.copyWith(fontSize: 16),
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(width: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: CachedNetworkImage(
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
                  Text(_formattedPlayCount, style: AppTextStyles.subtitle),
                ],
              ),
            ),
            if (onMoreTap != null)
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
