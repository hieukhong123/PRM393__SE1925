import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../utils/app_theme.dart';
import '../widgets/mini_player_bar.dart';
import 'home_screen.dart';

/// Khung sườn chính của app sau khi đăng nhập: chứa [BottomNavigationBar]
/// và [MiniPlayerBar] dùng chung cho mọi tab, để không phải lặp lại
/// MiniPlayerBar ở từng màn hình con (Home, Search, Library...).
///
/// Hiện tại chỉ có tab Home hoạt động thật; Search và Library đang là
/// placeholder — thay bằng widget thật khi bạn tạo các màn hình đó.
class MainShell extends StatefulWidget {
  const MainShell({super.key, required this.user});

  final User user;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _currentIndex = 0;

  late final List<Widget> _tabs = [
    HomeScreen(user: widget.user),
    const _PlaceholderTab(
      icon: Icons.search,
      label: 'Tìm kiếm',
    ),
    const _PlaceholderTab(
      icon: Icons.library_music,
      label: 'Thư viện',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      // IndexedStack giữ nguyên state của từng tab khi chuyển qua lại,
      // khác với chỉ build lại widget mới mỗi lần đổi tab.
      body: IndexedStack(
        index: _currentIndex,
        children: _tabs,
      ),
      // MiniPlayerBar nằm ngay phía trên BottomNavigationBar, dùng chung
      // cho mọi tab — chỉ khai báo một lần duy nhất ở đây.
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const MiniPlayerBar(),
          BottomNavigationBar(
            currentIndex: _currentIndex,
            onTap: (index) => setState(() => _currentIndex = index),
            backgroundColor: AppColors.surface,
            selectedItemColor: AppColors.primaryGreen,
            unselectedItemColor: AppColors.textSecondary,
            type: BottomNavigationBarType.fixed,
            items: const [
              BottomNavigationBarItem(
                icon: Icon(Icons.home),
                label: 'Trang chủ',
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.search),
                label: 'Tìm kiếm',
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.library_music),
                label: 'Thư viện',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Widget tạm cho các tab chưa có màn hình thật.
/// Xoá đi và thay bằng SearchScreen()/LibraryScreen() khi bạn tạo xong.
class _PlaceholderTab extends StatelessWidget {
  const _PlaceholderTab({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 48, color: AppColors.textSecondary),
          const SizedBox(height: 12),
          Text('$label (sắp ra mắt)', style: AppTextStyles.subtitle),
        ],
      ),
    );
  }
}