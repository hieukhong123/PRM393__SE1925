import 'package:flutter/material.dart';

import '../../services/admin_user_service.dart';
import '../../utils/app_theme.dart';

class UserFilterChips extends StatelessWidget {
  const UserFilterChips({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  final AdminUserFilter selected;
  final ValueChanged<AdminUserFilter> onChanged;

  static const _items = <(AdminUserFilter, String)>[
    (AdminUserFilter.all, 'Tất cả'),
    (AdminUserFilter.active, 'Hoạt động'),
    (AdminUserFilter.banned, 'Đã khóa'),
    (AdminUserFilter.user, 'Người dùng'),
    (AdminUserFilter.artist, 'Nghệ sĩ'),
    (AdminUserFilter.admin, 'Admin'),
  ];

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _items.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final (filter, label) = _items[index];
          final isSelected = filter == selected;
          return FilterChip(
            selected: isSelected,
            showCheckmark: false,
            label: Text(
              label,
              style: TextStyle(
                color: isSelected ? Colors.black : AppColors.textPrimary,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
            selectedColor: AppColors.spotifyGreen,
            backgroundColor: AppColors.surface,
            side: BorderSide(
              color: isSelected ? AppColors.spotifyGreen : AppColors.border,
            ),
            onSelected: (_) => onChanged(filter),
          );
        },
      ),
    );
  }
}
