import 'package:flutter/material.dart';

import '../../models/app_user.dart';
import '../../services/auth_service.dart';
import '../../utils/app_theme.dart';
import '../../widgets/mini_player_bar.dart';
import '../home_screen.dart';
import '../profile_screen.dart';
import 'artists_admin_screen.dart';
import 'content_admin_screen.dart';
import 'users_admin_screen.dart';

/// Provides enter/exit listen mode for widgets under [AdminShell].
/// Also exposes [active] because pushed routes (e.g. Profile) sit above the
/// shell route and cannot read [InheritedWidget] from it.
class AdminShellScope extends InheritedWidget {
  const AdminShellScope({
    super.key,
    required this.enterListenMode,
    required this.exitListenMode,
    required this.isListenMode,
    required this.refreshAdmin,
    required super.child,
  });

  final VoidCallback enterListenMode;
  final VoidCallback exitListenMode;
  final bool isListenMode;
  final Future<void> Function() refreshAdmin;

  /// Current shell callbacks while an [AdminShell] is mounted.
  static AdminShellScope? active;

  static AdminShellScope? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<AdminShellScope>() ??
        active;
  }

  static AdminShellScope of(BuildContext context) {
    final scope = maybeOf(context);
    assert(scope != null, 'AdminShellScope not found');
    return scope!;
  }

  @override
  bool updateShouldNotify(AdminShellScope oldWidget) {
    return isListenMode != oldWidget.isListenMode;
  }
}

/// MusicAdmin shell: admin tabs + listen mode (full HomeScreen).
class AdminShell extends StatefulWidget {
  const AdminShell({super.key, required this.admin});

  final AppUser admin;

  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  late AppUser _admin;
  int _tabIndex = 0;
  bool _listenMode = false;

  static const _adminTitles = ['Người dùng', 'Nội dung', 'Nghệ sĩ', 'Trang chủ'];

  @override
  void initState() {
    super.initState();
    _admin = widget.admin;
  }

  void _enterListenMode() {
    setState(() {
      _listenMode = true;
      _tabIndex = 3;
    });
  }

  void _exitListenMode() {
    setState(() {
      _listenMode = false;
      if (_tabIndex == 3) _tabIndex = 0;
    });
  }

  Future<void> _refreshAdmin() async {
    final updated = await AuthService.instance.fetchAppUser(_admin.uid);
    if (updated != null && mounted) {
      setState(() => _admin = updated);
    }
  }

  Future<void> _openProfile() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const ProfileScreen()),
    );
    await _refreshAdmin();
  }

  @override
  Widget build(BuildContext context) {
    final scope = AdminShellScope(
      enterListenMode: _enterListenMode,
      exitListenMode: _exitListenMode,
      isListenMode: _listenMode,
      refreshAdmin: _refreshAdmin,
      child: _listenMode
          ? const HomeScreen()
          : Scaffold(
              backgroundColor: AppColors.background,
              appBar: AppBar(
                backgroundColor: AppColors.background,
                elevation: 0,
                centerTitle: true,
                title: const Text(
                  'MusicAdmin',
                  style: TextStyle(
                    color: AppColors.primaryGreen,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.2,
                  ),
                ),
                iconTheme: const IconThemeData(color: AppColors.textPrimary),
              ),
              drawer: _AdminDrawer(
                admin: _admin,
                onOpenProfile: () {
                  Navigator.of(context).pop();
                  _openProfile();
                },
                onListenMusic: () {
                  Navigator.of(context).pop();
                  _enterListenMode();
                },
              ),
              body: IndexedStack(
                index: _tabIndex.clamp(0, 2),
                children: [
                  UsersAdminScreen(currentAdmin: _admin),
                  const ContentAdminScreen(),
                  const ArtistsAdminScreen(),
                ],
              ),
              bottomNavigationBar: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const MiniPlayerBar(),
                  NavigationBar(
                    selectedIndex: _tabIndex > 2 ? 0 : _tabIndex,
                    backgroundColor: AppColors.surface,
                    indicatorColor:
                        AppColors.spotifyGreen.withValues(alpha: 0.35),
                    labelBehavior:
                        NavigationDestinationLabelBehavior.alwaysShow,
                    onDestinationSelected: (i) {
                      if (i == 3) {
                        _enterListenMode();
                        return;
                      }
                      setState(() => _tabIndex = i);
                    },
                    destinations: [
                      NavigationDestination(
                        icon: const Icon(Icons.people_outline),
                        selectedIcon: const Icon(
                          Icons.people,
                          color: AppColors.spotifyGreen,
                        ),
                        label: _adminTitles[0],
                      ),
                      NavigationDestination(
                        icon: const Icon(Icons.library_music_outlined),
                        selectedIcon: const Icon(
                          Icons.library_music,
                          color: AppColors.spotifyGreen,
                        ),
                        label: _adminTitles[1],
                      ),
                      NavigationDestination(
                        icon: const Icon(Icons.mic_none_outlined),
                        selectedIcon: const Icon(
                          Icons.mic,
                          color: AppColors.spotifyGreen,
                        ),
                        label: _adminTitles[2],
                      ),
                      NavigationDestination(
                        icon: const Icon(Icons.home_outlined),
                        selectedIcon: const Icon(
                          Icons.home,
                          color: AppColors.spotifyGreen,
                        ),
                        label: _adminTitles[3],
                      ),
                    ],
                  ),
                ],
              ),
            ),
    );
    AdminShellScope.active = scope;
    return scope;
  }

  @override
  void dispose() {
    AdminShellScope.active = null;
    super.dispose();
  }
}

class _AdminDrawer extends StatelessWidget {
  const _AdminDrawer({
    required this.admin,
    required this.onOpenProfile,
    required this.onListenMusic,
  });

  final AppUser admin;
  final VoidCallback onOpenProfile;
  final VoidCallback onListenMusic;

  @override
  Widget build(BuildContext context) {
    return Drawer(
      backgroundColor: AppColors.surface,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'MusicAdmin',
                style: TextStyle(
                  color: AppColors.primaryGreen,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 24),
              CircleAvatar(
                radius: 28,
                backgroundColor: AppColors.border,
                backgroundImage:
                    admin.photoUrl != null ? NetworkImage(admin.photoUrl!) : null,
                child: admin.photoUrl == null
                    ? Text(
                        admin.username.isNotEmpty
                            ? admin.username[0].toUpperCase()
                            : '?',
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                        ),
                      )
                    : null,
              ),
              const SizedBox(height: 12),
              Text(
                admin.username,
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                admin.email,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  border: Border.all(color: AppColors.spotifyGreen),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Text(
                  'ADMIN',
                  style: TextStyle(
                    color: AppColors.spotifyGreen,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                  ),
                ),
              ),
              const SizedBox(height: 24),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(
                  Icons.manage_accounts_outlined,
                  color: AppColors.textPrimary,
                ),
                title: const Text(
                  'Tài khoản',
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                onTap: onOpenProfile,
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(
                  Icons.home_outlined,
                  color: AppColors.textPrimary,
                ),
                title: const Text(
                  'Nghe nhạc',
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                onTap: onListenMusic,
              ),
              const Spacer(),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () async {
                    Navigator.of(context).pop();
                    await AuthService.instance.signOut();
                  },
                  icon: const Icon(Icons.logout, color: AppColors.textPrimary),
                  label: const Text(
                    'Logout',
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: AppColors.border),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
