import 'package:flutter/material.dart';

import '../../models/content_item.dart';
import '../../utils/app_theme.dart';

class ContentTypeTabs extends StatelessWidget {
  const ContentTypeTabs({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  final ContentListTab selected;
  final ValueChanged<ContentListTab> onChanged;

  static const _tabs = <(ContentListTab, String)>[
    (ContentListTab.songs, 'Bài hát'),
    (ContentListTab.albums, 'Album'),
    (ContentListTab.singles, 'Đĩa đơn'),
    (ContentListTab.podcasts, 'Podcast'),
    (ContentListTab.editorials, 'Chọn lọc'),
  ];

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 40,
      child: Row(
        children: [
          for (var i = 0; i < _tabs.length; i++) ...[
            if (i > 0) const SizedBox(width: 4),
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onChanged(_tabs[i].$1),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text(
                      _tabs[i].$2,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: _tabs[i].$1 == selected
                            ? AppColors.spotifyGreen
                            : AppColors.textSecondary,
                        fontWeight: _tabs[i].$1 == selected
                            ? FontWeight.w800
                            : FontWeight.w500,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      height: 2,
                      width: double.infinity,
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      color: _tabs[i].$1 == selected
                          ? AppColors.spotifyGreen
                          : Colors.transparent,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
