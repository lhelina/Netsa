import 'package:flutter/material.dart';

import '../core/constants/app_colors.dart';

class AppCheckRow extends StatelessWidget {
  const AppCheckRow({
    required this.title,
    required this.value,
    required this.onChanged,
    super.key,
  });

  final String title;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return CheckboxListTile(
      value: value,
      onChanged: (value) => onChanged(value ?? false),
      title: Text(title, style: const TextStyle(color: AppColors.text)),
      controlAffinity: ListTileControlAffinity.leading,
      contentPadding: EdgeInsets.zero,
      activeColor: AppColors.secondary,
    );
  }
}
