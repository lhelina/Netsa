import 'package:flutter/material.dart';

import '../core/constants/app_colors.dart';
import '../services/app_state.dart';
import '../widgets/app_button.dart';
import '../widgets/app_card.dart';
import '../widgets/app_check_row.dart';
import '../widgets/app_input.dart';
import '../widgets/app_note.dart';
import '../widgets/demo_page.dart';

class PhysicalScreen extends StatelessWidget {
  const PhysicalScreen({required this.state, super.key});

  final AppState state;

  @override
  Widget build(BuildContext context) => DemoPage(
    state: state,
    kicker: 'Physical violence',
    title: 'Your safety comes first.',
    description: 'Choose the assistance you need without making a report.',
    children: [
      AppCard(
        glyph: '✳',
        title: 'Silent SOS',
        subtitle: 'Emergency protection',
        onTap: () => state.navigate('sos'),
      ),
      AppCard(
        glyph: '♡',
        title: 'Find somewhere safe',
        subtitle: 'Shelter support',
        onTap: () => state.openService('Shelter'),
      ),
      AppCard(
        glyph: '♡',
        title: 'Medical care',
        subtitle: 'Explore healthcare',
        onTap: () => state.openService('Health'),
      ),
      AppCard(
        glyph: '▤',
        title: 'Document an incident',
        subtitle: 'Optional private report',
        onTap: () {
          state.category = 'Physical violence';
          state.navigate('report');
        },
      ),
      AppButton(
        label: 'Talk to Netsa',
        variant: AppButtonVariant.light,
        onPressed: () => state.navigate('chat'),
      ),
    ],
  );
}

class EmotionalScreen extends StatelessWidget {
  const EmotionalScreen({required this.state, super.key});

  final AppState state;

  @override
  Widget build(BuildContext context) => DemoPage(
    state: state,
    kicker: 'Emotional abuse',
    title: 'Support at your pace.',
    description:
        'Explore options for coercion, intimidation and emotional abuse.',
    children: [
      AppCard(
        glyph: '◌',
        title: 'Talk privately',
        subtitle: 'AI guidance demo',
        onTap: () => state.navigate('chat'),
      ),
      AppCard(
        glyph: '♡',
        title: 'Counseling',
        subtitle: 'Explore professional support',
        onTap: () => state.openService('Counseling'),
      ),
      AppCard(
        glyph: '✳',
        title: 'Safety planning',
        subtitle: 'Trusted contacts and protection',
        onTap: () => state.navigate('sos'),
      ),
      AppCard(
        glyph: '▤',
        title: 'Document an incident',
        subtitle: 'Optional private report',
        onTap: () {
          state.category = 'Emotional abuse';
          state.navigate('report');
        },
      ),
    ],
  );
}

class SosScreen extends StatelessWidget {
  const SosScreen({required this.state, super.key});

  final AppState state;

  @override
  Widget build(BuildContext context) => DemoPage(
    state: state,
    kicker: 'Safety',
    title: 'Help when you need it.',
    children: [
      Center(
        child: Column(
          children: [
            Chip(
              label: Text(
                state.sessionActive
                    ? 'Demo session active'
                    : 'Session inactive',
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: 150,
              height: 150,
              child: FilledButton(
                onPressed: () => state.navigate('confirm'),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.danger,
                  shape: const CircleBorder(),
                  elevation: 5,
                ),
                child: const Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text('SOS', style: TextStyle(fontSize: 32)),
                    Text('Test alert', style: TextStyle(fontSize: 12)),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
      AppButton(
        label: state.sessionActive ? 'End session' : 'Start protection session',
        variant: AppButtonVariant.light,
        onPressed: state.toggleSession,
      ),
      AppCard(
        glyph: '♙',
        title: 'Trusted contacts',
        subtitle: '${state.contacts.length} configured',
        onTap: () => state.navigate('contacts'),
      ),
      AppCard(
        glyph: '✳',
        title: 'Gesture & voice',
        subtitle: 'Configure activation',
        onTap: () => state.navigate('activation'),
      ),
      AppCard(
        glyph: '✉',
        title: 'Offline emergency SMS',
        subtitle: 'Explore fallback',
        onTap: () => state.navigate('offline'),
      ),
      const AppNote('No real alerts or GPS access.'),
    ],
  );
}

class ConfirmAlertScreen extends StatelessWidget {
  const ConfirmAlertScreen({required this.state, super.key});

  final AppState state;

  @override
  Widget build(BuildContext context) => DemoPage(
    state: state,
    kicker: 'Test alert',
    title: 'Confirm emergency alert',
    description: 'This is a simulation only.',
    children: [
      AppNote('${state.contacts.length} demo contacts configured.'),
      AppButton(
        label: 'Prepare test alert',
        variant: AppButtonVariant.danger,
        onPressed: () => state.navigate('recipient'),
      ),
      AppButton(
        label: 'Cancel',
        variant: AppButtonVariant.light,
        onPressed: state.goBack,
      ),
    ],
  );
}

class ActivationScreen extends StatefulWidget {
  const ActivationScreen({required this.state, super.key});

  final AppState state;

  @override
  State<ActivationScreen> createState() => _ActivationScreenState();
}

class _ActivationScreenState extends State<ActivationScreen> {
  late final TextEditingController _phrase;
  late String _pattern;

  @override
  void initState() {
    super.initState();
    _phrase = TextEditingController(text: widget.state.secretPhrase);
    _pattern = widget.state.gesturePattern;
  }

  @override
  void dispose() {
    _phrase.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => DemoPage(
    state: widget.state,
    kicker: 'Safety settings',
    title: 'Discreet activation',
    children: [
      for (final entry in const [
        ('gesture', 'Enable gesture activation'),
        ('voice', 'Enable secret phrase'),
        ('location', 'Share location during authorized alerts'),
      ])
        AppCheckRow(
          title: entry.$2,
          value: widget.state.preferences[entry.$1] ?? false,
          onChanged: (value) => widget.state.setPreference(entry.$1, value),
        ),
      const SizedBox(height: 8),
      Text('Gesture pattern', style: Theme.of(context).textTheme.titleLarge),
      DropdownButtonFormField<String>(
        initialValue: _pattern,
        items: const [
          DropdownMenuItem(value: 'Triple shake', child: Text('Triple shake')),
          DropdownMenuItem(value: 'Double shake', child: Text('Double shake')),
        ],
        onChanged: (value) => setState(() => _pattern = value ?? _pattern),
      ),
      const SizedBox(height: 14),
      AppInput(
        controller: _phrase,
        label: 'Example phrase',
        hint: 'Fictional phrase',
      ),
      AppButton(
        label: 'Save settings',
        onPressed: () => widget.state.saveActivation(_phrase.text, _pattern),
      ),
      const AppNote('Sensor and keyword recognition are not connected.'),
    ],
  );
}

class ContactsScreen extends StatefulWidget {
  const ContactsScreen({required this.state, super.key});

  final AppState state;

  @override
  State<ContactsScreen> createState() => _ContactsScreenState();
}

class _ContactsScreenState extends State<ContactsScreen> {
  final _name = TextEditingController();
  final _phone = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _removeContact(int index) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove trusted contact?'),
        content: const Text('This fictional demo contact will be removed.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed == true) widget.state.removeContact(index);
  }

  @override
  Widget build(BuildContext context) => DemoPage(
    state: widget.state,
    kicker: 'Safety network',
    title: 'Your circle of trust',
    children: [
      for (var index = 0; index < widget.state.contacts.length; index++)
        AppCard(
          glyph: '♙',
          title: widget.state.contacts[index].name,
          subtitle: '${widget.state.contacts[index].phone} · Tap to remove',
          onTap: () => _removeContact(index),
        ),
      AppInput(controller: _name, label: 'Name', hint: 'Demo contact'),
      AppInput(
        controller: _phone,
        label: 'Phone',
        hint: 'Fictional number',
        keyboardType: TextInputType.phone,
      ),
      AppButton(
        label: 'Add contact',
        onPressed: () {
          if (widget.state.addContact(_name.text, _phone.text)) {
            _name.clear();
            _phone.clear();
            FocusScope.of(context).unfocus();
          } else {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Enter a name and phone number.')),
            );
          }
        },
      ),
      AppButton(
        label: 'Back to safety',
        variant: AppButtonVariant.light,
        onPressed: () => widget.state.navigate('sos'),
      ),
    ],
  );
}

class OfflineScreen extends StatelessWidget {
  const OfflineScreen({required this.state, super.key});

  final AppState state;

  @override
  Widget build(BuildContext context) => DemoPage(
    state: state,
    kicker: 'Offline assistance',
    title: 'Emergency SMS',
    description:
        'When internet is unavailable, a supported device may use cellular SMS.',
    children: [
      const _MessageBubble(
        'Demo: I need assistance. Please contact me if safe. '
        'Location: fictional coordinates.',
      ),
      AppButton(
        label: 'Preview recipient experience',
        onPressed: () => state.navigate('recipient'),
      ),
      const AppNote(
        'No SMS is sent. Device permissions, cellular coverage and OS restrictions apply.',
      ),
    ],
  );
}

class RecipientScreen extends StatelessWidget {
  const RecipientScreen({required this.state, super.key});

  final AppState state;

  @override
  Widget build(BuildContext context) => DemoPage(
    state: state,
    kicker: 'Trusted contact · Demo',
    title: 'A safety alert',
    children: [
      Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [AppColors.purple, AppColors.secondary],
          ),
          borderRadius: BorderRadius.circular(20),
        ),
        child: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Test assistance request',
              style: TextStyle(
                color: Colors.white,
                fontSize: 19,
                fontWeight: FontWeight.w700,
              ),
            ),
            SizedBox(height: 6),
            Text(
              'Fictional sender · Location not collected',
              style: TextStyle(color: AppColors.heroTint),
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      const _IllustrativeMap(),
      AppButton(
        label: 'Acknowledge test alert',
        onPressed: () => state.navigate('ack'),
      ),
      AppButton(
        label: 'Return to safety',
        variant: AppButtonVariant.light,
        onPressed: () => state.navigate('sos'),
      ),
      const AppNote('Illustrative map, no actual location.'),
    ],
  );
}

class AcknowledgedScreen extends StatelessWidget {
  const AcknowledgedScreen({required this.state, super.key});

  final AppState state;

  @override
  Widget build(BuildContext context) => DemoPage(
    state: state,
    kicker: 'Simulation',
    title: 'Test acknowledged',
    children: [
      const AppNote('No message has been transmitted.'),
      AppButton(
        label: 'Return home',
        onPressed: () => state.navigateTab('home'),
      ),
    ],
  );
}

class SexualSupportScreen extends StatelessWidget {
  const SexualSupportScreen({required this.state, super.key});

  final AppState state;

  @override
  Widget build(BuildContext context) => DemoPage(
    state: state,
    kicker: 'Private support',
    title: 'Support at your pace.',
    description:
        'You can access care without describing your experience or making a report.',
    children: [
      AppCard(
        glyph: '♡',
        title: 'I need medical care',
        subtitle: 'Time-sensitive and ongoing care',
        onTap: () => state.navigate('medical'),
      ),
      AppCard(
        glyph: '◌',
        title: 'I need someone to talk to',
        subtitle: 'Counseling and private guidance',
        onTap: () => state.openService('Counseling'),
      ),
      AppCard(
        glyph: '▤',
        title: 'Understand my rights',
        subtitle: 'Qualified legal support',
        onTap: () => state.openService('Legal'),
      ),
      AppCard(
        glyph: '▣',
        title: 'Document what happened',
        subtitle: 'Optional confidential report',
        onTap: () {
          state.category = 'Sexual violence';
          state.navigate('report');
        },
      ),
      AppCard(
        glyph: '✳',
        title: 'I need somewhere safe',
        subtitle: 'Explore shelter support',
        onTap: () => state.openService('Shelter'),
      ),
      AppButton(
        label: 'Talk to Netsa',
        variant: AppButtonVariant.light,
        onPressed: () => state.navigate('chat'),
      ),
    ],
  );
}

class MedicalScreen extends StatelessWidget {
  const MedicalScreen({required this.state, super.key});

  final AppState state;

  @override
  Widget build(BuildContext context) => DemoPage(
    state: state,
    kicker: 'Healthcare',
    title: 'Care is available.',
    description:
        'Seek medical care as soon as you safely can, even if time has passed.',
    children: [
      const _TextCard(
        title: 'Time-sensitive care',
        body:
            'HIV PEP should start as soon as possible and within 72 hours. '
            'A clinician can advise on emergency contraception, STI care and injuries.',
      ),
      const _TextCard(
        title: 'Ongoing support',
        body:
            'Medical care, counseling and follow-up can help regardless of '
            'whether you choose to report.',
      ),
      AppButton(
        label: 'Explore healthcare referral',
        onPressed: () => state.openService('Health'),
      ),
      AppButton(
        label: 'Explore counseling',
        variant: AppButtonVariant.light,
        onPressed: () => state.openService('Counseling'),
      ),
      const AppNote(
        'General information only. Local clinical content and crisis-center '
        'listings require professional verification. No real provider is connected.',
      ),
    ],
  );
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(15),
    decoration: BoxDecoration(
      color: AppColors.lightPurple,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Text(
      text,
      style: const TextStyle(color: AppColors.text, height: 1.5),
    ),
  );
}

class _IllustrativeMap extends StatelessWidget {
  const _IllustrativeMap();

  @override
  Widget build(BuildContext context) => Container(
    height: 160,
    width: double.infinity,
    margin: const EdgeInsets.only(bottom: 12),
    decoration: BoxDecoration(
      color: AppColors.lightPurple,
      borderRadius: BorderRadius.circular(15),
    ),
    child: Stack(
      alignment: Alignment.center,
      children: [
        CustomPaint(
          size: const Size(double.infinity, 160),
          painter: _MapPainter(),
        ),
        const Icon(Icons.location_on, size: 38, color: AppColors.secondary),
      ],
    ),
  );
}

class _MapPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final road = Paint()
      ..color = Colors.white
      ..strokeWidth = 12;
    for (final y in [30.0, 100.0]) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), road);
    }
    for (final x in [size.width * 0.23, size.width * 0.7]) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), road);
    }
    canvas.drawLine(Offset(0, size.height), Offset(size.width, 0), road);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _TextCard extends StatelessWidget {
  const _TextCard({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 7),
          Text(body, style: Theme.of(context).textTheme.bodyMedium),
        ],
      ),
    ),
  );
}
