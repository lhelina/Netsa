import 'package:flutter/material.dart';

import '../core/constants/app_colors.dart';
import '../services/app_state.dart';
import '../widgets/app_button.dart';
import '../widgets/app_card.dart';
import '../widgets/app_input.dart';
import '../widgets/app_note.dart';
import '../widgets/demo_page.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({required this.state, super.key});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 32, 24, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _NetsaWordmark(),
            const SizedBox(height: 64),
            Text(
              'Safety.\nOn your terms.',
              style: Theme.of(context).textTheme.headlineLarge,
            ),
            const SizedBox(height: 16),
            Text(
              'Find support, understand your options, and choose your next step.',
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            const SizedBox(height: 32),
            const Divider(color: AppColors.border),
            const SizedBox(height: 16),
            const _WelcomeDetail(
              icon: Icons.person_outline,
              text: 'Explore without creating an account',
            ),
            const _WelcomeDetail(
              icon: Icons.translate_outlined,
              text: 'Choose the language for AI replies',
            ),
            const SizedBox(height: 32),
            AppButton(
              label: 'Get started',
              onPressed: () => state.navigate('language'),
            ),
            const SizedBox(height: 8),
            Center(
              child: TextButton(
                onPressed: () => state.navigate('home'),
                child: const Text('Explore without an account'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NetsaWordmark extends StatelessWidget {
  const _NetsaWordmark();

  @override
  Widget build(BuildContext context) => const Text(
    'netsa',
    style: TextStyle(
      color: AppColors.purple,
      fontSize: 28,
      fontWeight: FontWeight.w700,
      letterSpacing: -1,
    ),
  );
}

class _WelcomeDetail extends StatelessWidget {
  const _WelcomeDetail({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 10),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: AppColors.secondaryText),
        const SizedBox(width: 12),
        Expanded(child: Text(text)),
      ],
    ),
  );
}

class LanguageScreen extends StatelessWidget {
  const LanguageScreen({required this.state, super.key});

  final AppState state;

  static const languages = [
    'English',
    'አማርኛ · Amharic',
    'Afaan Oromoo',
    'ትግርኛ · Tigrinya',
  ];

  @override
  Widget build(BuildContext context) {
    return DemoPage(
      state: state,
      kicker: 'Getting started',
      title: 'Choose your language',
      children: [
        Material(
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: const BorderSide(color: AppColors.border),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (var index = 0; index < languages.length; index++) ...[
                if (index > 0)
                  const Divider(height: 1, indent: 16, endIndent: 16),
                ListTile(
                  title: Text(languages[index]),
                  selected: state.language == languages[index],
                  selectedColor: AppColors.purple,
                  selectedTileColor: AppColors.surface,
                  trailing: state.language == languages[index]
                      ? const Icon(Icons.check, color: AppColors.purple)
                      : null,
                  onTap: () => state.chooseLanguage(languages[index]),
                ),
              ],
            ],
          ),
        ),
        const AppNote(
          'This setting changes AI replies. App menus stay in English for now.',
          icon: Icons.info_outline,
        ),
        _EnglishAmharicTranslator(state: state),
        AppButton(
          label: 'Continue',
          onPressed: () => state.navigate('privacy'),
        ),
      ],
    );
  }
}

class _EnglishAmharicTranslator extends StatefulWidget {
  const _EnglishAmharicTranslator({required this.state});

  final AppState state;

  @override
  State<_EnglishAmharicTranslator> createState() =>
      _EnglishAmharicTranslatorState();
}

class _EnglishAmharicTranslatorState extends State<_EnglishAmharicTranslator> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const SizedBox(height: 8),
      AppInput(
        controller: _text,
        label: 'English text to translate',
        hint: 'Enter a short sentence',
        maxLines: 3,
      ),
      if (widget.state.translationError case final error?)
        AppNote(error, icon: Icons.error_outline),
      if (widget.state.translationResult.isNotEmpty)
        AppNote(
          'Amharic translation:\n${widget.state.translationResult}',
          icon: Icons.translate,
        ),
      AppButton(
        label: widget.state.translationLoading
            ? 'Translating…'
            : 'Translate English to Amharic',
        onPressed: widget.state.translationLoading
            ? null
            : () => widget.state.translateEnglishToAmharic(_text.text),
      ),
      const AppNote(
        'The text is sent to Addis AI for translation. Do not enter private '
        'or identifying information.',
        icon: Icons.info_outline,
      ),
    ],
  );
}

class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({required this.state, super.key});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    return DemoPage(
      state: state,
      kicker: 'Privacy',
      title: 'Your story. Your control.',
      description: 'You decide what to share and with whom.',
      children: [
        AppCard(
          icon: Icons.visibility_outlined,
          title: 'Quick exit',
          subtitle: 'Switch to an ordinary calculator',
          onTap: () => state.navigate('disguise'),
        ),
        AppCard(
          icon: Icons.people_outline,
          title: 'Trusted contacts',
          subtitle: 'Choose your own safety network',
          onTap: () => state.navigate('contacts'),
        ),
        const AppNote('No app guarantees invisibility on a monitored device.'),
        AppButton(
          label: 'Enter Netsa',
          onPressed: () => state.navigate('home'),
        ),
      ],
    );
  }
}

class HomeScreen extends StatelessWidget {
  const HomeScreen({required this.state, super.key});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return DemoPage(
      state: state,
      kicker: 'Your private space',
      title: 'Support, on your terms.',
      description: 'Choose what you need. No report or account required.',
      header: false,
      children: [
        _HomeBrand(onQuickExit: () => state.navigate('disguise')),
        _HomeHero(onPressed: () => state.navigate('sos')),
        Text(
          'What are you experiencing?',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 10),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: width < 360 ? 0.68 : 0.72,
          children: [
            AppCard(
              tile: true,
              icon: Icons.shield_outlined,
              title: 'Physical violence',
              subtitle: 'Safety and protection',
              onTap: () => state.navigate('physical'),
            ),
            AppCard(
              tile: true,
              icon: Icons.devices_outlined,
              title: 'Online violence',
              subtitle: 'Blackmail, harassment & image abuse',
              onTap: () => state.navigate('digital'),
            ),
            AppCard(
              tile: true,
              icon: Icons.health_and_safety_outlined,
              title: 'Sexual violence',
              subtitle: 'Medical care and recovery',
              onTap: () => state.navigate('sexual'),
            ),
            AppCard(
              tile: true,
              icon: Icons.chat_bubble_outline,
              title: 'Emotional abuse',
              subtitle: 'Guidance and counseling',
              onTap: () => state.navigate('emotional'),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Text(
          'Your private tools',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        AppCard(
          icon: Icons.chat_bubble_outline,
          title: 'Talk to Netsa AI',
          subtitle: 'Private text and voice guidance',
          onTap: () => state.navigate('chat'),
        ),
        AppCard(
          icon: Icons.description_outlined,
          title: 'Report an incident',
          subtitle: 'Document privately',
          onTap: () => state.navigate('report'),
        ),
        AppCard(
          icon: Icons.folder_outlined,
          title: 'Evidence vault',
          subtitle: 'Manage records',
          onTap: () => state.navigate('vault'),
        ),
        AppCard(
          icon: Icons.favorite_border,
          title: 'Find support services',
          subtitle: 'Medical, legal, shelter and counseling',
          onTap: () => state.navigate('support'),
        ),
      ],
    );
  }
}

class _HomeBrand extends StatelessWidget {
  const _HomeBrand({required this.onQuickExit});

  final VoidCallback onQuickExit;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Row(
        children: [
          const _NetsaWordmark(),
          const Spacer(),
          IconButton.filledTonal(
            tooltip: 'Quick exit',
            onPressed: onQuickExit,
            icon: const Icon(Icons.visibility_outlined),
          ),
        ],
      ),
    );
  }
}

class _HomeHero extends StatelessWidget {
  const _HomeHero({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 18, bottom: 20),
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Need help right now?',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 5),
          const Text(
            'Reach someone you trust.',
            style: TextStyle(color: AppColors.secondaryText),
          ),
          const SizedBox(height: 14),
          AppButton(
            label: 'Silent SOS',
            icon: Icons.arrow_forward,
            onPressed: onPressed,
          ),
        ],
      ),
    );
  }
}
