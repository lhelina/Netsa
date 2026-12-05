import 'package:flutter/material.dart';

import '../core/constants/app_colors.dart';
import '../services/app_state.dart';
import '../widgets/app_button.dart';
import '../widgets/app_card.dart';
import '../widgets/app_input.dart';
import '../widgets/app_note.dart';
import '../widgets/demo_page.dart';

const reportCategories = [
  'Physical violence',
  'Emotional abuse',
  'Sexual violence',
  'Digital abuse',
  'Other',
];

class IncidentReportScreen extends StatefulWidget {
  const IncidentReportScreen({required this.state, super.key});

  final AppState state;

  @override
  State<IncidentReportScreen> createState() => _IncidentReportScreenState();
}

class _IncidentReportScreenState extends State<IncidentReportScreen> {
  late final TextEditingController _draft;
  late String _category;

  @override
  void initState() {
    super.initState();
    _draft = TextEditingController(text: widget.state.draft);
    _category = widget.state.category;
  }

  @override
  void dispose() {
    _draft.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => DemoPage(
    state: widget.state,
    kicker: 'Confidential reporting',
    title: 'Tell your story, your way.',
    children: [
      DropdownButtonFormField<String>(
        initialValue: reportCategories.contains(_category)
            ? _category
            : reportCategories.first,
        decoration: const InputDecoration(labelText: 'Incident category'),
        items: [
          for (final category in reportCategories)
            DropdownMenuItem(value: category, child: Text(category)),
        ],
        onChanged: (value) => setState(() {
          _category = value ?? _category;
          widget.state.setReportDraft(_draft.text, _category);
        }),
      ),
      const SizedBox(height: 14),
      AppInput(
        controller: _draft,
        label: 'What happened?',
        hint: 'Fictional example only',
        maxLines: 6,
        onChanged: (value) => widget.state.setReportDraft(value, _category),
      ),
      AppButton(
        label: 'Review incident draft',
        onPressed: () {
          if (!widget.state.reviewReport(_draft.text, _category)) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Enter a draft to review.')),
            );
          }
        },
      ),
      const AppNote('Nothing is submitted automatically.'),
    ],
  );
}

class ReviewReportScreen extends StatelessWidget {
  const ReviewReportScreen({required this.state, super.key});

  final AppState state;

  @override
  Widget build(BuildContext context) => DemoPage(
    state: state,
    kicker: 'Review · Step 2',
    title: 'Your report, your choice.',
    children: [
      Chip(label: Text(state.category)),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: SelectableText(
            state.draft.isEmpty ? 'No draft yet.' : state.draft,
            style: const TextStyle(color: AppColors.text, height: 1.5),
          ),
        ),
      ),
      const AppNote(
        'AI structuring is represented by a category and original statement; no live model is connected.',
      ),
      AppButton(label: 'Save private demo record', onPressed: state.saveReport),
      AppButton(
        label: 'Request support referral',
        variant: AppButtonVariant.light,
        onPressed: () => state.navigate('referral'),
      ),
      AppButton(
        label: 'Edit report',
        variant: AppButtonVariant.light,
        onPressed: () => state.navigate('report'),
      ),
    ],
  );
}

class EvidenceVaultScreen extends StatefulWidget {
  const EvidenceVaultScreen({required this.state, super.key});

  final AppState state;

  @override
  State<EvidenceVaultScreen> createState() => _EvidenceVaultScreenState();
}

class _EvidenceVaultScreenState extends State<EvidenceVaultScreen> {
  final _evidence = TextEditingController();

  @override
  void dispose() {
    _evidence.dispose();
    super.dispose();
  }

  Future<void> _deleteRecord(int index) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this fictional record?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true) widget.state.removeRecord(index);
  }

  @override
  Widget build(BuildContext context) => DemoPage(
    state: widget.state,
    kicker: 'Evidence vault',
    title: 'Your private records',
    children: [
      for (var index = 0; index < widget.state.records.length; index++)
        AppCard(
          icon: Icons.lock_outline_rounded,
          title: widget.state.records[index].title,
          subtitle: '${widget.state.records[index].text} · Tap to delete',
          onTap: () => _deleteRecord(index),
        ),
      AppInput(
        controller: _evidence,
        label: 'Fictional evidence label',
        hint: 'Sample screenshot 01',
      ),
      AppButton(
        label: 'Add demo evidence',
        onPressed: () {
          widget.state.addEvidence(_evidence.text);
          _evidence.clear();
        },
      ),
      AppButton(
        label: 'Create incident report',
        variant: AppButtonVariant.light,
        onPressed: () => widget.state.navigate('report'),
      ),
      const AppNote(
        'Session memory only; not encrypted storage. No real evidence.',
      ),
    ],
  );
}
