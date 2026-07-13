import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../models/artist_model.dart';
import '../utils/app_theme.dart';

/// Thẻ tròn 1 nghệ sĩ (ảnh đại diện tròn + tên căn giữa bên dưới), dùng
/// trong `ListView.builder` cuộn ngang ở section "Nghệ sĩ phổ biến".
class ArtistCircleCard extends StatelessWidget {
  const ArtistCircleCard({
    super.key,
    required this.artist,
    required this.onTap,
    this.diameter = 96,
  });

  final ArtistModel artist;
  final VoidCallback onTap;
  final double diameter;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: diameter + 8,
        child: Column(
          children: [
            ClipOval(
              child: CachedNetworkImage(
                imageUrl: artist.avatarUrl,
                width: diameter,
                height: diameter,
                fit: BoxFit.cover,
                placeholder: (context, url) => Container(
                  width: diameter,
                  height: diameter,
                  color: AppColors.surface,
                ),
                errorWidget: (context, url, error) => Container(
                  width: diameter,
                  height: diameter,
                  color: AppColors.surface,
                  child: const Icon(Icons.person, color: AppColors.textSecondary, size: 36),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              artist.name,
              style: AppTextStyles.label,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}
