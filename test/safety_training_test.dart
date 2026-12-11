import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:eth_fraud_guard/l10n.dart';
import 'package:eth_fraud_guard/screens/safety_training_screen.dart';

void main() {
  testWidgets('safety practice explains clues and advances through cases',
      (tester) async {
    L.lang = 'en';
    await tester.pumpWidget(
      const MaterialApp(home: SafetyTrainingScreen()),
    );

    expect(find.text('Spot the edited receipt'), findsOneWidget);
    final pauseChoice =
        find.text('Pause and verify through the official bank channel');
    await tester.ensureVisible(pauseChoice);
    await tester.tap(pauseChoice);
    await tester.pumpAndSettle();
    final checkAnswer = find.text('Check answer');
    await tester.ensureVisible(checkAnswer);
    await tester.tap(checkAnswer);
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Visual differences are clues, not proof.'),
      findsOneWidget,
    );
    await tester.drag(find.byType(ListView), const Offset(0, -500));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next case'));
    await tester.pumpAndSettle();
    expect(find.text('Spot the reused reference'), findsOneWidget);
  });
}
