import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../models/content_item.dart';
import '../../utils/app_theme.dart';

enum ContentItemMenuAction { edit, delete, approve, reject }

class ContentItemTile extends StatelessWidget {
  const ContentItemTile({
    super.key,
    required this.item,
    required this.onMenuAction,
    this.onTap,
  });

  final ContentItem item;
  final ValueChanged<ContentItemMenuAction> onMenuAction;
  final VoidCallback? onTap;

  Color get _statusColor {
    return switch (item.status) {
      ContentStatus.draft => AppColors.textPrimary,
      ContentStatus.pendingReview => AppColors.pendingOrange,
      ContentStatus.approved => AppColors.spotifyGreen,
      ContentStatus.rejected => AppColors.banRed,
    };
  }

  Widget _cover() {
    final url = item.coverUrl;
    if (url != null &&
        url.isNotEmpty &&
        (url.startsWith('http://') || url.startsWith('https://'))) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: CachedNetworkImage(
          imageUrl: url,
          width: 56,
          height: 56,
          fit: BoxFit.cover,
          errorWidget: (_, __, ___) => const Icon(
            Icons.music_note,
            color: AppColors.textSecondary,
          ),
        ),
      );
    }
    return const Icon(Icons.music_note, color: AppColors.textSecondary);
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(8),
              ),
              clipBehavior: Clip.antiAlias,
              child: _cover(),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    item.artistsLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    item.type.badgeLabel,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.4,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: _statusColor),
              ),
              child: Text(
                item.status.badgeLabel,
                style: TextStyle(
                  color: _statusColor,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.4,
                ),
              ),
            ),
            PopupMenuButton<ContentItemMenuAction>(
              icon: const Icon(Icons.more_vert, color: AppColors.textSecondary),
              color: AppColors.surface,
              onSelected: onMenuAction,
              itemBuilder: (context) => [
                const PopupMenuItem(
                  value: ContentItemMenuAction.edit,
                  child: Text('Sửa'),
                ),
                if (item.status == ContentStatus.pendingReview) ...[
                  const PopupMenuItem(
                    value: ContentItemMenuAction.approve,
                    child: Text('Duyệt'),
                  ),
                  const PopupMenuItem(
                    value: ContentItemMenuAction.reject,
                    child: Text('Từ chối'),
                  ),
                ],
                const PopupMenuItem(
                  value: ContentItemMenuAction.delete,
                  child: Text('Xóa'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
