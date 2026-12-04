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
        const Text(
          'ነፃ · FREEDOM',
          style: TextStyle(
            color: AppColors.secondary,
            fontSize: 10,
            letterSpacing: 2,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 12),
        const Center(child: _ProtectiveFlower()),
        const SizedBox(height: 8),
        const Text(
          'A SPACE OF YOUR OWN',
          style: TextStyle(
            color: AppColors.secondary,
            fontSize: 10,
            letterSpacing: 2,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'Safety.\nOn your terms.',
          style: Theme.of(context).textTheme.headlineLarge,
        ),
        const SizedBox(height: 8),
        Text(
          'Private support. Your language. Your choice.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 14),
        AppButton(
          label: 'Get started',
          onPressed: () => state.navigate('language'),
        ),
        AppButton(
          label: 'Explore without an account',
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
              child: const Text('Sign in or create account'),
            ),
          ),
      ],
    );
  }
}

class _ProtectiveFlower extends StatelessWidget {
  const _ProtectiveFlower();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 250,
      height: 210,
      child: CustomPaint(painter: _FlowerPainter()),
    );
  }
}

class _FlowerPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final scale = size.width / 300;
    canvas.drawCircle(
      center,
      104 * scale,
      Paint()..color = AppColors.lightBurgundy,
    );
    final petalPaint = Paint()
      ..color = AppColors.inputBorder
      ..style = PaintingStyle.fill;
    final outline = Paint()
      ..color = AppColors.secondary
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    for (var index = 0; index < 8; index++) {
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(index * 3.141592653589793 / 4);
      final rect = Rect.fromCenter(
        center: Offset(0, -47 * scale),
        width: 68 * scale,
        height: 128 * scale,
      );
      canvas.drawOval(rect, petalPaint);
      canvas.drawOval(rect, outline);
      canvas.restore();
    }
    canvas.drawCircle(center, 35 * scale, Paint()..color = AppColors.burgundy);
    final check = Paint()
      ..color = Colors.white
      ..strokeWidth = 4 * scale
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final path = Path()
      ..moveTo(center.dx - 13 * scale, center.dy)
      ..lineTo(center.dx - 4 * scale, center.dy + 9 * scale)
      ..lineTo(center.dx + 15 * scale, center.dy - 12 * scale);
    canvas.drawPath(path, check);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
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
                ? 'Selected'
                : 'Select language',
            trailing: state.language == language
                ? const Icon(
                    Icons.check_circle,
                    color: AppColors.secondary,
                    size: 20,
                  )
                : null,
            onTap: () => state.chooseLanguage(language),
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
  String _targetCode = 'am';

  static const _targets = [
    ('am', 'Amharic'),
    ('om', 'Afaan Oromoo'),
    ('ti', 'Tigrinya'),
  ];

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
        label: 'English text to translate',
        hint: 'Enter a short sentence',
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
            ? 'Translating…'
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
          title: 'Quick exit',
          subtitle: 'Switch to an ordinary calculator',
          onTap: () => state.navigate('disguise'),
        ),
        AppCard(
          icon: Icons.group_outlined,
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
    return DemoPage(
      state: state,
      header: false,
      children: [
        _HomeBrand(onQuickExit: () => state.navigate('disguise')),
        const Text(
          'YOUR PRIVATE SPACE',
          style: TextStyle(
            color: AppColors.secondary,
            fontSize: 10,
            letterSpacing: 2,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Support, on your terms.',
          style: Theme.of(context).textTheme.headlineLarge,
        ),
        const SizedBox(height: 8),
        Text(
          'Choose what you need. No report or account required.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        _HomeHero(onPressed: () => state.navigate('sos')),
        Text(
          'What are you experiencing?',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 10),
        AppTileGrid(
          tiles: [
            AppCard(
              tile: true,
              icon: Icons.shield_outlined,
              title: 'Physical violence',
              subtitle: 'Safety and protection',
              onTap: () => state.navigate('physical'),
            ),
            AppCard(
              tile: true,
              icon: Icons.phonelink_lock_outlined,
              title: 'Online violence',
              subtitle: 'Blackmail, harassment & image abuse',
              onTap: () => state.navigate('digital'),
            ),
            AppCard(
              tile: true,
              icon: Icons.healing_outlined,
              title: 'Sexual violence',
              subtitle: 'Medical care and recovery',
              onTap: () => state.navigate('sexual'),
            ),
            AppCard(
              tile: true,
              icon: Icons.psychology_outlined,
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
        const SizedBox(height: 10),
        AppCard(
          icon: Icons.chat_bubble_outline_rounded,
          title: 'Talk to Netsa AI',
          subtitle: 'Private text and voice guidance',
          onTap: () => state.navigate('chat'),
        ),
        AppCard(
          icon: Icons.edit_note_rounded,
          title: 'Report an incident',
          subtitle: 'Document privately',
          onTap: () => state.navigate('report'),
        ),
        AppCard(
          icon: Icons.lock_outline_rounded,
          title: 'Evidence vault',
          subtitle: 'Manage records',
          onTap: () => state.navigate('vault'),
        ),
        AppCard(
          icon: Icons.volunteer_activism_outlined,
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
            tooltip: 'Quick exit',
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
  const _HomeHero({required this.onPressed});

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
                  const Text(
                    'IMMEDIATE PROTECTION',
                    style: TextStyle(
                      color: AppColors.heroTint,
                      fontSize: 10,
                      letterSpacing: 2,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Need help right now?',
                    style: Theme.of(
                      context,
                    ).textTheme.headlineMedium?.copyWith(color: Colors.white),
                  ),
                  const SizedBox(height: 5),
                  const Text(
                    'Reach someone you trust.',
                    style: TextStyle(color: AppColors.heroTint),
                  ),
                  const SizedBox(height: 14),
                  AppButton(
                    label: 'Silent SOS →',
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
