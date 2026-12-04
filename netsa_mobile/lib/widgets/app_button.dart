import 'package:flutter/material.dart';

import '../core/constants/app_colors.dart';

class AppButton extends StatelessWidget {
  const AppButton({
    required this.label,
    required this.onPressed,
    this.variant = AppButtonVariant.primary,
    this.icon,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final AppButtonVariant variant;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final style = switch (variant) {
      AppButtonVariant.primary => ElevatedButton.styleFrom(
        backgroundColor: AppColors.purple,
        foregroundColor: Colors.white,
      ),
      AppButtonVariant.light => ElevatedButton.styleFrom(
        backgroundColor: AppColors.lightPurple,
        foregroundColor: AppColors.purple,
      ),
      AppButtonVariant.white => ElevatedButton.styleFrom(
        backgroundColor: Colors.white,
        foregroundColor: AppColors.purple,
      ),
      AppButtonVariant.danger => ElevatedButton.styleFrom(
        backgroundColor: AppColors.danger,
        foregroundColor: Colors.white,
      ),
    };
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        onPressed: onPressed,
        icon: icon == null ? const SizedBox.shrink() : Icon(icon, size: 19),
        label: Padding(
          padding: const EdgeInsets.symmetric(vertical: 7),
          child: Text(label),
        ),
        style: style.copyWith(
          elevation: const WidgetStatePropertyAll(0),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
          ),
        ),
      ),
    );
  }
}

enum AppButtonVariant { primary, light, white, danger }
