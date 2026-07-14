import 'package:flutter/material.dart';

import '../../models/admin_artist.dart';
import '../../utils/app_theme.dart';

/// Shared confirm / reject-reason dialogs for UC-15/16.
class ArtistReviewDialogs {
  ArtistReviewDialogs._();

  static const int minRejectionReasonLength = 5;
  static const int maxRejectionReasonLength = 500;

  /// Returns `true` if admin confirmed approval.
  static Future<bool> confirmApprove(
    BuildContext context,
    AdminArtist artist,
  ) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text(
          'Duyệt nghệ sĩ?',
          style: TextStyle(color: AppColors.textPrimary),
        ),
        content: Text(
          'Duyệt “${artist.stageName}”? Tài khoản ${artist.linkedEmail.isEmpty ? artist.linkedUserId : artist.linkedEmail} sẽ được gán vai trò nghệ sĩ.',
          style: AppTextStyles.subtitle,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Huỷ', style: AppTextStyles.subtitle),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text(
              'Duyệt',
              style: TextStyle(
                color: AppColors.spotifyGreen,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
    return result == true;
  }

  /// Returns trimmed reason if admin confirmed reject; otherwise null.
  static Future<String?> confirmReject(
    BuildContext context,
    AdminArtist artist,
  ) {
    return showDialog<String>(
      context: context,
      builder: (_) => _RejectArtistDialog(artist: artist),
    );
  }
}

/// Owns [TextEditingController] so it is disposed only after the route unmounts.
class _RejectArtistDialog extends StatefulWidget {
  const _RejectArtistDialog({required this.artist});

  final AdminArtist artist;

  @override
  State<_RejectArtistDialog> createState() => _RejectArtistDialogState();
}

class _RejectArtistDialogState extends State<_RejectArtistDialog> {
  final _reasonCtrl = TextEditingController();
  String? _fieldError;

  @override
  void dispose() {
    _reasonCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final reason = _reasonCtrl.text.trim();
    if (reason.length < ArtistReviewDialogs.minRejectionReasonLength) {
      setState(() {
        _fieldError =
            'Lý do từ chối phải từ ${ArtistReviewDialogs.minRejectionReasonLength} ký tự.';
      });
      return;
    }
    Navigator.of(context).pop(reason);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.surface,
      title: const Text(
        'Từ chối hồ sơ?',
        style: TextStyle(color: AppColors.textPrimary),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Từ chối “${widget.artist.stageName}”. Nhập lý do để người dùng biết cách chỉnh sửa khi đăng ký lại.',
              style: AppTextStyles.subtitle,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _reasonCtrl,
              maxLines: 3,
              maxLength: ArtistReviewDialogs.maxRejectionReasonLength,
              style: const TextStyle(color: AppColors.textPrimary),
              decoration: InputDecoration(
                labelText: 'Lý do từ chối',
                labelStyle: const TextStyle(color: AppColors.textSecondary),
                errorText: _fieldError,
                filled: true,
                fillColor: AppColors.background,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Huỷ', style: AppTextStyles.subtitle),
        ),
        TextButton(
          onPressed: _submit,
          child: const Text(
            'Từ chối',
            style: TextStyle(
              color: AppColors.banRed,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
  }
}
