import 'package:flutter/material.dart';

import '../utils/app_theme.dart';

/// Thanh điều hướng dưới cùng, tự vẽ thay vì dùng BottomNavigationBar mặc
/// định để chủ động canh khoảng cách/màu sắc giống Spotify (icon + label,
/// tab đang chọn màu trắng, không chọn màu xám).
class BottomNavBar extends StatelessWidget {
  const BottomNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  final int currentIndex;
  final ValueChanged<int> onTap;

  static const List<_NavItemData> _items = [
    _NavItemData(icon: Icons.home_filled, label: 'Trang chủ'),
    _NavItemData(icon: Icons.search, label: 'Tìm kiếm'),
    _NavItemData(icon: Icons.library_music_outlined, label: 'Thư viện'),
    _NavItemData(icon: Icons.add_circle_outline, label: 'Tạo'),
  ];

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.background,
        border: Border(top: BorderSide(color: AppColors.surface, width: 0.6)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 58,
          child: Row(
            children: List.generate(_items.length, (index) {
              final item = _items[index];
              final isSelected = index == currentIndex;
              final color = isSelected ? AppColors.textPrimary : AppColors.textSecondary;
              return Expanded(
                child: InkWell(
                  onTap: () => onTap(index),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(item.icon, color: color, size: 24),
                      const SizedBox(height: 4),
                      Text(
                        item.label,
                        style: TextStyle(
                          color: color,
                          fontSize: 11,
                          fontWeight: isSelected ? FontWeight.w700 : FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}

class _NavItemData {
  final IconData icon;
  final String label;
  const _NavItemData({required this.icon, required this.label});
}
