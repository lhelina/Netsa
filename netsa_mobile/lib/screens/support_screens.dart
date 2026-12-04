import 'package:flutter/material.dart';

import '../core/constants/app_colors.dart';
import '../services/app_state.dart';
import '../widgets/app_button.dart';
import '../widgets/app_card.dart';
import '../widgets/app_choice_chip.dart';
import '../widgets/app_input.dart';
import '../widgets/app_note.dart';
import '../widgets/demo_page.dart';

const supportCategories = ['Legal', 'Health', 'Shelter', 'Counseling'];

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
      _ServiceTile(
        title: 'Physical safety',
        detail: 'Urgent help and protection',
        glyph: '✳',
        onTap: () => state.navigate('physical'),
      ),
      _ServiceTile(
        title: 'Online violence',
        detail: 'Threats and digital safety',
        glyph: '◎',
        onTap: () => state.navigate('digital'),
      ),
      _ServiceTile(
        title: 'Sexual violence',
        detail: 'Medical care and recovery',
        glyph: '♡',
        onTap: () => state.navigate('sexual'),
      ),
      _ServiceTile(
        title: 'Emotional support',
        detail: 'Guidance and counseling',
        glyph: '◌',
        onTap: () => state.navigate('chat'),
      ),
      AppCard(
        glyph: '♡',
        title: 'Browse all services',
        subtitle: 'Legal, healthcare, shelter and counseling',
        onTap: () => state.navigate('support'),
      ),
      AppCard(
        glyph: '◌',
        title: 'Talk to Netsa',
        subtitle: 'Private assistant',
        onTap: () => state.navigate('chat'),
      ),
    ],
  );
}

class SupportDirectoryScreen extends StatelessWidget {
  const SupportDirectoryScreen({required this.state, super.key});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final visible = state.directoryFilter == 'All'
        ? supportCategories
        : [state.directoryFilter];
    return DemoPage(
      state: state,
      kicker: 'Support directory',
      title: 'Find the right support.',
      children: [
        Wrap(
          children: [
            for (final filter in ['All', ...supportCategories])
              AppChoiceChip(
                label: filter,
                selected: state.directoryFilter == filter,
                onTap: () => state.setDirectoryFilter(filter),
              ),
          ],
        ),
        for (final category in visible)
          AppCard(
            glyph: '♡',
            title: '$category assistance',
            subtitle: 'Illustrative support pathway',
            onTap: () => state.openService(category),
          ),
        const AppNote('Provider listings require verification before launch.'),
      ],
    );
  }
}

class ServiceDetailsScreen extends StatelessWidget {
  const ServiceDetailsScreen({required this.state, super.key});

  final AppState state;

  @override
  Widget build(BuildContext context) => DemoPage(
    state: state,
    kicker: 'Support pathway',
    title: '${state.service} assistance',
    description: 'Choose whether to prepare a referral.',
    children: [
      const AppNote(
        'This prototype contains no verified provider listings or live connections.',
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
        glyph: '▤',
        title: 'Legal assistance',
        subtitle: 'Explore qualified legal support',
        onTap: () => state.openService('Legal'),
      ),
      AppCard(
        glyph: '◉',
        title: 'Digital safety',
        subtitle: 'Online abuse and account safety',
        onTap: () => state.navigate('digital'),
      ),
      AppCard(
        glyph: '♡',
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

  @override
  void initState() {
    super.initState();
    _service = widget.state.service;
    _message = TextEditingController(text: widget.state.referralMessage);
    _consent = widget.state.referralConsent;
  }

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => DemoPage(
    state: widget.state,
    kicker: 'Consent',
    title: 'You decide what to share.',
    children: [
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
          widget.state.updateReferral(_service, _message.text, _consent);
        }),
      ),
      const SizedBox(height: 14),
      AppInput(
        controller: _message,
        label: 'Optional fictional message',
        maxLines: 4,
        onChanged: (value) =>
            widget.state.updateReferral(_service, value, _consent),
      ),
      CheckboxListTile(
        value: _consent,
        onChanged: (value) => setState(() {
          _consent = value ?? false;
          widget.state.updateReferral(_service, _message.text, _consent);
        }),
        title: const Text('I agree to create a simulated referral.'),
        controlAffinity: ListTileControlAffinity.leading,
        contentPadding: EdgeInsets.zero,
        activeColor: AppColors.secondary,
      ),
      AppButton(
        label: 'Create demo referral',
        onPressed: () {
          if (!widget.state.submitReferral(_service, _message.text, _consent)) {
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
      const AppNote('No organization receives real information.'),
    ],
  );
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
      if (state.referrals.isEmpty)
        const AppNote('No demo referrals yet.')
      else
        for (var index = 0; index < state.referrals.length; index++)
          AppCard(
            glyph: '♡',
            title: state.referrals[index].type,
            subtitle: state.referrals[index].status,
            onTap: () => state.navigate('dashboard'),
          ),
      AppButton(
        label: 'Explore services',
        onPressed: () => state.navigate('support'),
      ),
    ],
  );
}

class OrganizationDashboardScreen extends StatelessWidget {
  const OrganizationDashboardScreen({required this.state, super.key});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final acknowledged = state.referrals
        .where((referral) => referral.status == 'Acknowledged')
        .length;
    final pending = state.referrals
        .where((referral) => referral.status != 'Acknowledged')
        .length;
    return DemoPage(
      state: state,
      kicker: 'Organization · Demo',
      title: 'Referral workspace',
      children: [
        Row(
          children: [
            Expanded(
              child: _CountCard(
                count: state.referrals.length,
                title: 'Total referrals',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _CountCard(count: acknowledged, title: 'Acknowledged'),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _CountCard(count: pending, title: 'Pending'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (state.referrals.isEmpty)
          const AppNote('No fictional referrals have been created.')
        else
          for (var index = 0; index < state.referrals.length; index++)
            _ReferralCard(state: state, index: index),
        const AppNote(
          'Fictional organization dashboard. No authentication or real case management.',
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
  const _ReferralCard({required this.state, required this.index});

  final AppState state;
  final int index;

  @override
  Widget build(BuildContext context) {
    final referral = state.referrals[index];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${referral.type} · Demo ${index + 1}',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 3),
            Text(
              referral.status,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            if (referral.message.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(referral.message),
            ],
            if (referral.status != 'Acknowledged') ...[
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
    required this.glyph,
    required this.onTap,
  });

  final String title;
  final String detail;
  final String glyph;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => AppCard(
    tile: true,
    glyph: glyph,
    title: title,
    subtitle: detail,
    onTap: onTap,
  );
}
