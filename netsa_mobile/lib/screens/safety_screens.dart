import 'package:flutter/material.dart';

import '../core/constants/app_colors.dart';
import '../models/sos_models.dart';
import '../services/app_state.dart';
import '../widgets/app_button.dart';
import '../widgets/app_card.dart';
import '../widgets/app_check_row.dart';
import '../widgets/app_input.dart';
import '../widgets/app_note.dart';
import '../widgets/demo_page.dart';
import '../widgets/l_gesture_pad.dart';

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
        icon: Icons.emergency_outlined,
        title: 'Silent SOS',
        subtitle: 'Emergency protection',
        onTap: () => state.navigate('sos'),
      ),
      AppCard(
        icon: Icons.night_shelter_outlined,
        title: 'Find somewhere safe',
        subtitle: 'Shelter support',
        onTap: () => state.openService('Shelter'),
      ),
      AppCard(
        icon: Icons.medical_services_outlined,
        title: 'Medical care',
        subtitle: 'Explore healthcare',
        onTap: () => state.openService('Health'),
      ),
      AppCard(
        icon: Icons.edit_note_rounded,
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
        icon: Icons.chat_bubble_outline_rounded,
        title: 'Talk privately',
        subtitle: 'AI guidance demo',
        onTap: () => state.navigate('chat'),
      ),
      AppCard(
        icon: Icons.psychology_outlined,
        title: 'Counseling',
        subtitle: 'Explore professional support',
        onTap: () => state.openService('Counseling'),
      ),
      AppCard(
        icon: Icons.shield_outlined,
        title: 'Safety planning',
        subtitle: 'Trusted contacts and protection',
        onTap: () => state.navigate('sos'),
      ),
      AppCard(
        icon: Icons.edit_note_rounded,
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

  Future<void> _guidePermissionsAndStart(
    BuildContext context, {
    required bool startProtection,
  }) async {
    final status = await state.requestSosPermissions();
    if (startProtection) {
      await state.toggleSosProtection();
    }
    if (!context.mounted) return;
    if (status.supported &&
        (state.sosConfig.lGestureEnabled ||
            state.sosConfig.lockScreenPadEnabled) &&
        !status.overlayGranted) {
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Allow L-gesture outside app'),
          content: const Text(
            'To draw "L" outside Netsa (via the floating edge button over other apps) '
            'and on your lock screen, allow "Display over other apps" for Netsa.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Later'),
            ),
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext);
                state.openOverlaySettings();
              },
              child: const Text('Open setting'),
            ),
          ],
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final active = state.sosStatus.protectionServiceRunning || state.sessionActive;
    final config = state.sosConfig;
    final status = state.sosStatus;
    final needsSetup = status.supported &&
        (!status.hasAutoSmsPermissions ||
            ((config.lGestureEnabled || config.lockScreenPadEnabled) &&
                !status.overlayGranted));
    final activeTriggers = [
      if (config.lGestureEnabled) 'Draw L',
      if (config.volumePatternEnabled) config.volumePattern,
      if (config.powerPatternEnabled) 'Power ×${config.powerPressCount}',
    ];

    return DemoPage(
      state: state,
      kicker: 'Safety',
      title: 'Help when you need it.',
      children: [
        Center(
          child: Column(
            children: [
              Chip(
                backgroundColor: AppColors.lightBurgundy,
                side: BorderSide.none,
                shape: const StadiumBorder(),
                labelStyle: const TextStyle(
                  color: AppColors.burgundy,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
                label: Text(
                  active
                      ? 'Background protection active'
                      : 'Background protection off',
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: const BoxDecoration(
                  color: AppColors.sosRingOuter,
                  shape: BoxShape.circle,
                ),
                child: Container(
                  padding: const EdgeInsets.all(9),
                  decoration: const BoxDecoration(
                    color: AppColors.sosRingInner,
                    shape: BoxShape.circle,
                  ),
                  child: SizedBox(
                    width: 140,
                    height: 140,
                    child: FilledButton(
                      onPressed: () => state.navigate('confirm'),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.danger,
                        shape: const CircleBorder(),
                        elevation: 0,
                      ),
                      child: const Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            'SOS',
                            style: TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text('Send alert', style: TextStyle(fontSize: 12)),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
        if (config.lGestureEnabled)
          LGesturePad(
            title: 'Draw "L" for instant SMS SOS',
            subtitle: state.contacts.isEmpty
                ? 'Save at least one trusted contact below first'
                : 'Sends location + SMS to ${state.contacts.length} saved contact(s)',
            onRecognized: () async {
              final result = await state.triggerLocalSos('In-app L-gesture');
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(result.statusSummary)),
              );
            },
          ),
        if (state.sosDispatchLoading) ...[
          const LinearProgressIndicator(),
          const SizedBox(height: 8),
        ],
        if (state.lastSosDispatch case final last?)
          AppNote(
            'Last SOS (${last.triggerSource}): ${last.statusSummary}'
            '${last.mapsUrl != null ? '\n${last.mapsUrl}' : ''}',
            icon: last.sentCount > 0
                ? Icons.check_circle_outline
                : Icons.info_outline,
          ),
        if (needsSetup) ...[
          AppNote(
            'Permissions needed for automatic lock-screen SOS:\n'
            '• Location: ${status.locationGranted ? "Granted" : "Required"}\n'
            '• Automatic SMS: ${status.smsGranted ? "Granted" : "Required"}\n'
            '• External & lock-screen L-pad (Overlay): ${status.overlayGranted ? "Enabled" : "Required to draw L outside Netsa"}',
            icon: Icons.warning_amber_rounded,
          ),
          AppButton(
            label: 'Grant lock-screen & SMS permissions',
            onPressed: () => _guidePermissionsAndStart(
              context,
              startProtection: false,
            ),
          ),
        ],
        AppButton(
          label: active
              ? 'Stop background protection'
              : 'Start background protection',
          variant: AppButtonVariant.light,
          onPressed: active
              ? state.toggleSosProtection
              : () => _guidePermissionsAndStart(
                  context,
                  startProtection: true,
                ),
        ),
        AppButton(
          label: 'Open lock-screen L-pad',
          variant: AppButtonVariant.light,
          onPressed: state.launchLockScreenPad,
        ),
        AppCard(
          icon: Icons.group_outlined,
          title: 'Trusted contacts',
          subtitle: '${state.contacts.length} saved locally on this device',
          onTap: () => state.navigate('contacts'),
        ),
        AppCard(
          icon: Icons.sensors_rounded,
          title: 'Gesture & button triggers',
          subtitle: activeTriggers.isEmpty
              ? 'Tap to configure triggers'
              : activeTriggers.join(' · '),
          onTap: () => state.navigate('activation'),
        ),
        AppCard(
          icon: Icons.sms_outlined,
          title: 'Offline emergency SMS',
          subtitle: 'Message preview & dispatch status',
          onTap: () => state.navigate('offline'),
        ),
        const AppNote(
          'Local SMS + GPS works without internet or a backend account once Location and SMS permissions are granted.',
          icon: Icons.info_outline,
        ),
      ],
    );
  }
}

class ConfirmAlertScreen extends StatelessWidget {
  const ConfirmAlertScreen({required this.state, super.key});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final verified = state.verifiedContacts;
    final canCreateLive = state.isAuthenticated && verified.isNotEmpty;
    final hasLocalContacts = state.contacts.isNotEmpty;
    return DemoPage(
      state: state,
      kicker: hasLocalContacts || canCreateLive ? 'Emergency alert' : 'SOS alert',
      title: 'Confirm emergency alert',
      description: hasLocalContacts
          ? 'Sends a text message with your GPS location directly from this phone to ${state.contacts.length} saved contact(s).'
          : 'Add at least one emergency contact on this phone to send SMS alerts.',
      children: [
        AppNote(
          hasLocalContacts
              ? '${state.contacts.length} local contact(s) ready for SMS.'
              : 'No saved contacts yet.',
        ),
        if (state.lastSosDispatch case final last?)
          AppNote(
            'Last SOS: ${last.statusSummary}',
            icon: Icons.info_outline,
          ),
        if (state.alertError case final error?)
          AppNote(error, icon: Icons.error_outline),
        if (state.alertLoading || state.sosDispatchLoading) ...[
          const LinearProgressIndicator(),
          const SizedBox(height: 8),
        ],
        if (hasLocalContacts)
          AppButton(
            label: state.sosDispatchLoading
                ? 'Sending SMS + location…'
                : 'Send emergency SMS + location',
            variant: AppButtonVariant.danger,
            onPressed: state.sosDispatchLoading
                ? null
                : () async {
                    final res = await state.triggerLocalSos('Manual SOS');
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(res.statusSummary)),
                    );
                    if (res.sentCount > 0 || res.usedComposerFallback) {
                      state.navigate('offline');
                    }
                  },
          )
        else
          AppButton(
            label: 'Add emergency contacts',
            onPressed: () => state.navigate('contacts'),
          ),
        if (canCreateLive)
          AppButton(
            label: 'Also create backend alert record',
            variant: AppButtonVariant.light,
            onPressed: state.alertLoading
                ? null
                : () async {
                    final ids = verified
                        .take(5)
                        .map((c) => c.id!)
                        .toList();
                    final ok = await state.createBackendEmergencyAlert(ids);
                    if (ok && context.mounted) {
                      state.navigate('recipient');
                    }
                  },
          )
        else
          AppButton(
            label: 'Preview recipient experience',
            variant: AppButtonVariant.light,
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
}

class ActivationScreen extends StatefulWidget {
  const ActivationScreen({required this.state, super.key});

  final AppState state;

  @override
  State<ActivationScreen> createState() => _ActivationScreenState();
}

class _ActivationScreenState extends State<ActivationScreen> {
  late final TextEditingController _message;
  late bool _lGesture;
  late bool _lockScreenPad;
  late bool _volumePatternEnabled;
  late String _volumePattern;
  late bool _powerPatternEnabled;
  late int _powerPressCount;
  late bool _includeLocation;
  String? _practiceFeedback;

  @override
  void initState() {
    super.initState();
    final cfg = widget.state.sosConfig;
    _message = TextEditingController(text: cfg.customMessage);
    _lGesture = cfg.lGestureEnabled;
    _lockScreenPad = cfg.lockScreenPadEnabled;
    _volumePatternEnabled = cfg.volumePatternEnabled;
    _volumePattern = SosConfig.supportedVolumePatterns.contains(cfg.volumePattern)
        ? cfg.volumePattern
        : SosConfig.supportedVolumePatterns.first;
    _powerPatternEnabled = cfg.powerPatternEnabled;
    _powerPressCount = cfg.powerPressCount;
    _includeLocation = cfg.includeLocation;
  }

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  Future<void> _save({bool navigateBack = true}) async {
    final next = widget.state.sosConfig.copyWith(
      lGestureEnabled: _lGesture,
      lockScreenPadEnabled: _lockScreenPad,
      volumePatternEnabled: _volumePatternEnabled,
      volumePattern: _volumePattern,
      powerPatternEnabled: _powerPatternEnabled,
      powerPressCount: _powerPressCount,
      includeLocation: _includeLocation,
      customMessage: _message.text.trim().isEmpty
          ? 'SOS! I need urgent help. Please check my location:'
          : _message.text.trim(),
    );
    await widget.state.updateSosConfig(next);
    if (!mounted) return;
    if (navigateBack) {
      widget.state.navigate('sos');
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = widget.state.sosStatus;
    return DemoPage(
      state: widget.state,
      kicker: 'Safety settings',
      title: 'Discreet activation',
      description:
          'Configure offline phone triggers to send your GPS location by SMS to saved contacts.',
      children: [
        AppCheckRow(
          title: 'Draw "L" gesture SOS',
          value: _lGesture,
          onChanged: (value) => setState(() => _lGesture = value),
        ),
        AppCheckRow(
          title: 'Auto-open "L" pad when screen wakes',
          value: _lockScreenPad,
          onChanged: (value) => setState(() => _lockScreenPad = value),
        ),
        AppCheckRow(
          title: 'Volume button pattern SOS',
          value: _volumePatternEnabled,
          onChanged: (value) => setState(() => _volumePatternEnabled = value),
        ),
        if (_volumePatternEnabled) ...[
          const SizedBox(height: 6),
          Text('Volume pattern', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 6),
          DropdownButtonFormField<String>(
            initialValue: _volumePattern,
            isExpanded: true,
            items: [
              for (final p in SosConfig.supportedVolumePatterns)
                DropdownMenuItem(value: p, child: Text(p)),
            ],
            onChanged: (value) =>
                setState(() => _volumePattern = value ?? _volumePattern),
          ),
          const SizedBox(height: 10),
        ],
        AppCheckRow(
          title: 'Power button rapid-press SOS',
          value: _powerPatternEnabled,
          onChanged: (value) => setState(() => _powerPatternEnabled = value),
        ),
        if (_powerPatternEnabled) ...[
          const SizedBox(height: 6),
          Text(
            'Power presses to trigger',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 6),
          DropdownButtonFormField<int>(
            initialValue: _powerPressCount,
            isExpanded: true,
            items: const [
              DropdownMenuItem(value: 5, child: Text('5 presses (recommended)')),
              DropdownMenuItem(value: 4, child: Text('4 presses')),
              DropdownMenuItem(value: 3, child: Text('3 presses')),
            ],
            onChanged: (value) =>
                setState(() => _powerPressCount = value ?? _powerPressCount),
          ),
          const SizedBox(height: 10),
        ],
        AppCheckRow(
          title: 'Attach GPS location link to SMS',
          value: _includeLocation,
          onChanged: (value) => setState(() => _includeLocation = value),
        ),
        const SizedBox(height: 8),
        AppInput(
          controller: _message,
          label: 'Emergency SMS text',
          hint: 'SOS! I need urgent help. Please check my location:',
          maxLines: 2,
        ),
        LGesturePad(
          title: 'Practice "L" gesture here',
          subtitle: 'Test drawing an L (will not send an SMS here)',
          height: 155,
          onRecognized: () => setState(() {
            _practiceFeedback = '"L" recognized cleanly.';
          }),
          onNotRecognized: () => setState(() {
            _practiceFeedback = 'Not recognized — draw straight down, then right.';
          }),
        ),
        if (_practiceFeedback != null)
          AppNote(_practiceFeedback!, icon: Icons.gesture_rounded),
        AppNote(
          'Permissions on this phone:\n'
          '• Location: ${status.locationGranted ? "Granted" : "Needed"}\n'
          '• Background Location (all the time): ${status.backgroundLocationGranted ? "Granted" : "Recommended"}\n'
          '• Direct SMS: ${status.smsGranted ? "Granted" : "Needed (falls back to SMS app)"}\n'
          '• External & lock-screen L-pad (Overlay): ${status.overlayGranted ? "Enabled" : "Needed to draw L outside Netsa"}\n'
          '• Background Volume keys (Accessibility): ${status.accessibilityEnabled ? "Enabled" : "Optional"}',
          icon: Icons.verified_user_outlined,
        ),
        AppButton(
          label: 'Grant Location & SMS permissions',
          variant: AppButtonVariant.light,
          onPressed: () async {
            final updated = await widget.state.requestSosPermissions();
            if (!context.mounted) return;
            if (updated.supported &&
                (_lGesture || _lockScreenPad) &&
                !updated.overlayGranted) {
              await showDialog<void>(
                context: context,
                builder: (dialogContext) => AlertDialog(
                  title: const Text('Allow L-gesture outside app'),
                  content: const Text(
                    'To draw "L" outside Netsa (floating edge button over any app) '
                    'and on the lock screen, enable "Display over other apps" for Netsa.',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(dialogContext),
                      child: const Text('Later'),
                    ),
                    TextButton(
                      onPressed: () {
                        Navigator.pop(dialogContext);
                        widget.state.openOverlaySettings();
                      },
                      child: const Text('Open setting'),
                    ),
                  ],
                ),
              );
            }
          },
        ),
        AppButton(
          label: 'Allow background location (all the time)',
          variant: AppButtonVariant.light,
          onPressed: widget.state.requestBackgroundLocationPermission,
        ),
        AppButton(
          label: 'Enable outside-app & lock-screen overlay',
          variant: AppButtonVariant.light,
          onPressed: widget.state.openOverlaySettings,
        ),
        AppButton(
          label: 'Enable background Volume listener',
          variant: AppButtonVariant.light,
          onPressed: widget.state.openAccessibilitySettings,
        ),
        AppButton(
          label: 'Open phone 5-press Emergency SOS',
          variant: AppButtonVariant.light,
          onPressed: widget.state.openSystemEmergencySosSettings,
        ),
        AppButton(
          label: 'Save & enable protection',
          onPressed: () async {
            await _save(navigateBack: false);
            if (!widget.state.sosStatus.protectionServiceRunning) {
              await widget.state.toggleSosProtection();
            }
            if (!mounted) return;
            widget.state.navigate('sos');
          },
        ),
        const AppNote(
          'Screen-off vs screen-on hardware note: Stock Android powers down the touchscreen while the phone is asleep (screen off), so no third-party app can read an "L" drawing on a black sleeping screen. '
          'When the phone is asleep, use the Power button rapid-press trigger (5 presses ~0.7–1s apart within 9 seconds; disable Samsung 2x-power Camera shortcut if it intercepts presses) or Android\'s built-in 5-press Emergency SOS with Direct SMS + Location granted. '
          'When awake, draw "L" via the discreet floating edge tab over any app, the "Netsa L-Pad" Quick Settings tile, or inside the app/Calculator disguise (and enable "Auto-open L pad when screen wakes" above only if you want it on wake).',
          icon: Icons.info_outline,
        ),
      ],
    );
  }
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
  final _relationship = TextEditingController();
  bool _isPrimary = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _relationship.dispose();
    super.dispose();
  }

  Future<void> _removeContact(int index) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove trusted contact?'),
        content: Text(
          widget.state.isAuthenticated
              ? 'This trusted contact will be removed from your account.'
              : 'This fictional demo contact will be removed.',
        ),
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
    if (confirmed == true) await widget.state.removeContact(index);
  }

  @override
  Widget build(BuildContext context) {
    final authed = widget.state.isAuthenticated;
    return DemoPage(
      state: widget.state,
      kicker: 'Safety network',
      title: 'Your circle of trust',
      children: [
        if (widget.state.contactsLoading) ...[
          const LinearProgressIndicator(),
          const SizedBox(height: 8),
        ],
        if (widget.state.contactsError case final error?)
          AppNote(error, icon: Icons.error_outline),
        for (var index = 0; index < widget.state.contacts.length; index++)
          AppCard(
            icon: Icons.person_outline_rounded,
            title: widget.state.contacts[index].name,
            subtitle: [
              widget.state.contacts[index].phone,
              if (widget.state.contacts[index].relationship != null &&
                  widget.state.contacts[index].relationship!.isNotEmpty)
                widget.state.contacts[index].relationship!,
              if (widget.state.contacts[index].isPrimary) 'Primary',
              if (authed)
                widget.state.contacts[index].isVerified
                    ? 'Verified'
                    : 'Pending verification',
              'Tap to remove',
            ].join(' · '),
            onTap: () => _removeContact(index),
          ),
        AppInput(controller: _name, label: 'Name', hint: 'Trusted contact'),
        AppInput(
          controller: _phone,
          label: 'Phone',
          hint: authed ? '+251911123456 or 0911123456' : 'Fictional number',
          keyboardType: TextInputType.phone,
        ),
        if (authed) ...[
          AppInput(
            controller: _relationship,
            label: 'Relationship (optional)',
            hint: 'Friend, Sister, Advocate',
          ),
          AppCheckRow(
            title: 'Primary trusted contact',
            value: _isPrimary,
            onChanged: (value) => setState(() => _isPrimary = value),
          ),
        ],
        AppButton(
          label: 'Add contact',
          onPressed: widget.state.contactsLoading
              ? null
              : () async {
                  final ok = authed
                      ? await widget.state.addContactRemote(
                          name: _name.text,
                          phone: _phone.text,
                          relationship: _relationship.text,
                          isPrimary: _isPrimary,
                        )
                      : widget.state.addContact(_name.text, _phone.text);
                  if (!context.mounted) return;
                  if (ok) {
                    _name.clear();
                    _phone.clear();
                    _relationship.clear();
                    setState(() => _isPrimary = false);
                    FocusScope.of(context).unfocus();
                  } else if (!authed) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Enter a name and phone number.'),
                      ),
                    );
                  }
                },
        ),
        if (!authed) ...[
          const AppNote(
            'Emergency contacts are saved locally on this device for offline SOS SMS. You can optionally sign in to sync with the server.',
            icon: Icons.info_outline,
          ),
          AppButton(
            label: 'Sign in to sync contacts',
            variant: AppButtonVariant.light,
            onPressed: () => widget.state.navigate('auth'),
          ),
        ],
        AppButton(
          label: 'Back to safety',
          variant: AppButtonVariant.light,
          onPressed: () => widget.state.navigate('sos'),
        ),
      ],
    );
  }
}

class OfflineScreen extends StatelessWidget {
  const OfflineScreen({required this.state, super.key});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final preview = state.sosConfig.includeLocation
        ? '${state.sosConfig.customMessage} https://maps.google.com/?q=9.032000,38.746900'
        : state.sosConfig.customMessage;
    return DemoPage(
      state: state,
      kicker: 'Offline assistance',
      title: 'Emergency SMS',
      description:
          'Sends a direct cellular SMS with your GPS location to ${state.contacts.length} locally saved contact(s) without internet.',
      children: [
        _MessageBubble(preview),
        if (state.lastSosDispatch case final last?)
          AppNote(
            'Last dispatch (${last.triggerSource}):\n'
            '${last.statusSummary}\n'
            '${last.timestampIso}'
            '${last.mapsUrl != null ? '\n${last.mapsUrl}' : ''}',
            icon: last.sentCount > 0
                ? Icons.check_circle_outline
                : Icons.info_outline,
          ),
        if (state.sosDispatchLoading) ...[
          const LinearProgressIndicator(),
          const SizedBox(height: 8),
        ],
        AppButton(
          label: state.contacts.isEmpty
              ? 'Add saved contacts first'
              : 'Send emergency SMS + location now',
          variant: state.contacts.isEmpty
              ? AppButtonVariant.light
              : AppButtonVariant.danger,
          onPressed: state.sosDispatchLoading
              ? null
              : () async {
                  if (state.contacts.isEmpty) {
                    state.navigate('contacts');
                    return;
                  }
                  final res = await state.triggerLocalSos('Offline SMS screen');
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(res.statusSummary)),
                  );
                },
        ),
        AppButton(
          label: 'Preview recipient experience',
          variant: AppButtonVariant.light,
          onPressed: () => state.navigate('recipient'),
        ),
        const AppNote(
          'Requires cellular signal and Android SMS & Location permissions. If direct SMS permission is denied, Netsa opens the phone SMS composer.',
          icon: Icons.info_outline,
        ),
      ],
    );
  }
}

class RecipientScreen extends StatelessWidget {
  const RecipientScreen({required this.state, super.key});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final alert = state.latestAlert;
    final firstToken = alert != null && alert.recipients.isNotEmpty
        ? alert.recipients.first.acknowledgementToken
        : null;
    return DemoPage(
      state: state,
      kicker: alert != null ? 'Emergency alert · Created' : 'Trusted contact · Demo',
      title: 'A safety alert',
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [AppColors.gradientStart, AppColors.gradientEnd],
            ),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                alert != null
                    ? 'Alert record created'
                    : 'Test assistance request',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                alert != null
                    ? 'Delivery: ${alert.deliveryStatus} · No SMS sent by server'
                    : 'Fictional sender · Location not collected',
                style: const TextStyle(color: AppColors.heroTint),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (alert != null) ...[
          AppNote(
            'Alert ID: ${alert.id}\nStatus: ${alert.status}\nRecipients: ${alert.recipients.length}',
            icon: Icons.info_outline,
          ),
          if (state.alertError case final error?)
            AppNote(error, icon: Icons.error_outline),
        ],
        const _IllustrativeMap(),
        AppButton(
          label: firstToken != null
              ? (state.alertLoading
                    ? 'Acknowledging…'
                    : 'Acknowledge alert token')
              : 'Acknowledge test alert',
          onPressed: state.alertLoading
              ? null
              : () async {
                  if (firstToken != null) {
                    final ok = await state.acknowledgeAlertWithToken(
                      firstToken,
                    );
                    if (ok && context.mounted) {
                      state.navigate('ack');
                    }
                  } else {
                    state.navigate('ack');
                  }
                },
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
        icon: Icons.medical_services_outlined,
        title: 'I need medical care',
        subtitle: 'Time-sensitive and ongoing care',
        onTap: () => state.navigate('medical'),
      ),
      AppCard(
        icon: Icons.chat_bubble_outline_rounded,
        title: 'I need someone to talk to',
        subtitle: 'Counseling and private guidance',
        onTap: () => state.openService('Counseling'),
      ),
      AppCard(
        icon: Icons.balance_rounded,
        title: 'Understand my rights',
        subtitle: 'Qualified legal support',
        onTap: () => state.openService('Legal'),
      ),
      AppCard(
        icon: Icons.edit_note_rounded,
        title: 'Document what happened',
        subtitle: 'Optional confidential report',
        onTap: () {
          state.category = 'Sexual violence';
          state.navigate('report');
        },
      ),
      AppCard(
        icon: Icons.night_shelter_outlined,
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
      color: AppColors.lightBurgundy,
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
      color: AppColors.lightBurgundy,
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
