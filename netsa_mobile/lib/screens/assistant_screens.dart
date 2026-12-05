import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/constants/app_colors.dart';
import '../services/app_state.dart';
import '../widgets/app_button.dart';
import '../widgets/app_card.dart';
import '../widgets/app_input.dart';
import '../widgets/app_note.dart';
import '../widgets/demo_page.dart';
import '../widgets/provider_card.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({required this.state, super.key});

  final AppState state;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _message = TextEditingController();
  final _scrollController = ScrollController();

  @override
  void dispose() {
    _message.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _send() {
    final text = _message.text.trim();
    if (widget.state.chatLoading || text.isEmpty) return;
    widget.state.sendMessage(text);
    _message.clear();
    FocusScope.of(context).unfocus();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) => DemoPage(
    state: widget.state,
    kicker: 'AI navigator',
    title: 'How can we support you?',
    children: [
      _ChatBubble(
        text: widget.state.tr(
          'Welcome. Share as much or as little as you choose. What would help today?',
        ),
        mine: false,
      ),
      for (final message in widget.state.messages)
        _ChatBubble(text: message.text, mine: message.isUser),
      if (widget.state.chatProviders.isNotEmpty) ...[
        const SizedBox(height: 6),
        Text(
          widget.state.tr('Verified matching providers'),
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 8),
        for (final provider in widget.state.chatProviders)
          ProviderCard(
            provider: provider,
            onTap: () => widget.state.openProvider(provider),
          ),
      ],
      Wrap(
        spacing: 8,
        runSpacing: 6,
        children: [
          for (final prompt in const [
            'Find a safe place',
            'Understand my rights',
            'Document an incident',
            'Urgent help',
          ])
            ActionChip(
              backgroundColor: Colors.white,
              side: const BorderSide(color: AppColors.inputBorder),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Back',
                    onPressed: state.goBack,
                    icon: const Icon(Icons.arrow_back, color: AppColors.text),
                  ),
                  const SizedBox(width: 4),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Netsa AI',
                          style: TextStyle(
                            color: AppColors.text,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          'Private · Conversations are not saved',
                          style: TextStyle(
                            color: AppColors.secondaryText,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (state.messages.isNotEmpty)
                    IconButton(
                      tooltip: 'Clear conversation',
                      onPressed: state.clearChat,
                      icon: const Icon(
                        Icons.delete_outline_rounded,
                        color: AppColors.secondaryText,
                      ),
                    ),
                  IconButton(
                    tooltip: 'Quick exit to calculator',
                    onPressed: () => state.navigate('disguise'),
                    icon: const Icon(
                      Icons.exit_to_app_rounded,
                      color: AppColors.text,
                    ),
                  ),
                ],
              ),
              label: Text(widget.state.tr(prompt)),
              onPressed: widget.state.chatLoading
                  ? null
                  : () => widget.state.sendMessage(widget.state.tr(prompt)),
            ),
        ],
      ),
      const SizedBox(height: 12),
      AppInput(
        controller: _message,
        label: widget.state.tr('Message'),
        hint: widget.state.tr('Avoid names or identifying details'),
        maxLines: 3,
      ),
      if (widget.state.chatError case final error?)
        AppNote(error, icon: Icons.error_outline),
      if (widget.state.chatLoading) ...[
        const LinearProgressIndicator(),
        const SizedBox(height: 8),
      ],
      AppButton(
        label: widget.state.chatLoading
            ? widget.state.tr('Waiting for AI…')
            : widget.state.tr('Send message'),
        onPressed: () {
          if (!widget.state.chatLoading && _message.text.trim().isNotEmpty) {
            widget.state.sendMessage(_message.text);
            _message.clear();
            FocusScope.of(context).unfocus();
          }
        },
      ),
      AppButton(
        label: widget.state.tr('Voice conversation'),
        variant: AppButtonVariant.light,
        onPressed: () => widget.state.navigate('voice'),
      ),
      AppButton(
        label: widget.state.tr('Clear conversation'),
        variant: AppButtonVariant.light,
        onPressed: widget.state.clearChat,
      ),
      const AppNote(
        'Live Addis AI responses use the language you selected. Messages are '
        'sent to Addis AI for processing and are not saved by Netsa. Do not '
        'include names, contact details, or other identifying information. '
        'This is not professional advice.',
        icon: Icons.info_outline,
      ),
    );
  }
}

class _ChatBubble extends StatelessWidget {
  const _ChatBubble({required this.text, required this.mine});

  final String text;
  final bool mine;

  @override
  Widget build(BuildContext context) => Align(
    alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
    child: Container(
      constraints: BoxConstraints(
        maxWidth: MediaQuery.sizeOf(context).width * .78,
      ),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: mine ? AppColors.burgundy : const Color(0xFFF4F4F5),
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(mine ? 18 : 4),
          topRight: Radius.circular(mine ? 4 : 18),
          bottomLeft: const Radius.circular(18),
          bottomRight: const Radius.circular(18),
        ),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: mine ? Colors.white : AppColors.text,
          fontSize: 14.5,
          height: 1.45,
        ),
      ),
    ),
  );
}

class VoiceScreen extends StatefulWidget {
  const VoiceScreen({required this.state, super.key});

  final AppState state;

  @override
  State<VoiceScreen> createState() => _VoiceScreenState();
}

class _VoiceScreenState extends State<VoiceScreen> {
  final _ttsText = TextEditingController();

  @override
  void dispose() {
    _ttsText.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final busy = state.voiceLoading || state.chatLoading;

    return DemoPage(
      state: state,
      kicker: 'Voice assistant',
      title: 'Speak in your language',
      description: 'Speak directly to the AI assistant and hear replies aloud.',
      children: [
        const SizedBox(height: 12),
        _VoiceWaveform(
          listening: state.voiceListening,
          speaking: state.voiceSpeaking,
          level: state.voiceLevel,
        ),
        const SizedBox(height: 12),
        if (state.voiceStatusMessage.isNotEmpty)
          AppNote(state.voiceStatusMessage, icon: Icons.graphic_eq_rounded),
        if (state.voiceTranscript.isNotEmpty)
          _ChatBubble(text: state.voiceTranscript, mine: true),
        if (state.voiceReply.isNotEmpty) ...[
          _ChatBubble(text: state.voiceReply, mine: false),
          AppButton(
            label: state.voiceSpeaking
                ? state.tr('Stop speaking')
                : state.tr('Replay reply aloud'),
            icon: state.voiceSpeaking
                ? Icons.volume_off_rounded
                : Icons.volume_up_outlined,
            variant: AppButtonVariant.light,
            onPressed: state.voiceSpeaking
                ? state.stopVoiceSpeaking
                : () => state.speakAiResponse(state.voiceReply),
          ),
        ],
        if (state.voiceError case final error?)
          AppNote(error, icon: Icons.error_outline),
        if (busy) ...[
          const LinearProgressIndicator(),
          const SizedBox(height: 8),
        ],
        AppButton(
          label: state.voiceListening
              ? state.tr('Stop & send')
              : state.tr('Tap to speak'),
          icon: state.voiceListening ? Icons.stop_rounded : Icons.mic_rounded,
          onPressed: busy ? null : state.toggleVoiceListening,
        ),
        if (state.voiceListening)
          AppButton(
            label: state.tr('Cancel recording'),
            variant: AppButtonVariant.light,
            onPressed: state.cancelVoiceListening,
          )
        else if (state.voiceSpeaking)
          AppButton(
            label: state.tr('Stop speaking'),
            icon: Icons.volume_off_rounded,
            variant: AppButtonVariant.light,
            onPressed: state.stopVoiceSpeaking,
          ),
        const SizedBox(height: 12),
        AppInput(
          controller: _ttsText,
          label: 'Text to speak aloud (${state.language})',
          hint: state.tr('Enter text to read aloud'),
          maxLines: 2,
        ),
        AppButton(
          label: state.voiceLoading
              ? state.tr('Preparing voice…')
              : state.tr('Speak text aloud'),
          icon: Icons.volume_up_outlined,
          variant: AppButtonVariant.light,
          onPressed: busy
              ? null
              : () => state.synthesizeVoicePrompt(_ttsText.text),
        ),
        AppButton(
          label: state.tr('Return to chat'),
          variant: AppButtonVariant.light,
          onPressed: () => state.navigate('chat'),
        ),
        const AppNote(
          'Uses your microphone to capture your voice question, sends it to the AI assistant, and speaks replies aloud in your selected language.',
          icon: Icons.info_outline,
        ),
      ],
    );
  }
}

class _VoiceWaveform extends StatelessWidget {
  const _VoiceWaveform({
    required this.listening,
    required this.speaking,
    required this.level,
  });

  final bool listening;
  final bool speaking;
  final double level;

  @override
  Widget build(BuildContext context) {
    const baseHeights = [20.0, 36.0, 52.0, 28.0, 46.0, 24.0];
    final activeColor = listening
        ? AppColors.danger
        : speaking
        ? AppColors.burgundy
        : AppColors.secondary;
    final boost = listening ? (0.35 + level * 0.9) : (speaking ? 0.75 : 0.45);

    return Center(
      child: SizedBox(
        height: 64,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            for (final base in baseHeights)
              AnimatedContainer(
                duration: const Duration(milliseconds: 120),
                width: 8,
                height: (base * boost).clamp(12.0, 62.0),
                margin: const EdgeInsets.symmetric(horizontal: 5),
                decoration: BoxDecoration(
                  color: activeColor,
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class DigitalSafetyScreen extends StatelessWidget {
  const DigitalSafetyScreen({required this.state, super.key});

  final AppState state;

  @override
  Widget build(BuildContext context) => DemoPage(
    state: state,
    kicker: 'Online violence',
    title: 'Digital Safety Center',
    description:
        'Explore support for online harassment, blackmail and unwanted image sharing.',
    children: [
      AppCard(
        icon: Icons.manage_search_rounded,
        title: 'Analyze a threatening message',
        subtitle: 'Private text analysis',
        onTap: () => state.navigate('analysis'),
      ),
      AppCard(
        icon: Icons.hide_image_outlined,
        title: 'Image abuse & sextortion',
        subtitle: 'Removal and reporting options',
        onTap: () => state.navigate('imageHelp'),
      ),
      AppCard(
        icon: Icons.lock_outline_rounded,
        title: 'Preserve evidence',
        subtitle: 'Use your existing private vault',
        onTap: () => state.navigate('vault'),
      ),
      AppCard(
        icon: Icons.verified_user_outlined,
        title: 'Account safety',
        subtitle: 'Review digital safety steps',
        onTap: () => state.navigate('accountSafety'),
      ),
      AppCard(
        icon: Icons.balance_rounded,
        title: 'Legal support',
        subtitle: 'Explore a confidential referral',
        onTap: () => state.openService('Legal'),
      ),
    ],
  );
}

class ThreatAnalysisScreen extends StatefulWidget {
  const ThreatAnalysisScreen({required this.state, super.key});

  final AppState state;

  @override
  State<ThreatAnalysisScreen> createState() => _ThreatAnalysisScreenState();
}

class _ThreatAnalysisScreenState extends State<ThreatAnalysisScreen> {
  late final TextEditingController _threat;

  @override
  void initState() {
    super.initState();
    _threat = TextEditingController(text: widget.state.threatText);
  }

  @override
  void dispose() {
    _threat.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => DemoPage(
    state: widget.state,
    kicker: 'Digital safety',
    title: 'Understand the message.',
    description:
        'Paste threatening text only. Do not upload intimate images.',
    children: [
      AppInput(
        controller: _threat,
        label: 'Message to analyze',
        maxLines: 5,
        onChanged: widget.state.setThreatText,
      ),
      AppButton(
        label: 'Use sample message',
        variant: AppButtonVariant.light,
        onPressed: () {
          widget.state.loadSampleThreat();
          _threat.text = widget.state.threatText;
        },
      ),
      AppButton(
        label: widget.state.threatAnalysisLoading
            ? 'Analyzing…'
            : 'Analyze message',
        onPressed: widget.state.threatAnalysisLoading
            ? null
            : () async {
                final accepted = await widget.state.analyzeThreat(_threat.text);
                if (!context.mounted) return;
                if (!accepted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Enter a message to analyze first.'),
                    ),
                  );
                }
              },
      ),
      if (widget.state.threatAnalysisError case final error?)
        AppNote(error, icon: Icons.error_outline),
      if (widget.state.threatAnalysisLoading) ...[
        const LinearProgressIndicator(),
        const SizedBox(height: 8),
      ],
      if (widget.state.threatAnalysis.isNotEmpty) ...[
        _AnalysisResult(widget.state.threatAnalysis),
        if (widget.state.threatProviders.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            'Verified support options',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          for (final provider in widget.state.threatProviders)
            ProviderCard(
              provider: provider,
              onTap: () => widget.state.openProvider(provider),
            ),
        ],
        AppButton(
          label: 'Create incident draft',
          onPressed: widget.state.createThreatReport,
        ),
        AppButton(
          label: 'Save to vault',
          variant: AppButtonVariant.light,
          onPressed: widget.state.saveThreatEvidence,
        ),
        AppButton(
          label: 'Explore reporting options',
          variant: AppButtonVariant.light,
          onPressed: () => widget.state.navigate('imageHelp'),
        ),
      ],
      const AppNote(
        'Text is processed by Addis AI and is not stored by Netsa. This is a '
        'limited screen, not a legal finding or proof a message is safe. '
        'Avoid including identifying details.',
        icon: Icons.info_outline,
      ),
    ],
  );
}

class _AnalysisResult extends StatelessWidget {
  const _AnalysisResult(this.result);

  final String result;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    margin: const EdgeInsets.symmetric(vertical: 10),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: AppColors.lightBurgundy,
      borderRadius: BorderRadius.circular(13),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(result, style: const TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        Text(
          'This is not a legal determination or proof that a message is safe.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      ],
    ),
  );
}

class ImageAbuseScreen extends StatelessWidget {
  const ImageAbuseScreen({required this.state, super.key});

  final AppState state;

  Future<void> _openResource(BuildContext context, String address) async {
    final opened = await launchUrl(
      Uri.parse(address),
      mode: LaunchMode.externalApplication,
    );
    if (!opened && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('This resource could not be opened.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) => DemoPage(
    state: state,
    kicker: 'Digital safety',
    title: 'Image abuse & blackmail',
    description: 'You can explore help without uploading private images.',
    children: [
      const AppNote(
        'If safe, preserve threatening text, account names and URLs. Avoid '
        'downloading or forwarding sexual images of minors. Consider professional '
        'support before taking actions that could escalate risk.',
      ),
      const _InfoCard(
        title: 'Platform reporting',
        body:
            'Use the relevant platform’s harassment or intimate-image reporting process.',
      ),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Image removal resources',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () =>
                    _openResource(context, 'https://stopncii.org/'),
                child: const Text('StopNCII.org — eligible adult cases'),
              ),
              TextButton(
                onPressed: () =>
                    _openResource(context, 'https://takeitdown.ncmec.org/'),
                child: const Text('Take It Down — images taken before age 18'),
              ),
              Text(
                'External sites may leave browser traces; use a safe device if possible.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
          ),
        ),
      ),
      AppButton(
        label: 'Explore legal support',
        onPressed: () => state.openService('Legal'),
      ),
      AppButton(
        label: 'Document an incident',
        variant: AppButtonVariant.light,
        onPressed: () {
          state.category = 'Digital abuse';
          state.navigate('report');
        },
      ),
    ],
  );
}

class AccountSafetyScreen extends StatefulWidget {
  const AccountSafetyScreen({required this.state, super.key});

  final AppState state;

  @override
  State<AccountSafetyScreen> createState() => _AccountSafetyScreenState();
}

class _AccountSafetyScreenState extends State<AccountSafetyScreen> {
  final _checked = <String, bool>{};

  static const _items = [
    'Review active login sessions',
    'Review location sharing',
    'Review account recovery options',
    'Consider unique passwords and two-factor authentication when safe',
  ];

  @override
  Widget build(BuildContext context) => DemoPage(
    state: widget.state,
    kicker: 'Digital safety',
    title: 'Account safety checkup',
    description:
        'Use a safer device if you suspect monitoring. Changes may alert someone who controls your account.',
    children: [
      for (final item in _items)
        CheckboxListTile(
          value: _checked[item] ?? false,
          onChanged: (value) => setState(() => _checked[item] = value ?? false),
          title: Text(item),
          controlAffinity: ListTileControlAffinity.leading,
          contentPadding: EdgeInsets.zero,
          activeColor: AppColors.secondary,
        ),
      const AppNote(
        'This checklist does not scan your device or detect spyware.',
      ),
      AppButton(
        label: 'Back to digital safety',
        onPressed: () => widget.state.navigate('digital'),
      ),
    ],
  );
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.title, required this.body});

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
