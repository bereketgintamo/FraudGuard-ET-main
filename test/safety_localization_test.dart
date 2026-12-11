import 'package:eth_fraud_guard/services/safety_localization.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('safety analysis supports the requested local languages', () {
    for (final code in ['am', 'om', 'ti', 'so']) {
      SafetyLocalization.languageCode = code;
      expect(SafetyLocalization.text('warning_voice'), isNotEmpty);
      expect(
        SafetyLocalization.reason(
          'Asks you to install remote-access or screen-sharing software',
        ),
        isNot(
          'Asks you to install remote-access or screen-sharing software',
        ),
      );
    }

    expect(
      SafetyLocalization.languages.map((language) => language.code),
      containsAll(['en', 'am', 'om', 'ti', 'so']),
    );
    SafetyLocalization.languageCode = 'am';
  });
}
