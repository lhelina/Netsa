import 'package:flutter/material.dart';

import '../core/constants/app_colors.dart';
import '../services/app_state.dart';
import '../widgets/app_button.dart';
import '../widgets/app_card.dart';
import '../widgets/app_check_row.dart';
import '../widgets/app_note.dart';
import '../widgets/demo_page.dart';
import '../widgets/l_gesture_pad.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({required this.state, super.key});

  final AppState state;

  Future<void> _confirmReset(BuildContext context) async {
    final clear = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear demo data?'),
        content: const Text(
          'Contacts, reports, referrals and chat history will be removed.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Clear'),
          ),
        ],
      ),
    );
    if (clear == true) state.clearDemoData();
  }

  @override
  Widget build(BuildContext context) {
    final user = state.session?.user;
    return DemoPage(
      state: state,
      kicker: 'Preferences',
      title: 'Privacy & control',
      children: [
        if (user != null) ...[
          AppCard(
            icon: Icons.verified_user_outlined,
            title:
                user.displayName ??
                user.email ??
                user.phoneNumber ??
                'Signed in',
            subtitle: user.isOrganization
                ? 'Organization workspace'
                : 'Survivor account synced',
            onTap: () =>
                state.navigate(user.isOrganization ? 'dashboard' : 'referrals'),
          ),
          if (user.isOrganization)
            AppCard(
              icon: Icons.business_center_outlined,
              title: 'Organization workspace',
              subtitle: 'Manage assigned referrals',
              onTap: () => state.navigate('dashboard'),
            ),
        ] else
          AppCard(
            icon: Icons.login_rounded,
            title: state.tr('Sign in or create account'),
            subtitle: 'Sync trusted contacts and referrals',
            onTap: () => state.navigate('auth'),
          ),
        AppCard(
          icon: Icons.language_rounded,
          title: state.tr('Language'),
          subtitle: state.language,
          onTap: () => state.navigate('language'),
        ),
        AppCard(
          icon: Icons.group_outlined,
          title: state.tr('Trusted contacts'),
          subtitle: 'Manage your network',
          onTap: () => state.navigate('contacts'),
        ),
        AppCard(
          icon: Icons.sensors_rounded,
          title: state.tr('Activation'),
          subtitle: state.tr('Gesture and voice'),
          onTap: () => state.navigate('activation'),
        ),
        AppCard(
          icon: Icons.assignment_turned_in_outlined,
          title: state.tr('My referrals'),
          subtitle: state.tr('Review requests'),
          onTap: () => state.navigate('referrals'),
        ),
        AppCheckRow(
          title: 'Neutral notifications',
          value: state.preferences['neutral'] ?? false,
          onChanged: (value) => state.setPreference('neutral', value),
        ),
        AppCard(
          icon: Icons.calculate_outlined,
          title: state.tr('Calculator disguise'),
          subtitle: state.tr('Quick exit'),
          onTap: () => state.navigate('disguise'),
        ),
        AppCard(
          icon: Icons.dialpad_rounded,
          title: state.tr('Basic phone access'),
          subtitle: 'USSD simulator',
          onTap: () => state.navigate('ussd'),
        ),
        if (user != null)
          AppButton(
            label: state.tr('Sign out'),
            variant: AppButtonVariant.light,
            onPressed: state.logout,
          ),
        AppButton(
          label: 'Clear demo data',
          variant: AppButtonVariant.light,
          onPressed: () => _confirmReset(context),
        ),
      ],
    );
  }
}

class UssdScreen extends StatefulWidget {
  const UssdScreen({required this.state, super.key});

  final AppState state;

  @override
  State<UssdScreen> createState() => _UssdScreenState();
}

class _UssdScreenState extends State<UssdScreen> {
  late final TextEditingController _choice;

  @override
  void initState() {
    super.initState();
    _choice = TextEditingController(text: widget.state.ussdChoice);
  }

  @override
  void dispose() {
    _choice.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => DemoPage(
    state: widget.state,
    kicker: 'Inclusion',
    title: 'Support beyond smartphones',
    children: [
      Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: AppColors.text,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppColors.ussdScreen,
                borderRadius: BorderRadius.circular(6),
              ),
              child: const Text(
                'NETSA\n1. Find support\n2. Legal information\n'
                '3. Request referral\n0. Exit',
                style: TextStyle(
                  color: AppColors.ussdText,
                  fontFamily: 'monospace',
                  fontSize: 16,
                  height: 1.8,
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _choice,
              keyboardType: TextInputType.number,
              style: const TextStyle(color: AppColors.text),
              decoration: const InputDecoration(
                hintText: 'Enter option',
                filled: true,
                fillColor: Colors.white,
              ),
            ),
            const SizedBox(height: 10),
            AppButton(
              label: 'Send',
              variant: AppButtonVariant.white,
              onPressed: () {
                final destination = widget.state.submitUssd(_choice.text);
                if (destination == 'ussd') {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Choose 1, 2, 3 or 0.')),
                  );
                }
              },
            ),
          ],
        ),
      ),
      const AppNote('Simulator only. Live USSD requires telecom integration.'),
    ],
  );
}

class CalculatorScreen extends StatelessWidget {
  const CalculatorScreen({required this.state, super.key});

  final AppState state;

  static const _buttons = [
    'AC',
    '±',
    '%',
    '÷',
    '7',
    '8',
    '9',
    '×',
    '4',
    '5',
    '6',
    '−',
    '1',
    '2',
    '3',
    '+',
    '0',
    '.',
    '⌫',
    '=',
  ];

  @override
  Widget build(BuildContext context) => PassiveLGestureLayer(
    enabled: state.sosConfig.lGestureEnabled,
    onRecognized: () => state.triggerLocalSos('Calculator disguise L-gesture'),
    child: Material(
      color: AppColors.calculatorBackground,
      child: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: (constraints.maxHeight - 28).clamp(
                  0.0,
                  double.infinity,
                ),
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 320),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text(
                            'Calculator',
                            style: TextStyle(
                              color: Color(0xFFCCCCCC),
                              fontSize: 12,
                            ),
                          ),
                          SizedBox(height: constraints.maxHeight * .04),
                          Align(
                            alignment: Alignment.centerRight,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                state.calculatorDisplay,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 45,
                                  fontWeight: FontWeight.w300,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          GridView.count(
                            crossAxisCount: 4,
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            mainAxisSpacing: 8,
                            crossAxisSpacing: 8,
                            childAspectRatio: 1.08,
                            children: [
                              for (final button in _buttons)
                                FilledButton(
                                  onPressed: () => state.calculatorInput(button),
                                  style: FilledButton.styleFrom(
                                    backgroundColor: AppColors.calculatorButton,
                                    foregroundColor: Colors.white,
                                    shape: const CircleBorder(),
                                    padding: EdgeInsets.zero,
                                  ),
                                  child: Text(
                                    button,
                                    style: const TextStyle(fontSize: 22),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      AppButton(
                        label: 'Return to prototype (demo only)',
                        variant: AppButtonVariant.light,
                        onPressed: () => state.navigate('home'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
