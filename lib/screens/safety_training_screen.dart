import 'package:flutter/material.dart';
import '../l10n.dart';

class SafetyTrainingScreen extends StatefulWidget {
  const SafetyTrainingScreen({super.key});

  @override
  State<SafetyTrainingScreen> createState() => _SafetyTrainingScreenState();
}

class _SafetyTrainingScreenState extends State<SafetyTrainingScreen> {
  static const _cases = <_TrainingCase>[
    _TrainingCase(
      titleKey: 'training_receipt_title',
      scenarioKey: 'training_receipt_scenario',
      explanationKey: 'training_receipt_explanation',
    ),
    _TrainingCase(
      titleKey: 'training_reused_title',
      scenarioKey: 'training_reused_scenario',
      explanationKey: 'training_reused_explanation',
    ),
    _TrainingCase(
      titleKey: 'training_sms_title',
      scenarioKey: 'training_sms_scenario',
      explanationKey: 'training_sms_explanation',
    ),
    _TrainingCase(
      titleKey: 'training_refund_title',
      scenarioKey: 'training_refund_scenario',
      explanationKey: 'training_refund_explanation',
    ),
  ];

  int _index = 0;
  int _score = 0;
  bool? _selectedPause;
  bool _answered = false;

  void _submitAnswer() {
    if (_selectedPause == null || _answered) return;
    setState(() {
      _answered = true;
      if (_selectedPause!) _score++;
    });
  }

  void _nextCase() {
    setState(() {
      _index++;
      _selectedPause = null;
      _answered = false;
    });
  }

  void _restart() {
    setState(() {
      _index = 0;
      _score = 0;
      _selectedPause = null;
      _answered = false;
    });
  }

  Widget _choiceCard({
    required String label,
    required bool pause,
  }) {
    final selected = _selectedPause == pause;
    return Card(
      color: selected ? Theme.of(context).colorScheme.primaryContainer : null,
      child: ListTile(
        leading: Icon(
          pause ? Icons.pause_circle_outline : Icons.check_circle_outline,
        ),
        title: Text(label),
        trailing: selected ? const Icon(Icons.check) : null,
        onTap: _answered ? null : () => setState(() => _selectedPause = pause),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (_index >= _cases.length) {
      return Scaffold(
        appBar: AppBar(title: Text(L.t('training_title'))),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.emoji_events_outlined, size: 64),
                const SizedBox(height: 16),
                Text(
                  L.t('training_complete'),
                  style: theme.textTheme.headlineSmall,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  '${L.t('training_score')}: $_score/${_cases.length}',
                  style: theme.textTheme.titleLarge,
                ),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: _restart,
                  child: Text(L.t('training_again')),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final current = _cases[_index];
    return Scaffold(
      appBar: AppBar(title: Text(L.t('training_title'))),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(L.t('training_duration'), style: theme.textTheme.bodyMedium),
          const SizedBox(height: 12),
          LinearProgressIndicator(value: (_index + 1) / _cases.length),
          const SizedBox(height: 8),
          Text('${L.t('training_case')} ${_index + 1}/${_cases.length}'),
          const SizedBox(height: 20),
          Text(
            L.t(current.titleKey),
            style: theme.textTheme.headlineSmall,
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Text(
                L.t(current.scenarioKey),
                style: theme.textTheme.bodyLarge,
              ),
            ),
          ),
          const SizedBox(height: 12),
          _choiceCard(label: L.t('training_accept'), pause: false),
          _choiceCard(label: L.t('training_pause_verify'), pause: true),
          const SizedBox(height: 12),
          if (_answered)
            Card(
              color: _selectedPause!
                  ? Colors.green.withValues(alpha: 0.12)
                  : theme.colorScheme.errorContainer,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(L.t(current.explanationKey)),
              ),
            ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: _answered
                ? _nextCase
                : _selectedPause == null
                    ? null
                    : _submitAnswer,
            child: Text(
              _answered ? L.t('training_next') : L.t('training_check_answer'),
            ),
          ),
        ],
      ),
    );
  }
}

class _TrainingCase {
  final String titleKey;
  final String scenarioKey;
  final String explanationKey;

  const _TrainingCase({
    required this.titleKey,
    required this.scenarioKey,
    required this.explanationKey,
  });
}
