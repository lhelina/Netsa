import 'package:flutter/material.dart';

import '../core/constants/app_colors.dart';

class AppCard extends StatelessWidget {
  const AppCard({
    required this.title,
    required this.onTap,
    this.subtitle,
    this.icon,
    this.glyph = '♡',
    this.tile = false,
    this.trailing,
    super.key,
  });

  final String title;
  final String? subtitle;
  final IconData? icon;
  final String glyph;
  final bool tile;
  final Widget? trailing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final card = Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(17),
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: tile
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _Glyph(icon: icon, value: glyph),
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
                    _Glyph(icon: icon, value: glyph),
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
    if (tile) return card;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: card,
    );
  }
}

class _Glyph extends StatelessWidget {
  const _Glyph({this.icon, required this.value});

  final IconData? icon;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.lightBurgundy,
        borderRadius: BorderRadius.circular(12),
      ),
      child: icon != null
          ? Icon(icon, size: 21, color: AppColors.burgundy)
          : Text(
              value,
              style: const TextStyle(fontSize: 21, color: AppColors.burgundy),
            ),
    );
  }
}

class AppTileGrid extends StatelessWidget {
  const AppTileGrid({required this.tiles, super.key});

  final List<Widget> tiles;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var index = 0; index < tiles.length; index += 2) {
      final hasSecond = index + 1 < tiles.length;
      rows.add(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: tiles[index]),
              const SizedBox(width: 10),
              Expanded(
                child: hasSecond ? tiles[index + 1] : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      );
      if (index + 2 < tiles.length) {
        rows.add(const SizedBox(height: 10));
      }
    }
    return Column(children: rows);
  }
}
