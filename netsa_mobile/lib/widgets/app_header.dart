import 'package:flutter/material.dart';

import '../core/constants/app_colors.dart';

class AppHeader extends StatelessWidget {
  const AppHeader({
    required this.kicker,
    required this.title,
    required this.onBack,
    required this.onQuickExit,
    this.description,
    this.backLabel = 'Back',
    this.quickExitLabel = 'Quick exit to calculator',
    super.key,
  });

  final String kicker;
  final String title;
  final String? description;
  final String backLabel;
  final String quickExitLabel;
  final VoidCallback onBack;
  final VoidCallback onQuickExit;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _RoundButton(
              icon: Icons.arrow_back,
              label: backLabel,
              onPressed: onBack,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                kicker.toUpperCase(),
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppColors.secondary,
                  fontSize: 10,
                  letterSpacing: 1.8,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(width: 8),
            _RoundButton(
              icon: Icons.exit_to_app_rounded,
              label: quickExitLabel,
              onPressed: onQuickExit,
            ),
          ],
        ),
        const SizedBox(height: 20),
        Text(title, style: Theme.of(context).textTheme.headlineLarge),
        if (description != null && description!.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(description!, style: Theme.of(context).textTheme.bodyMedium),
        ],
        const SizedBox(height: 20),
      ],
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: label,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        backgroundColor: AppColors.lightBurgundy,
        foregroundColor: AppColors.burgundy,
        fixedSize: const Size(40, 40),
      ),
      icon: Icon(icon, size: 20),
    );
  }
}
