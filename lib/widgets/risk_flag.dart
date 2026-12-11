import 'package:flutter/material.dart';
import '../l10n.dart';
import '../services/safety_localization.dart';

class RiskFlag extends StatelessWidget {
  final int score;
  final bool safetyLocalized;

  const RiskFlag({
    super.key,
    required this.score,
    this.safetyLocalized = false,
  });

  @override
  Widget build(BuildContext context) {
    final (label, color) = score < 30
        ? (
            safetyLocalized ? SafetyLocalization.text('low') : L.t('low'),
            Colors.green
          )
        : score < 60
            ? (
                safetyLocalized
                    ? SafetyLocalization.text('medium')
                    : L.t('medium'),
                Colors.orange
              )
            : (
                safetyLocalized ? SafetyLocalization.text('high') : L.t('high'),
                Colors.red
              );

    return Semantics(
      label: safetyLocalized
          ? '${SafetyLocalization.text('risk')}: $label, $score'
          : L
              .t('risk_semantics')
              .replaceAll('{label}', label)
              .replaceAll('{score}', '$score'),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(100),
          border: Border.all(color: color.withValues(alpha: 0.3), width: 1),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: color.withValues(alpha: 0.4),
                    blurRadius: 4,
                    spreadRadius: 1,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              label.toUpperCase(),
              style: TextStyle(
                color: color,
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
