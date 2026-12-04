import 'package:flutter/material.dart';

import '../core/constants/app_colors.dart';

class AppCard extends StatelessWidget {
  const AppCard({
    required this.title,
    required this.onTap,
    this.subtitle,
    this.glyph = '♡',
    this.icon,
    this.tile = false,
    this.trailing,
    super.key,
  });

  final String title;
  final String? subtitle;
  final String glyph;
  final IconData? icon;
  final bool tile;
  final Widget? trailing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(tile ? 18 : 16),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: tile
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _Glyph(value: glyph, icon: icon),
                    const SizedBox(height: 10),
                    Text(title, style: Theme.of(context).textTheme.titleLarge),
                    if (subtitle != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        subtitle!,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ],
                  ],
                )
              : Row(
                  children: [
                    _Glyph(value: glyph, icon: icon),
                    const SizedBox(width: 13),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          if (subtitle != null) ...[
                            const SizedBox(height: 4),
                            Text(
                              subtitle!,
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                          ],
                        ],
                      ),
                    ),
                    ?trailing,
                    const Icon(Icons.chevron_right, color: AppColors.secondary),
                  ],
                ),
        ),
      ),
    );
  }
}

class _Glyph extends StatelessWidget {
  const _Glyph({required this.value, this.icon});

  final String value;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.lightPurple,
        borderRadius: BorderRadius.circular(12),
      ),
      child: icon != null
          ? Icon(icon, size: 22, color: AppColors.purple)
          : Text(
              value,
              style: const TextStyle(fontSize: 21, color: AppColors.purple),
            ),
    );
  }
}
