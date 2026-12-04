import 'package:flutter/material.dart';

import '../core/constants/app_colors.dart';
import '../models/support_provider.dart';
import 'app_card.dart';

IconData providerCategoryIcon(String category) =>
    switch (category.toUpperCase()) {
      'LEGAL' => Icons.balance_rounded,
      'HEALTH' => Icons.medical_services_outlined,
      'SHELTER' => Icons.night_shelter_outlined,
      'COUNSELING' => Icons.psychology_outlined,
      _ => Icons.volunteer_activism_outlined,
    };

class ProviderCard extends StatelessWidget {
  const ProviderCard({
    required this.provider,
    required this.onTap,
    super.key,
  });

  final SupportProvider provider;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final primaryCategory = provider.services.isNotEmpty
        ? provider.services.first.category
        : provider.organizationType;
    final details = <String>[
      if (provider.locationLabel.isNotEmpty) provider.locationLabel,
      if (provider.distanceKm != null)
        '${provider.distanceKm!.toStringAsFixed(1)} km',
      if (provider.availabilityStatus != 'UNKNOWN')
        provider.availabilityStatus.toLowerCase(),
      if (provider.referralEnabled) 'Online referral',
    ];
    return AppCard(
      icon: providerCategoryIcon(primaryCategory),
      title: provider.organizationName,
      subtitle: details.join(' · '),
      trailing: const Icon(
        Icons.verified_outlined,
        size: 18,
        color: AppColors.secondary,
      ),
      onTap: onTap,
    );
  }
}
