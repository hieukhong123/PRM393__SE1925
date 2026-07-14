import 'package:flutter/material.dart';

import '../../models/content_item.dart';
import '../../utils/app_theme.dart';

class ContentStatusChips extends StatelessWidget {
  const ContentStatusChips({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  final ContentStatusFilter selected;
  final ValueChanged<ContentStatusFilter> onChanged;

  static const _items = <(ContentStatusFilter, String, Color?)>[
    (ContentStatusFilter.all, 'Tất cả', null),
    (ContentStatusFilter.draft, 'Nháp', AppColors.textSecondary),
    (ContentStatusFilter.pending, 'Chờ duyệt', AppColors.pendingOrange),
    (ContentStatusFilter.approved, 'Đã duyệt', AppColors.spotifyGreen),
    (ContentStatusFilter.rejected, 'Từ chối', AppColors.banRed),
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
          final (filter, label, dotColor) = _items[index];
          final isSelected = filter == selected;
          return FilterChip(
            selected: isSelected,
            showCheckmark: false,
            label: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (dotColor != null && !isSelected) ...[
                  Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: dotColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                ],
                Text(
                  label,
                  style: TextStyle(
                    color: isSelected ? Colors.black : AppColors.textPrimary,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ],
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
