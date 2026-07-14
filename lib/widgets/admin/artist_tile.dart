import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../models/admin_artist.dart';
import '../../utils/app_theme.dart';
import 'artist_status_badge.dart';

enum ArtistMenuAction { viewDetail, approve, reject }

class ArtistTile extends StatelessWidget {
  const ArtistTile({
    super.key,
    required this.artist,
    required this.onMenuAction,
    this.onTap,
  });

  final AdminArtist artist;
  final ValueChanged<ArtistMenuAction> onMenuAction;
  final VoidCallback? onTap;

  Widget _avatar() {
    final url = artist.avatarUrl;
    if (url != null &&
        url.isNotEmpty &&
        (url.startsWith('http://') || url.startsWith('https://'))) {
      return ClipOval(
        child: CachedNetworkImage(
          imageUrl: url,
          width: 48,
          height: 48,
          fit: BoxFit.cover,
          errorWidget: (_, __, ___) => Icon(
            Icons.person,
            color: AppColors.textSecondary,
          ),
        ),
      );
    }
    return Icon(
      artist.hasAvatar ? Icons.person : Icons.person_outline,
      color: artist.hasAvatar
          ? AppColors.spotifyGreen
          : AppColors.textSecondary,
    );
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              radius: 24,
              backgroundColor: AppColors.surface,
              child: _avatar(),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          artist.stageName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                        ),
                      ),
                      if (artist.isVerified) ...[
                        const SizedBox(width: 6),
                        const Icon(
                          Icons.verified,
                          size: 16,
                          color: AppColors.spotifyGreen,
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Liên kết: ${artist.linkedEmail}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      ArtistStatusBadge(status: artist.status, compact: true),
                      if (artist.isApproved)
                        Text(
                          artist.uploadLabel,
                          style: TextStyle(
                            color: artist.allowUploads
                                ? AppColors.spotifyGreen
                                : AppColors.textSecondary,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            PopupMenuButton<ArtistMenuAction>(
              color: AppColors.surface,
              icon: const Icon(Icons.more_vert, color: AppColors.textSecondary),
              onSelected: onMenuAction,
              itemBuilder: (context) => [
                const PopupMenuItem(
                  value: ArtistMenuAction.viewDetail,
                  child: Text('Xem chi tiết'),
                ),
                if (artist.isPending) ...[
                  const PopupMenuItem(
                    value: ArtistMenuAction.approve,
                    child: Text('Duyệt'),
                  ),
                  const PopupMenuItem(
                    value: ArtistMenuAction.reject,
                    child: Text(
                      'Từ chối',
                      style: TextStyle(color: AppColors.banRed),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
