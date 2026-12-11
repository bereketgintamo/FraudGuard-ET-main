import 'dart:async';

import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, TargetPlatform;
import 'package:flutter/material.dart';

import '../l10n.dart';
import '../services/fraud_engine.dart';
import '../services/offline_intelligence_cache.dart';
import '../services/safety_localization.dart';
import '../services/safety_speech.dart';
import 'sms_monitor_screen.dart';
import '../widgets/safety_language_picker.dart';

class OfflineSafetyScreen extends StatefulWidget {
  const OfflineSafetyScreen({super.key});

  @override
  State<OfflineSafetyScreen> createState() => _OfflineSafetyScreenState();
}

class _OfflineSafetyScreenState extends State<OfflineSafetyScreen> {
  final _messageController = TextEditingController();
  ScamResult? _result;
  bool _cacheBusy = false;
  DateTime? _cacheFetchedAt;
  int _cachedIndicatorCount = 0;
  String? _cacheError;

  @override
  void initState() {
    super.initState();
    unawaited(_loadCacheStatus());
  }

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _loadCacheStatus() async {
    try {
      final fetchedAt = await OfflineIntelligenceCache.fetchedAt;
      final count = await OfflineIntelligenceCache.indicatorCount;
      if (mounted) {
        setState(() {
          _cacheFetchedAt = fetchedAt;
          _cachedIndicatorCount = count;
          _cacheError = null;
        });
      }
    } catch (error) {
      if (mounted) setState(() => _cacheError = error.toString());
    }
  }

  Future<void> _refreshCache() async {
    setState(() {
      _cacheBusy = true;
      _cacheError = null;
    });
    try {
      await OfflineIntelligenceCache.refresh();
      await _loadCacheStatus();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(L.t('offline_cache_updated'))),
        );
      }
    } catch (error) {
      if (mounted) {
        setState(() => _cacheError = error.toString());
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${L.t('offline_cache_update_failed')}: $error'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _cacheBusy = false);
    }
  }

  Future<void> _analyzeMessage() async {
    final message = _messageController.text.trim();
    if (message.isEmpty) return;
    final base = FraudEngine.checkMessage(message);
    setState(() => _result = base);
    try {
      final matches = await OfflineIntelligenceCache.matchMessage(message);
      if (!mounted ||
          matches.isEmpty ||
          _messageController.text.trim() != message) {
        return;
      }
      setState(() {
        _result = ScamResult(
          base.score < 70 ? 70 : base.score,
          ScamLabel.scam,
          [...base.reasons, SafetyLocalization.text('cached_indicator_match')],
        );
      });
    } catch (error) {
      if (mounted) {
        setState(() => _cacheError = error.toString());
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${L.t('offline_cache_read_failed')}: $error'),
          ),
        );
      }
    }
  }

  Color _resultColor(ScamLabel label) => switch (label) {
        ScamLabel.safe => Colors.green,
        ScamLabel.suspicious => Colors.orange,
        ScamLabel.scam => Colors.red,
      };

  String _resultLabel(ScamLabel label) => switch (label) {
        ScamLabel.safe => SafetyLocalization.text('safe'),
        ScamLabel.suspicious => SafetyLocalization.text('suspicious'),
        ScamLabel.scam => SafetyLocalization.text('scam'),
      };

  Future<void> _speakWarning() async {
    try {
      final spoken = await SafetySpeech.speak(
        SafetyLocalization.text('warning_voice'),
      );
      if (!spoken && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              SafetyLocalization.text('speech_output_unavailable'),
            ),
          ),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.toString())),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final canScanSms = defaultTargetPlatform == TargetPlatform.android;

    return Scaffold(
      appBar: AppBar(title: Text(L.t('offline_safety_mode'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SafetyLanguagePicker(
            onChanged: (value) => setState(
              () => SafetyLocalization.languageCode = value,
            ),
          ),
          const SizedBox(height: 12),
          Card(
            color: theme.colorScheme.tertiaryContainer,
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.offline_bolt_outlined),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(L.t('offline_notice')),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    L.t('offline_intelligence_title'),
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _cacheFetchedAt == null
                        ? L.t('offline_intelligence_empty')
                        : '${L.t('offline_intelligence_cached')}: '
                            '$_cachedIndicatorCount • '
                            '${_cacheFetchedAt!.toLocal()}',
                  ),
                  if (_cacheError != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      '${L.t('error_prefix')}: $_cacheError',
                      style: TextStyle(color: theme.colorScheme.error),
                    ),
                  ],
                  if (_cacheFetchedAt != null &&
                      DateTime.now().difference(_cacheFetchedAt!) >
                          const Duration(days: 7)) ...[
                    const SizedBox(height: 6),
                    Text(L.t('offline_intelligence_stale')),
                  ],
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _cacheBusy ? null : _refreshCache,
                    icon: _cacheBusy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.download_outlined),
                    label: Text(L.t('offline_intelligence_refresh')),
                  ),
                  Text(
                    L.t('offline_intelligence_privacy_note'),
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    L.t('check_message_locally'),
                    style: theme.textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  Text(L.t('offline_message_note')),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _messageController,
                    minLines: 3,
                    maxLines: 6,
                    decoration: InputDecoration(
                      labelText: L.t('paste_msg'),
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (_) {
                      if (_result != null) setState(() => _result = null);
                    },
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: _analyzeMessage,
                    icon: const Icon(Icons.shield_outlined),
                    label: Text(L.t('analyze_offline')),
                  ),
                  if (_result case final result?) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: _resultColor(result.label),
                        ),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${_resultLabel(result.label)} • ${SafetyLocalization.text('risk')} ${result.score}/100',
                            style: TextStyle(
                              color: _resultColor(result.label),
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          if (result.label != ScamLabel.safe)
                            Align(
                              alignment: Alignment.centerRight,
                              child: IconButton(
                                tooltip:
                                    SafetyLocalization.text('speak_warning'),
                                onPressed: _speakWarning,
                                icon: const Icon(Icons.volume_up_outlined),
                              ),
                            ),
                          const SizedBox(height: 8),
                          if (result.reasons.isEmpty)
                            Text(L.t('no_warning_signs'))
                          else
                            for (final reason in result.reasons)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 4),
                                child: Text(
                                  '• ${SafetyLocalization.reason(reason)}',
                                ),
                              ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      L.t('offline_low_score_note'),
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (canScanSms) ...[
            const SizedBox(height: 12),
            Card(
              child: ListTile(
                leading: const Icon(Icons.sms_outlined),
                title: Text(L.t('scan_recent_payment_sms')),
                subtitle: Text(L.t('offline_sms_note')),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const SmsMonitorScreen(),
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(L.t('stay_safe'), style: theme.textTheme.titleLarge),
                  const SizedBox(height: 12),
                  for (final tipKey in const [
                    'tip_keep_codes_private',
                    'tip_verify_in_official_app',
                    'tip_avoid_unexpected_links',
                    'tip_pause_if_pressured',
                  ])
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.check_circle_outline, size: 20),
                          const SizedBox(width: 10),
                          Expanded(child: Text(L.t(tipKey))),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            color: theme.colorScheme.errorContainer,
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.account_balance_outlined),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(L.t('offline_verification_note')),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
