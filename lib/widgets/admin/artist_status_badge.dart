import 'package:flutter/material.dart';

import '../../models/admin_artist.dart';
import '../../utils/app_theme.dart';

class ArtistStatusBadge extends StatelessWidget {
  const ArtistStatusBadge({super.key, required this.status, this.compact = false});

  final ArtistApprovalStatus status;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final (label, color, filled) = switch (status) {
      ArtistApprovalStatus.pending => (
          status.badgeLabel,
          AppColors.pendingOrange,
          false,
        ),
      ArtistApprovalStatus.approved => (
          status.badgeLabel,
          AppColors.spotifyGreen,
          true,
        ),
      ArtistApprovalStatus.rejected => (
          status.badgeLabel,
          AppColors.banRed,
          false,
        ),
    };

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 10,
        vertical: compact ? 3 : 4,
      ),
      decoration: BoxDecoration(
        color: filled ? color : Colors.transparent,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: filled ? Colors.black : color,
          fontSize: compact ? 10 : 11,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.4,
        ),
      ),
    );
  }
}
