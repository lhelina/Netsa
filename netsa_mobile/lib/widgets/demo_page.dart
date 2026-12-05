import 'package:flutter/material.dart';

import '../core/constants/app_colors.dart';
import '../services/app_state.dart';
import 'app_header.dart';

class DemoPage extends StatelessWidget {
  const DemoPage({
    required this.state,
    required this.children,
    this.kicker,
    this.title,
    this.description,
    this.header = true,
    super.key,
  }) : assert(!header || (kicker != null && title != null));

  final AppState state;
  final String? kicker;
  final String? title;
  final String? description;
  final List<Widget> children;
  final bool header;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 15, 20, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (header)
              AppHeader(
                kicker: state.tr(kicker!),
                title: state.tr(title!),
                description: description == null ? null : state.tr(description!),
                backLabel: state.tr('Back'),
                quickExitLabel: state.tr('Quick exit to calculator'),
                onBack: state.goBack,
                onQuickExit: () => state.navigate('disguise'),
              )
            else if (kicker != null || title != null || description != null) ...[
              if (kicker != null) ...[
                Text(
                  state.tr(kicker!).toUpperCase(),
                  style: const TextStyle(
                    color: AppColors.secondary,
                    fontSize: 10,
                    letterSpacing: 2,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
              ],
              if (title != null)
                Text(
                  state.tr(title!),
                  style: Theme.of(context).textTheme.headlineLarge,
                ),
              if (description != null) ...[
                const SizedBox(height: 8),
                Text(
                  state.tr(description!),
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
              const SizedBox(height: 20),
            ],
            ...children,
          ],
        ),
      ),
    );
  }
}
