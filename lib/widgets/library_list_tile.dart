import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../utils/app_theme.dart';

/// 1 dòng trong danh sách "Gần đây" ở Thư viện — dùng chung cho cả Playlist
/// (ảnh vuông), Nghệ sĩ (ảnh tròn), và Album (ảnh vuông), chỉ khác nhau ở
/// [isCircle] và [subtitle].
class LibraryListTile extends StatelessWidget {
  const LibraryListTile({
    super.key,
    required this.title,
    required this.subtitle,
    required this.imageUrl,
    required this.onTap,
    this.isCircle = false,
    this.placeholderIcon = Icons.music_note,
  });

  final String title;
  final String subtitle;
  final String imageUrl;
  final VoidCallback onTap;
  final bool isCircle;
  final IconData placeholderIcon;

  @override
  Widget build(BuildContext context) {
    final image = imageUrl.isEmpty
        ? Container(
            width: 56,
            height: 56,
            color: AppColors.surface,
            child: Icon(placeholderIcon, color: AppColors.textSecondary, size: 24),
          )
        : CachedNetworkImage(
            imageUrl: imageUrl,
            width: 56,
            height: 56,
            fit: BoxFit.cover,
            placeholder: (context, url) => Container(width: 56, height: 56, color: AppColors.surface),
            errorWidget: (context, url, error) => Container(
              width: 56,
              height: 56,
              color: AppColors.surface,
              child: Icon(placeholderIcon, color: AppColors.textSecondary, size: 24),
            ),
          );

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          children: [
            isCircle ? ClipOval(child: image) : ClipRRect(borderRadius: BorderRadius.circular(4), child: image),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppTextStyles.label.copyWith(fontSize: 16),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: AppTextStyles.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
