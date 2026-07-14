import 'package:flutter/material.dart';

import '../../models/app_user.dart';
import '../../utils/app_theme.dart';

enum AdminUserMenuAction { ban, unban, changeRole, viewDetail }

class AdminUserTile extends StatelessWidget {
  const AdminUserTile({
    super.key,
    required this.user,
    required this.onMenuAction,
    this.onTap,
  });

  final AppUser user;
  final ValueChanged<AdminUserMenuAction> onMenuAction;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final initial =
        user.username.isNotEmpty ? user.username[0].toUpperCase() : '?';
    final statusColor =
        user.isBanned ? AppColors.banRed : AppColors.spotifyGreen;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(8),
                  image: user.photoUrl != null
                      ? DecorationImage(
                          image: NetworkImage(user.photoUrl!),
                          fit: BoxFit.cover,
                        )
                      : null,
                ),
                alignment: Alignment.center,
                child: user.photoUrl == null
                    ? Text(
                        initial,
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      )
                    : null,
              ),
              Positioned(
                right: -2,
                bottom: -2,
                child: Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: statusColor,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.background, width: 2),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user.username,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  user.email,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 88,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                _RoleBadge(role: user.role),
                if (user.isBanned) ...[
                  const SizedBox(height: 4),
                  const _BannedBadge(),
                ],
              ],
            ),
          ),
          PopupMenuButton<AdminUserMenuAction>(
            icon: const Icon(Icons.more_vert, color: AppColors.textSecondary),
            color: AppColors.surface,
            onSelected: onMenuAction,
            itemBuilder: (context) => [
              if (user.isBanned)
                const PopupMenuItem(
                  value: AdminUserMenuAction.unban,
                  child: Text('Mở khóa'),
                )
              else
                const PopupMenuItem(
                  value: AdminUserMenuAction.ban,
                  child: Text('Khóa'),
                ),
              const PopupMenuItem(
                value: AdminUserMenuAction.changeRole,
                child: Text('Đổi vai trò'),
              ),
              const PopupMenuItem(
                value: AdminUserMenuAction.viewDetail,
                child: Text('Xem chi tiết'),
              ),
            ],
          ),
        ],
      ),
      ),
    );
  }
}

class _RoleBadge extends StatelessWidget {
  const _RoleBadge({required this.role});

  final String role;

  @override
  Widget build(BuildContext context) {
    final label = switch (role) {
      'admin' => 'ADMIN',
      'artist' => 'NGHỆ SĨ',
      _ => 'NGƯỜI DÙNG',
    };
    final isHighlighted = role == 'admin' || role == 'artist';
    final color =
        isHighlighted ? AppColors.spotifyGreen : AppColors.textPrimary;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: color),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}

class _BannedBadge extends StatelessWidget {
  const _BannedBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.banRed.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: AppColors.banRed),
      ),
      child: const Text(
        'ĐÃ KHÓA',
        style: TextStyle(
          color: AppColors.banRed,
          fontSize: 10,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}
