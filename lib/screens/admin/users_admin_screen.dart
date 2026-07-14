import 'dart:async';

import 'package:flutter/material.dart';

import '../../models/app_user.dart';
import '../../services/admin_user_service.dart';
import '../../utils/admin_user_guards.dart';
import '../../utils/app_theme.dart';
import '../../widgets/admin/admin_user_tile.dart';
import '../../widgets/admin/ban_user_dialog.dart';
import '../../widgets/admin/user_filter_chips.dart';
import 'user_detail_screen.dart';

/// UC-11 — Admin Users list: search, filter chips, Load More, Ban dialog.
class UsersAdminScreen extends StatefulWidget {
  const UsersAdminScreen({super.key, required this.currentAdmin});

  final AppUser currentAdmin;

  @override
  State<UsersAdminScreen> createState() => _UsersAdminScreenState();
}

class _UsersAdminScreenState extends State<UsersAdminScreen> {
  static const _pageSize = 5;

  final _searchController = TextEditingController();
  final _service = AdminUserService.instance;
  Timer? _debounce;

  AdminUserFilter _filter = AdminUserFilter.all;
  final List<AppUser> _users = [];
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = false;
  String _search = '';

  @override
  void initState() {
    super.initState();
    _reload();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      _search = AdminUserGuards.sanitizeSearch(value);
      _reload();
    });
  }

  Future<void> _reload() async {
    setState(() {
      _loading = true;
      _users.clear();
    });

    final result = await _service.listUsers(
      search: _search,
      filter: _filter,
      limit: _pageSize,
      offset: 0,
    );

    if (!mounted) return;
    setState(() {
      _users.addAll(result.users);
      _hasMore = result.hasMore;
      _loading = false;
    });
  }

  Future<void> _loadMore() async {
    if (_loadingMore || !_hasMore) return;
    setState(() => _loadingMore = true);

    final result = await _service.listUsers(
      search: _search,
      filter: _filter,
      limit: _pageSize,
      offset: _users.length,
    );

    if (!mounted) return;
    setState(() {
      _users.addAll(result.users);
      _hasMore = result.hasMore;
      _loadingMore = false;
    });
  }

  Future<void> _openDetail(AppUser user) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => UserDetailScreen(
          userId: user.uid,
          currentAdmin: widget.currentAdmin,
        ),
      ),
    );
    if (!mounted) return;
    await _reload();
  }

  Future<void> _onMenuAction(AppUser user, AdminUserMenuAction action) async {
    switch (action) {
      case AdminUserMenuAction.ban:
        final blocked = AdminUserGuards.banBlockedReason(
          actor: widget.currentAdmin,
          target: user,
        );
        if (blocked != null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(blocked)),
          );
          return;
        }
        final confirmed = await showBanUserDialog(context, user);
        if (!confirmed || !mounted) return;
        await _service.banUser(user.uid);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${user.username} đã bị khóa.')),
        );
        await _reload();
      case AdminUserMenuAction.unban:
        final unbanConfirmed = await showUnbanUserDialog(context, user);
        if (!unbanConfirmed || !mounted) return;
        await _service.unbanUser(user.uid);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${user.username} đã được mở khóa.')),
        );
        await _reload();
      case AdminUserMenuAction.changeRole:
        await _openDetail(user);
      case AdminUserMenuAction.viewDetail:
        await _openDetail(user);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Người dùng',
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _searchController,
                style: const TextStyle(color: AppColors.textPrimary),
                maxLength: AdminUserGuards.maxSearchLength,
                decoration: InputDecoration(
                  counterText: '',
                  hintText: 'Tìm theo email hoặc tên người dùng',
                  hintStyle: const TextStyle(color: AppColors.textSecondary),
                  prefixIcon: const Icon(
                    Icons.search,
                    color: AppColors.textSecondary,
                  ),
                  filled: true,
                  fillColor: AppColors.surface,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(
                      color: AppColors.spotifyGreen,
                      width: 1.5,
                    ),
                  ),
                ),
                textInputAction: TextInputAction.search,
                onChanged: _onSearchChanged,
              ),
              const SizedBox(height: 12),
              UserFilterChips(
                selected: _filter,
                onChanged: (filter) {
                  setState(() => _filter = filter);
                  _reload();
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: _loading
              ? const Center(
                  child: CircularProgressIndicator(
                    color: AppColors.spotifyGreen,
                  ),
                )
              : _users.isEmpty
                  ? const Center(
                      child: Text(
                        'Không tìm thấy người dùng',
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 0, 8, 24),
                      itemCount: _users.length + (_hasMore ? 1 : 0),
                      separatorBuilder: (_, index) {
                        if (index >= _users.length - 1 && _hasMore) {
                          return const SizedBox.shrink();
                        }
                        return const Divider(
                          height: 1,
                          color: AppColors.border,
                        );
                      },
                      itemBuilder: (context, index) {
                        if (index == _users.length) {
                          return Padding(
                            padding: const EdgeInsets.only(top: 16),
                            child: Center(
                              child: OutlinedButton(
                                onPressed: _loadingMore ? null : _loadMore,
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: AppColors.textPrimary,
                                  side: const BorderSide(
                                    color: AppColors.textPrimary,
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 28,
                                    vertical: 12,
                                  ),
                                ),
                                child: _loadingMore
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: AppColors.spotifyGreen,
                                        ),
                                      )
                                    : const Text(
                                        'Tải thêm',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                              ),
                            ),
                          );
                        }

                        final user = _users[index];
                        return AdminUserTile(
                          user: user,
                          onTap: () => _openDetail(user),
                          onMenuAction: (action) =>
                              _onMenuAction(user, action),
                        );
                      },
                    ),
        ),
      ],
    );
  }
}
