import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_to_text.dart';
import '../l10n.dart';
import '../services/backend_api.dart';
import '../services/fraud_engine.dart';
import '../services/safety_localization.dart';
import '../services/safety_speech.dart';
import 'sms_monitor_screen.dart';
import '../widgets/result_card.dart';
import '../widgets/safety_language_picker.dart';

class ScamScreen extends StatefulWidget {
  const ScamScreen({super.key});
  @override
  State<ScamScreen> createState() => _ScamScreenState();
}

class _ScamScreenState extends State<ScamScreen> {
  final TextEditingController _controller = TextEditingController();
  final SpeechToText _stt = SpeechToText();

  ScamResult? res;
  String? aiResponse;
  bool _busy = false;
  bool _listening = false;
  bool _isChatMode = true;

  String _scamLabel(ScamLabel label) => switch (label) {
        ScamLabel.safe => SafetyLocalization.text('safe'),
        ScamLabel.suspicious => SafetyLocalization.text('suspicious'),
        ScamLabel.scam => SafetyLocalization.text('scam'),
      };

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _speak(String text) async {
    try {
      final spoken = await SafetySpeech.speak(text);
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

  void _clear() {
    setState(() {
      _controller.clear();
      res = null;
      aiResponse = null;
      _busy = false;
    });
  }

  Future<void> _analyzeOrChat() async {
    final text = _controller.text.trim();
    if (text.isEmpty) return;

    setState(() {
      _busy = true;
      aiResponse = null;
      res = null;
    });

    try {
      if (_isChatMode) {
        final response = await BackendApi.instance.aiChat(
          text,
          language: SafetyLocalization.languageCode,
        );
        if (mounted) {
          setState(() => aiResponse = response);
          if (!kIsWeb) await _speak(response);
        }
      } else {
        final out = FraudEngine.checkMessage(text);
        setState(() => res = out);
      }
    } on ApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.message),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 8),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(L.t('connection_error')),
              backgroundColor: Colors.red,
              duration: const Duration(seconds: 8)),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _listen() async {
    if (_listening) {
      setState(() => _listening = false);
      await _stt.stop();
      return;
    }
    try {
      final available = await _stt.initialize(
        onStatus: (status) {
          if ((status == 'done' || status == 'notListening') &&
              mounted &&
              _listening) {
            setState(() => _listening = false);
          }
        },
      );
      if (!available) {
        _showSpeechInputUnavailable();
        return;
      }
      final requested = SafetyLocalization.currentLanguage.speechLocale;
      final languagePrefix = requested.split('-').first.toLowerCase();
      final locales = await _stt.locales();
      LocaleName? locale;
      for (final item in locales) {
        final candidate = item.localeId.replaceAll('_', '-').toLowerCase();
        if (candidate == requested.toLowerCase() ||
            candidate.startsWith('$languagePrefix-')) {
          locale = item;
          break;
        }
      }
      if (locale == null) {
        _showSpeechInputUnavailable();
        return;
      }
      setState(() => _listening = true);
      await _stt.listen(
        listenOptions: SpeechListenOptions(localeId: locale.localeId),
        onResult: (value) {
          if (mounted) setState(() => _controller.text = value.recognizedWords);
        },
      );
    } catch (error) {
      if (mounted) {
        setState(() => _listening = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.toString())),
        );
      }
    }
  }

  void _showSpeechInputUnavailable() {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            SafetyLocalization.text('speech_input_unavailable'),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                _isChatMode
                    ? SafetyLocalization.text('ai_voice_assistant')
                    : SafetyLocalization.text('message_analyzer'),
                style: theme.textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
              Switch(
                activeThumbColor: theme.colorScheme.primary,
                value: _isChatMode,
                onChanged: (value) {
                  _clear();
                  setState(() => _isChatMode = value);
                },
              ),
            ],
          ),
          SafetyLanguagePicker(
            onChanged: (value) => setState(
              () => SafetyLocalization.languageCode = value,
            ),
          ),
          if (!kIsWeb &&
              Theme.of(context).platform == TargetPlatform.android) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const SmsMonitorScreen(),
                ),
              ),
              icon: const Icon(Icons.sms_outlined),
              label: Text(L.t('scan_payment_sms')),
            ),
          ],
          const SizedBox(height: 24),
          Stack(
            children: [
              TextField(
                controller: _controller,
                maxLines: _isChatMode ? 3 : 8,
                decoration: InputDecoration(
                  hintText: _isChatMode
                      ? SafetyLocalization.text('ask_fraud_safety')
                      : SafetyLocalization.text('paste_msg'),
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(20)),
                  filled: true,
                  fillColor: theme.colorScheme.surfaceContainerHighest
                      .withValues(alpha: 0.3),
                ),
              ),
              Positioned(
                right: 8,
                bottom: 8,
                child: Row(
                  children: [
                    if (!kIsWeb)
                      IconButton(
                        onPressed: _listen,
                        icon: Icon(_listening ? Icons.mic : Icons.mic_none,
                            color: _listening ? Colors.red : null),
                      ),
                    if (_controller.text.isNotEmpty)
                      IconButton(
                          onPressed: _clear,
                          icon: const Icon(Icons.close_rounded)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: _controller,
            builder: (context, value, child) {
              final bool hasText = value.text.trim().isNotEmpty;
              return FilledButton.icon(
                onPressed: (_busy || !hasText) ? null : _analyzeOrChat,
                icon: _busy
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white))
                    : Icon(_isChatMode
                        ? Icons.auto_awesome
                        : Icons.analytics_outlined),
                label: Text(_busy
                    ? SafetyLocalization.text('thinking')
                    : (_isChatMode
                            ? SafetyLocalization.text('ask_fraudguard_ai')
                            : SafetyLocalization.text('check'))
                        .toUpperCase()),
              );
            },
          ),
          const SizedBox(height: 32),
          if (aiResponse != null)
            Card(
              elevation: 0,
              color: theme.colorScheme.primaryContainer.withValues(alpha: 0.2),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                  side: BorderSide(
                      color: theme.colorScheme.primary.withValues(alpha: 0.1))),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.bolt, color: Colors.amber),
                        const SizedBox(width: 8),
                        Text(L.t('ai_response'),
                            style: theme.textTheme.labelLarge
                                ?.copyWith(fontWeight: FontWeight.bold)),
                        const Spacer(),
                        IconButton(
                            onPressed: () => _speak(aiResponse!),
                            icon: const Icon(Icons.volume_up, size: 20)),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(aiResponse!,
                        style: const TextStyle(fontSize: 16, height: 1.5)),
                  ],
                ),
              ),
            ),
          if (!_isChatMode && res != null) ...[
            ResultCard(
              title: _scamLabel(res!.label).toUpperCase(),
              color: res!.label == ScamLabel.safe
                  ? Colors.green
                  : (res!.label == ScamLabel.scam ? Colors.red : Colors.orange),
              score: res!.score,
              reasons: res!.reasons.isEmpty
                  ? [SafetyLocalization.text('reason_no_scam_phrases')]
                  : res!.reasons,
              footer: L.t('local_rules_engine'),
              safetyLocalized: true,
            ),
            if (res!.label != ScamLabel.safe)
              Align(
                alignment: Alignment.centerRight,
                child: IconButton(
                  tooltip: SafetyLocalization.text('speak_warning'),
                  onPressed: () => _speak(
                    SafetyLocalization.text('warning_voice'),
                  ),
                  icon: const Icon(Icons.volume_up_outlined),
                ),
              ),
          ],
          const SizedBox(height: 40),
        ],
      ),
    );
  }
}
