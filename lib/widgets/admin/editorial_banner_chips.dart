import 'package:flutter/material.dart';

import '../../models/content_item.dart';
import '../../utils/app_theme.dart';

class EditorialBannerChips extends StatelessWidget {
  const EditorialBannerChips({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  final EditorialBannerFilter selected;
  final ValueChanged<EditorialBannerFilter> onChanged;

  static const _items = <(EditorialBannerFilter, String)>[
    (EditorialBannerFilter.all, 'Tất cả'),
    (EditorialBannerFilter.onBanner, 'Hiện banner Trang chủ'),
    (EditorialBannerFilter.offBanner, 'Ẩn banner'),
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
