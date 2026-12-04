import 'package:flutter/material.dart';

import '../core/constants/app_colors.dart';
import '../services/app_state.dart';
import '../widgets/app_button.dart';
import '../widgets/app_card.dart';
import '../widgets/app_check_row.dart';
import '../widgets/app_note.dart';
import '../widgets/demo_page.dart';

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
  Widget build(BuildContext context) => DemoPage(
    state: state,
    kicker: 'Preferences',
    title: 'Privacy & control',
    children: [
      AppCard(
        glyph: '◎',
        title: 'Language',
        subtitle: state.language,
        onTap: () => state.navigate('language'),
      ),
      AppCard(
        glyph: '♙',
        title: 'Trusted contacts',
        subtitle: 'Manage your network',
        onTap: () => state.navigate('contacts'),
      ),
      AppCard(
        glyph: '✳',
        title: 'Activation',
        subtitle: 'Gesture and voice',
        onTap: () => state.navigate('activation'),
      ),
      AppCard(
        glyph: '♡',
        title: 'My referrals',
        subtitle: 'Review requests',
        onTap: () => state.navigate('referrals'),
      ),
      AppCheckRow(
        title: 'Neutral notifications',
        value: state.preferences['neutral'] ?? false,
        onChanged: (value) => state.setPreference('neutral', value),
      ),
      AppCard(
        glyph: '◉',
        title: 'Calculator disguise',
        subtitle: 'Quick exit',
        onTap: () => state.navigate('disguise'),
      ),
      AppCard(
        glyph: '▤',
        title: 'Basic phone access',
        subtitle: 'USSD simulator',
        onTap: () => state.navigate('ussd'),
      ),
      AppButton(
        label: 'Clear demo data',
        variant: AppButtonVariant.light,
        onPressed: () => _confirmReset(context),
      ),
    ],
  );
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
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: AppColors.text,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'NETSA\n1. Find support\n2. Legal information\n'
              '3. Request referral\n0. Exit',
              style: TextStyle(
                color: Color(0xFFDCE6C1),
                fontFamily: 'monospace',
                fontSize: 16,
                height: 1.8,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _choice,
              keyboardType: TextInputType.number,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                labelText: 'Enter option',
                labelStyle: const TextStyle(color: AppColors.heroTint),
                filled: true,
                fillColor: Colors.white.withValues(alpha: .13),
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
  Widget build(BuildContext context) => SafeArea(
    child: LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Calculator',
                  style: TextStyle(
                    color: AppColors.secondaryText,
                    fontSize: 13,
                  ),
                ),
                SizedBox(height: constraints.maxHeight * .11),
                Align(
                  alignment: Alignment.centerRight,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      state.calculatorDisplay,
                      style: const TextStyle(
                        color: AppColors.text,
                        fontSize: 48,
                        fontWeight: FontWeight.w300,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                GridView.count(
                  crossAxisCount: 4,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  childAspectRatio: 1.22,
                  children: [
                    for (final button in _buttons)
                      FilledButton(
                        onPressed: () => state.calculatorInput(button),
                        style: FilledButton.styleFrom(
                          backgroundColor: _isOperator(button)
                              ? AppColors.secondary
                              : AppColors.text,
                          foregroundColor: Colors.white,
                          shape: const CircleBorder(),
                          padding: EdgeInsets.zero,
                        ),
                        child: Text(
                          button,
                          style: const TextStyle(fontSize: 19),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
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
  );

  bool _isOperator(String value) =>
      const {'÷', '×', '−', '+', '='}.contains(value);
}
