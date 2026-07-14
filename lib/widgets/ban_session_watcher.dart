import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../screens/welcome_screen.dart';
import '../services/auth_service.dart';
import '../utils/app_theme.dart';

/// Lắng nghe `users/{uid}.isBanned` realtime; khi bị khóa → signOut + Welcome.
class BanSessionWatcher extends StatefulWidget {
  const BanSessionWatcher({super.key, required this.child});

  final Widget child;

  @override
  State<BanSessionWatcher> createState() => _BanSessionWatcherState();
}

class _BanSessionWatcherState extends State<BanSessionWatcher> {
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _sub;
  bool _handlingBan = false;

  @override
  void initState() {
    super.initState();
    _startWatching();
  }

  void _startWatching() {
    final uid = AuthService.instance.currentUser?.uid;
    if (uid == null) return;

    _sub = FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .snapshots()
        .listen(_onSnapshot, onError: (_) {});
  }

  Future<void> _onSnapshot(DocumentSnapshot<Map<String, dynamic>> snap) async {
    if (_handlingBan || !mounted) return;
    final data = snap.data();
    if (data == null || data['isBanned'] != true) return;

    _handlingBan = true;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    await _sub?.cancel();
    _sub = null;

    await AuthService.instance.signOut();

    navigator.pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const WelcomeScreen()),
      (route) => false,
    );

    messenger
      ..clearSnackBars()
      ..showSnackBar(
        const SnackBar(
          content: Text('Tài khoản của bạn đã bị khóa.'),
          backgroundColor: AppColors.error,
        ),
      );
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
