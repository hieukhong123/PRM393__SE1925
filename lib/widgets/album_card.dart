import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../models/album_model.dart';
import '../utils/app_theme.dart';

/// Thẻ Album/EP/Single hiển thị trong ListView cuộn ngang ở Trang chủ.
class AlbumCard extends StatelessWidget {
  const AlbumCard({super.key, required this.album, required this.onTap, this.width = 152});

  final AlbumModel album;
  final VoidCallback onTap;
  final double width;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: width,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: CachedNetworkImage(
                imageUrl: album.coverUrl,
                width: width,
                height: width,
                fit: BoxFit.cover,
                placeholder: (context, url) => Container(
                  width: width,
                  height: width,
                  color: AppColors.surface,
                ),
                errorWidget: (context, url, error) => Container(
                  width: width,
                  height: width,
                  color: AppColors.surface,
                  child: const Icon(Icons.album, color: AppColors.textSecondary, size: 32),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(album.type, style: AppTextStyles.subtitle),
            const SizedBox(height: 2),
            Text(
              album.title,
              style: AppTextStyles.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 2),
            Text(
              album.artist,
              style: AppTextStyles.subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}
