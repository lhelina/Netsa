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
        backgroundColor: AppColors.primaryButton,
        foregroundColor: Colors.white,
      ),
      AppButtonVariant.light => ElevatedButton.styleFrom(
        backgroundColor: AppColors.lightBurgundy,
        foregroundColor: AppColors.burgundy,
      ),
      AppButtonVariant.white => ElevatedButton.styleFrom(
        backgroundColor: Colors.white,
        foregroundColor: AppColors.burgundy,
      ),
      AppButtonVariant.danger => ElevatedButton.styleFrom(
        backgroundColor: AppColors.danger,
        foregroundColor: Colors.white,
      ),
    };
    final buttonStyle = style.copyWith(
      elevation: const WidgetStatePropertyAll(0),
      shape: WidgetStatePropertyAll(
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
      ),
    );
    final labelWidget = Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Text(label),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: SizedBox(
        width: double.infinity,
        child: icon == null
            ? ElevatedButton(
                onPressed: onPressed,
                style: buttonStyle,
                child: labelWidget,
              )
            : ElevatedButton.icon(
                onPressed: onPressed,
                icon: Icon(icon, size: 19),
                label: labelWidget,
                style: buttonStyle,
              ),
      ),
    );
  }
}

enum AppButtonVariant { primary, light, white, danger }
