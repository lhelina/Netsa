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
  Widget build(BuildContext context) {
    final state = widget.state;
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(bottom: BorderSide(color: AppColors.border)),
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
            ),
            Expanded(
              child: ListView(
                controller: _scrollController,
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                children: [
                  const _ChatBubble(
                    text:
                        'Welcome to Netsa. Share as much or as little as you '
                        'choose—avoid names or identifying details. How can I '
                        'support you today?',
                    mine: false,
                  ),
                  for (final message in state.messages)
                    _ChatBubble(text: message.text, mine: message.isUser),
                  if (state.chatLoading)
                    const _ChatBubble(text: 'Thinking…', mine: false),
                  if (state.chatProviders.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Verified matching providers',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 8),
                    for (final provider in state.chatProviders)
                      ProviderCard(
                        provider: provider,
                        onTap: () => state.openProvider(provider),
                      ),
                  ],
                  if (state.chatError case final error?)
                    AppNote(error, icon: Icons.error_outline),
                ],
              ),
            ),
            if (state.messages.isEmpty)
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: Row(
                  children: [
                    for (final prompt in const [
                      'Find a safe place',
                      'Understand my rights',
                      'Document an incident',
                      'Urgent help',
                    ])
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ActionChip(
                          backgroundColor: Colors.white,
                          side: const BorderSide(color: AppColors.border),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                          ),
                          labelStyle: const TextStyle(
                            color: AppColors.text,
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                          label: Text(prompt),
                          onPressed: state.chatLoading
                              ? null
                              : () => state.sendMessage(prompt),
                        ),
                      ),
                  ],
                ),
              ),
            Container(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(top: BorderSide(color: AppColors.border)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  IconButton(
                    tooltip: 'Voice conversation',
                    onPressed: () => state.navigate('voice'),
                    icon: const Icon(
                      Icons.mic_none_rounded,
                      color: AppColors.secondaryText,
                    ),
                  ),
                  Expanded(
                    child: TextField(
                      controller: _message,
                      minLines: 1,
                      maxLines: 4,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      decoration: InputDecoration(
                        hintText: 'Ask anything privately...',
                        hintStyle: const TextStyle(
                          color: AppColors.secondaryText,
                          fontSize: 14,
                        ),
                        filled: true,
                        fillColor: AppColors.noteBackground,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: const BorderSide(color: AppColors.border),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: const BorderSide(color: AppColors.border),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: const BorderSide(
                            color: AppColors.burgundy,
                            width: 1.5,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    tooltip: 'Send message',
                    onPressed: state.chatLoading ? null : _send,
                    style: IconButton.styleFrom(
                      backgroundColor: AppColors.burgundy,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: AppColors.border,
                      fixedSize: const Size(42, 42),
                    ),
                    icon: const Icon(Icons.arrow_upward_rounded, size: 20),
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

  Future<void> _openAudio(String url) async {
    final launched = await launchUrl(
      Uri.parse(url),
      mode: LaunchMode.externalApplication,
    );
    if (!launched && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open audio link.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) => DemoPage(
    state: widget.state,
    kicker: 'Voice assistant',
    title: 'Speak in your language',
    description: 'Voice guidance and Addis AI speech synthesis.',
    children: [
      const SizedBox(height: 16),
      const Center(
        child: Text(
          '▂▅▇▃▆▂',
          style: TextStyle(
            fontSize: 64,
            color: AppColors.secondary,
            letterSpacing: 4,
          ),
        ),
      ),
      AppButton(
        label: 'Simulate voice input',
        onPressed: () => widget.state.ask('Find a safe place'),
      ),
      const SizedBox(height: 12),
      AppInput(
        controller: _ttsText,
        label: 'Text for voice synthesis (Amharic, Oromo, or Tigrinya)',
        hint: 'Enter text to generate spoken audio',
        maxLines: 2,
      ),
      if (widget.state.voiceError case final error?)
        AppNote(error, icon: Icons.error_outline),
      if (widget.state.voiceLoading) ...[
        const LinearProgressIndicator(),
        const SizedBox(height: 8),
      ],
      if (widget.state.voiceResult case final result?)
        AppButton(
          label: 'Play generated audio (${result.format})',
          icon: Icons.volume_up_outlined,
          variant: AppButtonVariant.light,
          onPressed: () => _openAudio(result.audioUrl),
        ),
      AppButton(
        label: widget.state.voiceLoading
            ? 'Generating voice…'
            : 'Generate voice audio',
        variant: AppButtonVariant.light,
        onPressed: widget.state.voiceLoading
            ? null
            : () => widget.state.synthesizeVoicePrompt(_ttsText.text),
      ),
      AppButton(
        label: 'Return to chat',
        variant: AppButtonVariant.light,
        onPressed: () => widget.state.navigate('chat'),
      ),
      const AppNote(
        'Voice synthesis sends text to Addis AI. No live microphone stream is opened.',
        icon: Icons.info_outline,
      ),
    ],
  );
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
