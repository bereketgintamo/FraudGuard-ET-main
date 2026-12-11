import 'package:flutter_tts/flutter_tts.dart';

import 'safety_localization.dart';

class SafetySpeech {
  SafetySpeech._();

  static final FlutterTts _tts = FlutterTts();

  static Future<bool> speak(String text) async {
    final languages = await _tts.getLanguages;
    if (languages is! List) return false;
    final installed = languages.whereType<String>().toList();
    final requested = SafetyLocalization.currentLanguage.speechLocale;
    final requestedBase = requested.split('-').first.toLowerCase();
    final supported = installed.firstWhere(
      (locale) =>
          locale.replaceAll('_', '-').toLowerCase() == requested.toLowerCase(),
      orElse: () => installed.firstWhere(
        (locale) =>
            locale.replaceAll('_', '-').split('-').first.toLowerCase() ==
            requestedBase,
        orElse: () => '',
      ),
    );
    if (supported.isEmpty) return false;
    await _tts.setLanguage(supported.replaceAll('_', '-'));
    await _tts.setSpeechRate(0.5);
    await _tts.speak(text);
    return true;
  }
}
