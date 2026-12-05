import 'package:flutter/material.dart';

import '../core/constants/app_colors.dart';
import '../services/app_state.dart';
import '../widgets/app_note.dart';
import '../widgets/demo_page.dart';
import 'assistant_screens.dart';
import 'auth_screens.dart';
import 'onboarding_screens.dart';
import 'records_screens.dart';
import 'safety_screens.dart';
import 'support_screens.dart';
import 'utility_screens.dart';

class AppShell extends StatefulWidget {
  const AppShell({this.state, super.key});

  final AppState? state;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> with WidgetsBindingObserver {
  late final AppState _state;
  late final bool _ownsState;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ownsState = widget.state == null;
    _state = widget.state ?? AppState();
    _state.initLocalSos();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _state.refreshSosStatus();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (_ownsState) _state.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _state,
      builder: (context, _) => PopScope(
        canPop: !_state.canGoBack,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _state.goBack();
        },
        child: Scaffold(
          body: LayoutBuilder(
            builder: (context, constraints) => Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Material(
                  color: _state.screen == 'disguise'
                      ? AppColors.calculatorBackground
                      : AppColors.surface,
                  child: SizedBox.expand(child: _screenFor(_state.screen)),
                ),
              ),
            ),
          ),
          bottomNavigationBar: _showNavigation
              ? DecoratedBox(
                  decoration: const BoxDecoration(
                    border: Border(top: BorderSide(color: AppColors.border)),
                  ),
                  child: _NetsaNavigationBar(
                    selectedIndex: _selectedTab,
                    tr: _state.tr,
                    onSelected: (index) => _state.navigateTab(_tabFor(index)),
                  ),
                )
              : null,
        ),
      ),
    );
  }

  bool get _showNavigation => !const {
    'welcome',
    'language',
    'privacy',
    'disguise',
    'auth',
  }.contains(_state.screen);

  int get _selectedTab => switch (_state.screen) {
    'pathways' ||
    'support' ||
    'service' ||
    'rights' ||
    'referrals' ||
    'dashboard' ||
    'emotional' ||
    'sexual' ||
    'medical' ||
    'digital' ||
    'analysis' ||
    'imageHelp' ||
    'accountSafety' ||
    'referral' ||
    'ussd' => 1,
    'sos' ||
    'physical' ||
    'confirm' ||
    'activation' ||
    'contacts' ||
    'offline' ||
    'recipient' ||
    'ack' => 2,
    'report' || 'review' => 3,
    'vault' || 'settings' => 4,
    _ => 0,
  };

  String _tabFor(int index) => switch (index) {
    0 => 'home',
    1 => 'pathways',
    2 => 'sos',
    3 => 'report',
    4 => 'settings',
    _ => 'home',
  };

  Widget _screenFor(String screen) => switch (screen) {
    'welcome' => WelcomeScreen(state: _state),
    'auth' => AuthScreen(state: _state),
    'language' => LanguageScreen(state: _state),
    'privacy' => PrivacyScreen(state: _state),
    'home' => HomeScreen(state: _state),
    'physical' => PhysicalScreen(state: _state),
    'emotional' => EmotionalScreen(state: _state),
    'chat' => ChatScreen(state: _state),
    'voice' => VoiceScreen(state: _state),
    'sos' => SosScreen(state: _state),
    'activation' => ActivationScreen(state: _state),
    'contacts' => ContactsScreen(state: _state),
    'offline' => OfflineScreen(state: _state),
    'confirm' => ConfirmAlertScreen(state: _state),
    'recipient' => RecipientScreen(state: _state),
    'ack' => AcknowledgedScreen(state: _state),
    'report' => IncidentReportScreen(state: _state),
    'review' => ReviewReportScreen(state: _state),
    'pathways' => PathwaysScreen(state: _state),
    'digital' => DigitalSafetyScreen(state: _state),
    'analysis' => ThreatAnalysisScreen(state: _state),
    'imageHelp' => ImageAbuseScreen(state: _state),
    'accountSafety' => AccountSafetyScreen(state: _state),
    'sexual' => SexualSupportScreen(state: _state),
    'medical' => MedicalScreen(state: _state),
    'support' => SupportDirectoryScreen(state: _state),
    'service' => ServiceDetailsScreen(state: _state),
    'rights' => RightsScreen(state: _state),
    'referral' => ReferralConsentScreen(state: _state),
    'referrals' => MyReferralsScreen(state: _state),
    'vault' => EvidenceVaultScreen(state: _state),
    'settings' => SettingsScreen(state: _state),
    'disguise' => CalculatorScreen(state: _state),
    'ussd' => UssdScreen(state: _state),
    'dashboard' => OrganizationDashboardScreen(state: _state),
    _ => DemoPage(
      state: _state,
      kicker: 'Netsa',
      title: 'Screen unavailable',
      children: [const AppNote('This screen is not part of the demo.')],
    ),
  };
}

class _NetsaNavigationBar extends StatelessWidget {
  const _NetsaNavigationBar({
    required this.selectedIndex,
    required this.tr,
    required this.onSelected,
  });

  final int selectedIndex;
  final String Function(String) tr;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) => NavigationBar(
    selectedIndex: selectedIndex,
    onDestinationSelected: onSelected,
    destinations: [
      NavigationDestination(
        icon: const Icon(Icons.home_outlined),
        selectedIcon: const Icon(Icons.home_rounded),
        label: tr('Home'),
      ),
      NavigationDestination(
        icon: const Icon(Icons.favorite_border_rounded),
        selectedIcon: const Icon(Icons.favorite_rounded),
        label: tr('Support'),
      ),
      NavigationDestination(
        icon: const Icon(Icons.shield_outlined),
        selectedIcon: const Icon(Icons.shield_rounded),
        label: tr('Safety'),
      ),
      NavigationDestination(
        icon: const Icon(Icons.description_outlined),
        selectedIcon: const Icon(Icons.description_rounded),
        label: tr('Report'),
      ),
      NavigationDestination(
        icon: const Icon(Icons.person_outline_rounded),
        selectedIcon: const Icon(Icons.person_rounded),
        label: tr('You'),
      ),
    ],
  );
}
