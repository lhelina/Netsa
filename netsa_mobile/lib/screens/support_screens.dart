import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/constants/app_colors.dart';
import '../models/demo_referral.dart';
import '../models/support_provider.dart';
import '../services/app_state.dart';
import '../widgets/app_button.dart';
import '../widgets/app_card.dart';
import '../widgets/app_choice_chip.dart';
import '../widgets/app_input.dart';
import '../widgets/app_note.dart';
import '../widgets/demo_page.dart';
import '../widgets/provider_card.dart';

const supportCategories = ['Legal', 'Health', 'Shelter', 'Counseling'];

IconData _categoryIcon(String category) => switch (category.toUpperCase()) {
  'LEGAL' => Icons.balance_rounded,
  'HEALTH' => Icons.medical_services_outlined,
  'SHELTER' => Icons.night_shelter_outlined,
  'COUNSELING' => Icons.psychology_outlined,
  _ => Icons.volunteer_activism_outlined,
};

class PathwaysScreen extends StatelessWidget {
  const PathwaysScreen({required this.state, super.key});

  final AppState state;

  @override
  Widget build(BuildContext context) => DemoPage(
    state: state,
    kicker: 'Support',
    title: 'What would help today?',
    description:
        'Choose what you need. You do not need to disclose what happened.',
    children: [
      AppTileGrid(
        tiles: [
          _ServiceTile(
            title: 'Physical safety',
            detail: 'Urgent help and protection',
            icon: Icons.shield_outlined,
            onTap: () => state.navigate('physical'),
          ),
          _ServiceTile(
            title: 'Online violence',
            detail: 'Threats and digital safety',
            icon: Icons.phonelink_lock_outlined,
            onTap: () => state.navigate('digital'),
          ),
          _ServiceTile(
            title: 'Sexual violence',
            detail: 'Medical care and recovery',
            icon: Icons.healing_outlined,
            onTap: () => state.navigate('sexual'),
          ),
          _ServiceTile(
            title: 'Emotional support',
            detail: 'Guidance and counseling',
            icon: Icons.psychology_outlined,
            onTap: () => state.navigate('chat'),
          ),
        ],
      ),
      const SizedBox(height: 12),
      AppCard(
        icon: Icons.volunteer_activism_outlined,
        title: 'Browse all services',
        subtitle: 'Legal, healthcare, shelter and counseling',
        onTap: () => state.navigate('support'),
      ),
      AppCard(
        icon: Icons.chat_bubble_outline_rounded,
        title: 'Talk to Netsa',
        subtitle: 'Private assistant',
        onTap: () => state.navigate('chat'),
      ),
    ],
  );
}

class SupportDirectoryScreen extends StatefulWidget {
  const SupportDirectoryScreen({required this.state, super.key});

  final AppState state;

  @override
  State<SupportDirectoryScreen> createState() => _SupportDirectoryScreenState();
}

class _SupportDirectoryScreenState extends State<SupportDirectoryScreen> {
  late final TextEditingController _search;

  @override
  void initState() {
    super.initState();
    _search = TextEditingController(text: widget.state.providerSearchQuery);
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final visibleCategories = widget.state.directoryFilter == 'All'
        ? supportCategories
        : [widget.state.directoryFilter];
    return DemoPage(
      state: widget.state,
      kicker: 'Support directory',
      title: 'Find the right support.',
      children: [
        AppInput(
          controller: _search,
          label: 'Search verified organizations',
          hint: 'Name, city, or service type',
          onChanged: widget.state.setProviderSearchQuery,
        ),
        AppButton(
          label: widget.state.providersLoading
              ? 'Searching…'
              : 'Search directory',
          variant: AppButtonVariant.light,
          onPressed: widget.state.providersLoading
              ? null
              : () => widget.state.loadSupportDirectory(),
        ),
        const SizedBox(height: 8),
        Wrap(
          children: [
            for (final filter in ['All', ...supportCategories])
              AppChoiceChip(
                label: filter,
                selected: widget.state.directoryFilter == filter,
                onTap: () => widget.state.setDirectoryFilter(filter),
              ),
          ],
        ),
        DropdownButtonFormField<String>(
          initialValue: widget.state.regionFilter ?? '',
          decoration: const InputDecoration(labelText: 'Region'),
          items: [
            const DropdownMenuItem(value: '', child: Text('All regions')),
            for (final region in widget.state.regions)
              DropdownMenuItem(value: region, child: Text(region)),
          ],
          onChanged: (value) => widget.state.setRegionFilter(value),
        ),
        const SizedBox(height: 12),
        if (widget.state.providersLoading) ...[
          const LinearProgressIndicator(),
          const SizedBox(height: 8),
        ],
        if (widget.state.providersError case final error?)
          AppNote(error, icon: Icons.error_outline),
        if (widget.state.providers.isNotEmpty) ...[
          Text(
            'Verified providers',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          for (final provider in widget.state.providers)
            ProviderCard(
              provider: provider,
              onTap: () => widget.state.openProvider(provider),
            ),
        ] else if (!widget.state.providersLoading &&
            widget.state.providersError == null) ...[
          const AppNote(
            'No verified providers matched this filter yet. You can still explore support pathways below.',
            icon: Icons.info_outline,
          ),
          for (final category in visibleCategories)
            AppCard(
              icon: _categoryIcon(category),
              title: '$category assistance',
              subtitle: 'Explore support pathway',
              onTap: () => widget.state.openService(category),
            ),
        ],
      ],
    );
  }
}

class ServiceDetailsScreen extends StatelessWidget {
  const ServiceDetailsScreen({required this.state, super.key});

  final AppState state;

  Future<void> _launchUri(BuildContext context, String uri) async {
    final launched = await launchUrl(
      Uri.parse(uri),
      mode: LaunchMode.externalApplication,
    );
    if (!launched && context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Could not open link.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = state.selectedProvider;
    if (provider != null) {
      return _ProviderDetailPage(
        state: state,
        provider: provider,
        onLaunch: (uri) => _launchUri(context, uri),
      );
    }
    final matching = state.providers.where((item) {
      final target = state.service.toUpperCase();
      return item.services.any((s) => s.category.toUpperCase() == target);
    }).toList();

    return DemoPage(
      state: state,
      kicker: 'Support pathway',
      title: '${state.service} assistance',
      description: 'Choose whether to view a verified provider or prepare a referral.',
      children: [
        if (state.providersLoading) ...[
          const LinearProgressIndicator(),
          const SizedBox(height: 8),
        ],
        if (matching.isNotEmpty) ...[
          for (final item in matching)
            ProviderCard(
              provider: item,
              onTap: () => state.openProvider(item),
            ),
        ] else
          const AppNote(
            'No verified providers are currently listed in this category.',
            icon: Icons.info_outline,
          ),
        AppButton(
          label: 'Prepare referral',
          onPressed: () => state.navigate('referral'),
        ),
        AppButton(
          label: 'Back to directory',
          variant: AppButtonVariant.light,
          onPressed: () => state.navigate('support'),
        ),
      ],
    );
  }
}

class _ProviderDetailPage extends StatelessWidget {
  const _ProviderDetailPage({
    required this.state,
    required this.provider,
    required this.onLaunch,
  });

  final AppState state;
  final SupportProvider provider;
  final ValueChanged<String> onLaunch;

  @override
  Widget build(BuildContext context) => DemoPage(
    state: state,
    kicker: provider.organizationType.replaceAll('_', ' '),
    title: provider.organizationName,
    description: provider.description ?? provider.locationLabel,
    children: [
      Card(
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _DetailRow(
                icon: Icons.location_on_outlined,
                label: [
                  if (provider.address != null && provider.address!.isNotEmpty)
                    provider.address!,
                  if (provider.locationLabel.isNotEmpty) provider.locationLabel,
                ].join(' · '),
              ),
              if (provider.availableLanguages.isNotEmpty)
                _DetailRow(
                  icon: Icons.language_rounded,
                  label:
                      'Languages: ${provider.availableLanguages.join(', ').toUpperCase()}',
                ),
              _DetailRow(
                icon: Icons.verified_outlined,
                label:
                    'Status: ${provider.verificationStatus} · Availability: ${provider.availabilityStatus}',
              ),
              if (provider.services.isNotEmpty)
                _DetailRow(
                  icon: Icons.volunteer_activism_outlined,
                  label: provider.services
                      .map((s) => '${s.category}: ${s.serviceType}')
                      .join('\n'),
                ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 12),
      if (provider.phoneNumber != null && provider.phoneNumber!.isNotEmpty)
        AppButton(
          label: 'Call ${provider.phoneNumber}',
          icon: Icons.phone_outlined,
          variant: AppButtonVariant.light,
          onPressed: () => onLaunch('tel:${provider.phoneNumber}'),
        ),
      if (provider.email != null && provider.email!.isNotEmpty)
        AppButton(
          label: 'Email ${provider.email}',
          icon: Icons.email_outlined,
          variant: AppButtonVariant.light,
          onPressed: () => onLaunch('mailto:${provider.email}'),
        ),
      if (provider.website != null && provider.website!.isNotEmpty)
        AppButton(
          label: 'Open website',
          icon: Icons.open_in_new_rounded,
          variant: AppButtonVariant.light,
          onPressed: () => onLaunch(provider.website!),
        ),
      if (provider.referralEnabled)
        AppButton(
          label: 'Prepare referral',
          onPressed: () => state.navigate('referral'),
        )
      else
        const AppNote(
          'This provider accepts direct contact only. Use its listed phone, email, or website.',
          icon: Icons.info_outline,
        ),
      AppButton(
        label: 'Back to directory',
        variant: AppButtonVariant.light,
        onPressed: () => state.navigate('support'),
      ),
    ],
  );
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    if (label.trim().isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: AppColors.secondary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(label, style: Theme.of(context).textTheme.bodyLarge),
          ),
        ],
      ),
    );
  }
}

class RightsScreen extends StatelessWidget {
  const RightsScreen({required this.state, super.key});

  final AppState state;

  @override
  Widget build(BuildContext context) => DemoPage(
    state: state,
    kicker: 'Knowledge center',
    title: 'Know your options',
    children: [
      AppCard(
        icon: Icons.balance_rounded,
        title: 'Legal assistance',
        subtitle: 'Explore qualified legal support',
        onTap: () => state.openService('Legal'),
      ),
      AppCard(
        icon: Icons.phonelink_lock_outlined,
        title: 'Digital safety',
        subtitle: 'Online abuse and account safety',
        onTap: () => state.navigate('digital'),
      ),
      AppCard(
        icon: Icons.psychology_outlined,
        title: 'Emotional support',
        subtitle: 'Explore counseling',
        onTap: () => state.openService('Counseling'),
      ),
      const AppNote('Illustrative navigation, not verified legal advice.'),
    ],
  );
}

class ReferralConsentScreen extends StatefulWidget {
  const ReferralConsentScreen({required this.state, super.key});

  final AppState state;

  @override
  State<ReferralConsentScreen> createState() => _ReferralConsentScreenState();
}

class _ReferralConsentScreenState extends State<ReferralConsentScreen> {
  late String _service;
  late final TextEditingController _message;
  bool _consent = false;
  bool _shareContact = false;

  @override
  void initState() {
    super.initState();
    _service = widget.state.service;
    _message = TextEditingController(text: widget.state.referralMessage);
    _consent = widget.state.referralConsent;
    _shareContact = widget.state.shareContactDetails;
  }

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = widget.state.selectedProvider;
    final canSendLive =
        widget.state.isAuthenticated &&
        !widget.state.isOrganization &&
        provider != null &&
        provider.referralEnabled;

    return DemoPage(
      state: widget.state,
      kicker: 'Consent',
      title: 'You decide what to share.',
      children: [
        if (provider != null)
          AppNote(
            'Selected organization: ${provider.organizationName}',
            icon: Icons.verified_outlined,
          ),
        DropdownButtonFormField<String>(
          initialValue: supportCategories.contains(_service)
              ? _service
              : supportCategories.first,
          decoration: const InputDecoration(labelText: 'Support requested'),
          items: [
            for (final service in supportCategories)
              DropdownMenuItem(value: service, child: Text(service)),
          ],
          onChanged: (value) => setState(() {
            _service = value ?? _service;
            widget.state.updateReferral(
              _service,
              _message.text,
              _consent,
              shareContact: _shareContact,
            );
          }),
        ),
        const SizedBox(height: 14),
        AppInput(
          controller: _message,
          label: canSendLive
              ? 'Optional message'
              : 'Optional fictional message',
          maxLines: 4,
          onChanged: (value) => widget.state.updateReferral(
            _service,
            value,
            _consent,
            shareContact: _shareContact,
          ),
        ),
        if (canSendLive)
          CheckboxListTile(
            value: _shareContact,
            onChanged: (value) => setState(() {
              _shareContact = value ?? false;
              widget.state.updateReferral(
                _service,
                _message.text,
                _consent,
                shareContact: _shareContact,
              );
            }),
            title: const Text('Share my contact details with this organization.'),
            controlAffinity: ListTileControlAffinity.leading,
            contentPadding: EdgeInsets.zero,
            activeColor: AppColors.secondary,
          ),
        CheckboxListTile(
          value: _consent,
          onChanged: (value) => setState(() {
            _consent = value ?? false;
            widget.state.updateReferral(
              _service,
              _message.text,
              _consent,
              shareContact: _shareContact,
            );
          }),
          title: Text(
            canSendLive
                ? 'I consent to send this referral.'
                : 'I agree to create a simulated referral.',
          ),
          controlAffinity: ListTileControlAffinity.leading,
          contentPadding: EdgeInsets.zero,
          activeColor: AppColors.secondary,
        ),
        if (widget.state.referralsError case final error?)
          AppNote(error, icon: Icons.error_outline),
        if (widget.state.referralSubmitting) ...[
          const LinearProgressIndicator(),
          const SizedBox(height: 8),
        ],
        AppButton(
          label: canSendLive
              ? (widget.state.referralSubmitting
                    ? 'Submitting…'
                    : 'Submit referral')
              : 'Create demo referral',
          onPressed: widget.state.referralSubmitting
              ? null
              : () async {
                  if (canSendLive) {
                    final ok = await widget.state.submitReferralRemote(
                      providerId: provider.id,
                      serviceType: _service,
                      message: _message.text,
                      consent: _consent,
                      shareContact: _shareContact,
                    );
                    if (!context.mounted) return;
                    if (!ok && !_consent) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Please agree before submitting your referral.',
                          ),
                        ),
                      );
                    }
                  } else if (!widget.state.submitReferral(
                    _service,
                    _message.text,
                    _consent,
                  )) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Please agree before creating the demo referral.',
                        ),
                      ),
                    );
                  }
                },
        ),
        if (!widget.state.isAuthenticated)
          AppButton(
            label: 'Sign in to submit live referral',
            variant: AppButtonVariant.light,
            onPressed: () => widget.state.navigate('auth'),
          ),
        AppNote(
          canSendLive
              ? 'Your contact details are shared only if you opt in above.'
              : 'No organization receives real information in demo mode.',
        ),
      ],
    );
  }
}

class MyReferralsScreen extends StatelessWidget {
  const MyReferralsScreen({required this.state, super.key});

  final AppState state;

  @override
  Widget build(BuildContext context) => DemoPage(
    state: state,
    kicker: 'My referrals',
    title: 'Your support requests',
    children: [
      if (state.referralsLoading) ...[
        const LinearProgressIndicator(),
        const SizedBox(height: 8),
      ],
      if (state.referralsError case final error?)
        AppNote(error, icon: Icons.error_outline),
      if (state.referrals.isEmpty)
        AppNote(
          state.isAuthenticated
              ? 'No referrals submitted yet.'
              : 'No demo referrals yet.',
        )
      else
        for (var index = 0; index < state.referrals.length; index++)
          Card(
            margin: const EdgeInsets.only(bottom: 10),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        _categoryIcon(state.referrals[index].type),
                        color: AppColors.burgundy,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          state.referrals[index].type,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ),
                      Text(
                        state.referrals[index].status,
                        style: const TextStyle(
                          color: AppColors.secondary,
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                  if (state.referrals[index].message.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(state.referrals[index].message),
                  ],
                  if (state.isAuthenticated &&
                      state.referrals[index].id != null &&
                      state.referrals[index].status == 'PENDING') ...[
                    const SizedBox(height: 8),
                    AppButton(
                      label: 'Cancel referral',
                      variant: AppButtonVariant.light,
                      onPressed: () => state.cancelReferralRemote(
                        state.referrals[index].id!,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
      AppButton(
        label: 'Explore services',
        onPressed: () => state.navigate('support'),
      ),
      AppButton(
        label: 'Organization dashboard',
        variant: AppButtonVariant.light,
        onPressed: () => state.navigate('dashboard'),
      ),
    ],
  );
}

class OrganizationDashboardScreen extends StatelessWidget {
  const OrganizationDashboardScreen({required this.state, super.key});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final orgData = state.organizationDashboard;
    final items = state.isOrganization && orgData != null
        ? orgData.referrals
        : state.referrals;
    final total = state.isOrganization && orgData != null
        ? orgData.totalReferrals
        : state.referrals.length;
    final acknowledged = state.isOrganization && orgData != null
        ? orgData.acknowledgedReferrals
        : state.referrals
              .where((referral) => referral.status == 'Acknowledged')
              .length;
    final pending = state.isOrganization && orgData != null
        ? orgData.pendingReferrals
        : state.referrals
              .where((referral) => referral.status != 'Acknowledged')
              .length;

    return DemoPage(
      state: state,
      kicker: state.isOrganization ? 'Organization workspace' : 'Organization · Demo',
      title: 'Referral workspace',
      children: [
        if (state.orgLoading) ...[
          const LinearProgressIndicator(),
          const SizedBox(height: 8),
        ],
        if (state.orgError case final error?)
          AppNote(error, icon: Icons.error_outline),
        Row(
          children: [
            Expanded(child: _CountCard(count: total, title: 'Total referrals')),
            const SizedBox(width: 10),
            Expanded(
              child: _CountCard(count: acknowledged, title: 'Acknowledged'),
            ),
            const SizedBox(width: 10),
            Expanded(child: _CountCard(count: pending, title: 'Pending')),
          ],
        ),
        const SizedBox(height: 12),
        if (items.isEmpty)
          AppNote(
            state.isOrganization
                ? 'No referrals assigned to your organization yet.'
                : 'No fictional referrals have been created.',
          )
        else
          for (var index = 0; index < items.length; index++)
            _ReferralCard(state: state, referral: items[index], index: index),
        if (!state.isOrganization) ...[
          const AppNote(
            'Demo organization view. Sign in with an organization account to manage live referrals.',
          ),
          AppButton(
            label: 'Sign in as organization',
            variant: AppButtonVariant.light,
            onPressed: () => state.navigate('auth'),
          ),
        ] else
          AppButton(
            label: 'Refresh workspace',
            variant: AppButtonVariant.light,
            onPressed: state.loadOrganizationDashboard,
          ),
        AppButton(
          label: 'Return to survivor app',
          onPressed: () => state.navigateTab('home'),
        ),
      ],
    );
  }
}

class _ReferralCard extends StatelessWidget {
  const _ReferralCard({
    required this.state,
    required this.referral,
    required this.index,
  });

  final AppState state;
  final DemoReferral referral;
  final int index;

  @override
  Widget build(BuildContext context) {
    final isLive = state.isOrganization && referral.id != null;
    final status = referral.status;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isLive ? referral.type : '${referral.type} · Demo ${index + 1}',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 3),
            Text(status, style: Theme.of(context).textTheme.bodyMedium),
            if ((referral.contactName ??
                    referral.contactEmail ??
                    referral.contactPhoneNumber) !=
                null) ...[
              const SizedBox(height: 6),
              Text(
                [
                  if (referral.contactName != null) referral.contactName!,
                  if (referral.contactPhoneNumber != null)
                    referral.contactPhoneNumber!,
                  if (referral.contactEmail != null) referral.contactEmail!,
                ].join(' · '),
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ],
            if (referral.message.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(referral.message),
            ],
            if (isLive) ...[
              const SizedBox(height: 8),
              if (status == 'PENDING') ...[
                AppButton(
                  label: 'Acknowledge',
                  variant: AppButtonVariant.light,
                  onPressed: () => state.updateOrgReferralStatus(
                    referral.id!,
                    'ACKNOWLEDGED',
                  ),
                ),
                AppButton(
                  label: 'Decline',
                  variant: AppButtonVariant.light,
                  onPressed: () => state.updateOrgReferralStatus(
                    referral.id!,
                    'DECLINED',
                  ),
                ),
              ] else if (status == 'ACKNOWLEDGED') ...[
                AppButton(
                  label: 'Mark in progress',
                  variant: AppButtonVariant.light,
                  onPressed: () => state.updateOrgReferralStatus(
                    referral.id!,
                    'IN_PROGRESS',
                  ),
                ),
                AppButton(
                  label: 'Complete',
                  variant: AppButtonVariant.light,
                  onPressed: () => state.updateOrgReferralStatus(
                    referral.id!,
                    'COMPLETED',
                  ),
                ),
              ] else if (status == 'IN_PROGRESS')
                AppButton(
                  label: 'Complete',
                  variant: AppButtonVariant.light,
                  onPressed: () => state.updateOrgReferralStatus(
                    referral.id!,
                    'COMPLETED',
                  ),
                ),
            ] else if (status != 'Acknowledged') ...[
              const SizedBox(height: 8),
              AppButton(
                label: 'Acknowledge request',
                variant: AppButtonVariant.light,
                onPressed: () => state.acknowledgeReferral(index),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _CountCard extends StatelessWidget {
  const _CountCard({required this.count, required this.title});

  final int count;
  final String title;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(10),
      child: Column(
        children: [
          Text(
            '$count',
            style: Theme.of(
              context,
            ).textTheme.headlineMedium?.copyWith(color: AppColors.secondary),
          ),
          Text(
            title,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
      ),
    ),
  );
}

class _ServiceTile extends StatelessWidget {
  const _ServiceTile({
    required this.title,
    required this.detail,
    required this.icon,
    required this.onTap,
  });

  final String title;
  final String detail;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => AppCard(
    tile: true,
    icon: icon,
    title: title,
    subtitle: detail,
    onTap: onTap,
  );
}
