import 'package:flutter/material.dart';

import '../core/constants/app_colors.dart';
import '../services/app_state.dart';
import '../widgets/app_button.dart';
import '../widgets/app_card.dart';
import '../widgets/app_choice_chip.dart';
import '../widgets/app_input.dart';
import '../widgets/app_note.dart';
import '../widgets/demo_page.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({required this.state, super.key});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    return DemoPage(
      state: state,
      header: false,
      children: [
        const Row(
          children: [
            Text(
              'netsa',
              style: TextStyle(
                color: AppColors.burgundy,
                fontSize: 38,
                fontWeight: FontWeight.w800,
                letterSpacing: -3,
              ),
            ),
            Text(
              '.',
              style: TextStyle(
                color: AppColors.gradientEnd,
                fontSize: 38,
                fontWeight: FontWeight.w800,
                letterSpacing: -3,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          state.tr('ነፃ · FREEDOM'),
          style: const TextStyle(
            color: AppColors.secondary,
            fontSize: 10,
            letterSpacing: 2,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 12),
        Center(
          child: Image.asset(
            'assets/images/netsa_logo.png',
            width: 210,
            height: 210,
            fit: BoxFit.contain,
            semanticLabel: 'Netsa logo',
          ),
        ),
        const SizedBox(height: 8),
        Text(
          state.tr('A SPACE OF YOUR OWN'),
          style: const TextStyle(
            color: AppColors.secondary,
            fontSize: 10,
            letterSpacing: 2,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          state.tr('Safety.\nOn your terms.'),
          style: Theme.of(context).textTheme.headlineLarge,
        ),
        const SizedBox(height: 8),
        Text(
          state.tr('Private support. Your language. Your choice.'),
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 14),
        AppButton(
          label: state.tr('Get started'),
          onPressed: () => state.navigate('language'),
        ),
        AppButton(
          label: state.tr('Explore without an account'),
          variant: AppButtonVariant.light,
          onPressed: () => state.navigate('home'),
        ),
        if (state.isAuthenticated)
          Center(
            child: TextButton(
              onPressed: () => state.navigateTab(
                state.isOrganization ? 'dashboard' : 'home',
              ),
              child: Text(
                'Signed in · Open ${state.isOrganization ? 'workspace' : 'home'}',
              ),
            ),
          )
        else
          Center(
            child: TextButton(
              onPressed: () => state.navigate('auth'),
              child: Text(state.tr('Sign in or create account')),
            ),
          ),
      ],
    );
  }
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
        for (final language in languages)
          AppCard(
            icon: Icons.language_rounded,
            title: language,
            subtitle: state.language == language
                ? state.tr('Selected')
                : state.tr('Select language'),
            trailing: state.language == language
                ? const Icon(
                    Icons.check_circle,
                    color: AppColors.secondary,
                    size: 20,
                  )
                : null,
            onTap: () => state.chooseLanguage(language),
          ),
        AppNote(
          state.tr('Your selected language updates both app menus and AI replies.'),
          icon: Icons.info_outline,
        ),
        _EnglishAmharicTranslator(state: state),
        AppButton(
          label: state.tr('Continue'),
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
  late String _targetCode;

  static const _targets = [
    ('am', 'Amharic'),
    ('om', 'Afaan Oromoo'),
    ('ti', 'Tigrinya'),
  ];

  @override
  void initState() {
    super.initState();
    _targetCode = _syncTargetCode(widget.state.languageCode);
  }

  @override
  void didUpdateWidget(covariant _EnglishAmharicTranslator oldWidget) {
    super.didUpdateWidget(oldWidget);
    final code = widget.state.languageCode;
    if (const {'am', 'om', 'ti'}.contains(code) && code != _targetCode) {
      _targetCode = code;
    }
  }

  String _syncTargetCode(String code) =>
      const {'am', 'om', 'ti'}.contains(code) ? code : 'am';

  String get _targetLabel =>
      _targets.firstWhere((item) => item.$1 == _targetCode).$2;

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
      Wrap(
        children: [
          for (final target in _targets)
            AppChoiceChip(
              label: target.$2,
              selected: _targetCode == target.$1,
              onTap: () => setState(() => _targetCode = target.$1),
            ),
        ],
      ),
      AppInput(
        controller: _text,
        label: widget.state.tr('English text to translate'),
        hint: widget.state.tr('Enter a short sentence'),
        maxLines: 3,
      ),
      if (widget.state.translationError case final error?)
        AppNote(error, icon: Icons.error_outline),
      if (widget.state.translationResult.isNotEmpty)
        AppNote(
          '$_targetLabel translation:\n${widget.state.translationResult}',
          icon: Icons.translate,
        ),
      AppButton(
        label: widget.state.translationLoading
            ? widget.state.tr('Translating…')
            : 'Translate English to $_targetLabel',
        onPressed: widget.state.translationLoading
            ? null
            : () => widget.state.translateText(
                _text.text,
                sourceLanguage: 'en',
                targetLanguage: _targetCode,
              ),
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
          icon: Icons.calculate_outlined,
          title: state.tr('Quick exit'),
          subtitle: state.tr('Switch to an ordinary calculator'),
          onTap: () => state.navigate('disguise'),
        ),
        AppCard(
          icon: Icons.group_outlined,
          title: state.tr('Trusted contacts'),
          subtitle: state.tr('Choose your own safety network'),
          onTap: () => state.navigate('contacts'),
        ),
        const AppNote('No app guarantees invisibility on a monitored device.'),
        AppButton(
          label: state.tr('Enter Netsa'),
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
    return DemoPage(
      state: state,
      header: false,
      children: [
        _HomeBrand(
          quickExitLabel: state.tr('Quick exit'),
          onQuickExit: () => state.navigate('disguise'),
        ),
        Text(
          state.tr('YOUR PRIVATE SPACE'),
          style: const TextStyle(
            color: AppColors.secondary,
            fontSize: 10,
            letterSpacing: 2,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          state.tr('Support, on your terms.'),
          style: Theme.of(context).textTheme.headlineLarge,
        ),
        const SizedBox(height: 8),
        Text(
          state.tr('Choose what you need. No report or account required.'),
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        _HomeHero(state: state, onPressed: () => state.navigate('sos')),
        Text(
          state.tr('What are you experiencing?'),
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 10),
        AppTileGrid(
          tiles: [
            AppCard(
              tile: true,
              icon: Icons.shield_outlined,
              title: state.tr('Physical violence'),
              subtitle: state.tr('Safety and protection'),
              onTap: () => state.navigate('physical'),
            ),
            AppCard(
              tile: true,
              icon: Icons.phonelink_lock_outlined,
              title: state.tr('Online violence'),
              subtitle: state.tr('Blackmail, harassment & image abuse'),
              onTap: () => state.navigate('digital'),
            ),
            AppCard(
              tile: true,
              icon: Icons.healing_outlined,
              title: state.tr('Sexual violence'),
              subtitle: state.tr('Medical care and recovery'),
              onTap: () => state.navigate('sexual'),
            ),
            AppCard(
              tile: true,
              icon: Icons.psychology_outlined,
              title: state.tr('Emotional abuse'),
              subtitle: state.tr('Guidance and counseling'),
              onTap: () => state.navigate('emotional'),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Text(
          state.tr('Your private tools'),
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 10),
        AppCard(
          icon: Icons.chat_bubble_outline_rounded,
          title: state.tr('Talk to Netsa AI'),
          subtitle: state.tr('Private text and voice guidance'),
          onTap: () => state.navigate('chat'),
        ),
        AppCard(
          icon: Icons.edit_note_rounded,
          title: state.tr('Report an incident'),
          subtitle: state.tr('Document privately'),
          onTap: () => state.navigate('report'),
        ),
        AppCard(
          icon: Icons.lock_outline_rounded,
          title: state.tr('Evidence vault'),
          subtitle: state.tr('Manage records'),
          onTap: () => state.navigate('vault'),
        ),
        AppCard(
          icon: Icons.volunteer_activism_outlined,
          title: state.tr('Find support services'),
          subtitle: state.tr('Medical, legal, shelter and counseling'),
          onTap: () => state.navigate('support'),
        ),
      ],
    );
  }
}

class _HomeBrand extends StatelessWidget {
  const _HomeBrand({
    required this.quickExitLabel,
    required this.onQuickExit,
  });

  final String quickExitLabel;
  final VoidCallback onQuickExit;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Row(
        children: [
          const Text(
            'netsa',
            style: TextStyle(
              color: AppColors.burgundy,
              fontSize: 38,
              fontWeight: FontWeight.w800,
              letterSpacing: -3,
            ),
          ),
          const Text(
            '.',
            style: TextStyle(
              color: AppColors.gradientEnd,
              fontSize: 38,
              fontWeight: FontWeight.w800,
              letterSpacing: -3,
            ),
          ),
          const Spacer(),
          IconButton(
            tooltip: quickExitLabel,
            onPressed: onQuickExit,
            style: IconButton.styleFrom(
              backgroundColor: AppColors.lightBurgundy,
              foregroundColor: AppColors.burgundy,
              fixedSize: const Size(40, 40),
            ),
            icon: const Icon(Icons.exit_to_app_rounded, size: 20),
          ),
        ],
      ),
    );
  }
}

class _HomeHero extends StatelessWidget {
  const _HomeHero({required this.state, required this.onPressed});

  final AppState state;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 18, bottom: 20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.gradientStart, AppColors.gradientEnd],
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: AppColors.burgundy.withValues(alpha: 0.13),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Stack(
          children: [
            Positioned(
              right: -14,
              top: -24,
              child: IgnorePointer(
                child: Icon(
                  Icons.shield_outlined,
                  size: 155,
                  color: Colors.white.withValues(alpha: 0.08),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    state.tr('IMMEDIATE PROTECTION'),
                    style: const TextStyle(
                      color: AppColors.heroTint,
                      fontSize: 10,
                      letterSpacing: 2,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    state.tr('Need help right now?'),
                    style: Theme.of(
                      context,
                    ).textTheme.headlineMedium?.copyWith(color: Colors.white),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    state.tr('Reach someone you trust.'),
                    style: const TextStyle(color: AppColors.heroTint),
                  ),
                  const SizedBox(height: 14),
                  AppButton(
                    label: state.tr('Silent SOS →'),
                    variant: AppButtonVariant.white,
                    onPressed: onPressed,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
