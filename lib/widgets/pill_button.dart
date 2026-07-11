import 'package:flutter/material.dart';
import '../utils/app_theme.dart';

/// Nút bo tròn dùng cho toàn bộ luồng đăng nhập / đăng ký,
/// mô phỏng theo nút "Đăng ký miễn phí" / "Đăng nhập" của Spotify.
class PillButton extends StatelessWidget {
  final String text;
  final VoidCallback? onPressed;
  final bool filled; // true = nền xanh lá, false = viền trắng
  final bool isLoading;

  const PillButton({
    super.key,
    required this.text,
    required this.onPressed,
    this.filled = true,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: ElevatedButton(
        onPressed: isLoading ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: filled ? AppColors.primaryGreen : Colors.transparent,
          foregroundColor: filled ? Colors.black : Colors.white,
          side: filled ? null : const BorderSide(color: AppColors.border),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
          ),
          elevation: 0,
        ),
        child: isLoading
            ? const SizedBox(
                height: 22,
                width: 22,
                child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.black),
              )
            : Text(
                text,
                style: filled ? AppTextStyles.buttonTextDark : AppTextStyles.buttonTextLight,
              ),
      ),
    );
  }
}
