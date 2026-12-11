import unittest

from app.fraud import (
    FraudScorer,
    RiskAssessment,
    assess_comprehensive,
    fraud_scorer,
    risk_level_and_action,
)
from app.rule_engine import Finding


class ComprehensiveFraudTests(unittest.TestCase):
    def test_combines_transaction_message_and_qr_signals(self):
        baseline = fraud_scorer.assess(
            amount=500,
            hour=14,
            account_age_days=400,
            transactions_24h=1,
            new_recipient=False,
            sim_changed=False,
        )
        result = assess_comprehensive(
            base_assessment=baseline,
            message="Urgent: share your OTP at http://192.0.2.10/login",
            sender="Bank Support",
            qr_data="http://192.0.2.10/pay",
            expected_destination="official.example",
        )

        assert result.score >= 60
        assert result.model_score == baseline.model_score
        assert {"R09", "R10", "R12", "R18", "R19", "R21"}.issubset(
            {rule["rule_id"] for rule in result.triggered_rules}
        )

    def test_requires_complete_transaction_model_inputs(self):
        with self.assertRaises(ValueError):
            assess_comprehensive(amount=100)

    def test_unified_assessment_combines_rules_and_lightgbm_with_explanations(self):
        baseline = RiskAssessment(
            score=42,
            model_score=78,
            level="medium",
            action="step_up",
            reasons=["AI Detection: unusual transaction pattern"],
        )
        result = assess_comprehensive(
            base_assessment=baseline,
            additional_findings=[
                Finding(
                    rule_id="R04",
                    name="Duplicate reference",
                    severity="high",
                    explanation="This transaction reference was already submitted.",
                )
            ],
            lightgbm_prediction={
                "status": "available",
                "elevated_risk": True,
                "fraud_probability": 0.9,
                "prediction_threshold": 0.7,
                "contributing_signals": ["Transaction amount", "New recipient"],
            },
            kind="sms",
        )

        self.assertEqual(result.rule_score, 30)
        self.assertEqual(result.score, 83)
        self.assertEqual(result.level, "high")
        self.assertEqual(result.lightgbm_score, 83)
        self.assertTrue(any("R04:" in reason for reason in result.reasons))
        self.assertTrue(any("Transaction amount, New recipient" in reason for reason in result.reasons))
        self.assertTrue(any("uncalibrated" in reason for reason in result.reasons))

    def test_unavailable_lightgbm_does_not_change_unified_score(self):
        baseline = RiskAssessment(
            score=46,
            model_score=40,
            level="medium",
            action="step_up",
            reasons=[],
        )
        result = assess_comprehensive(
            base_assessment=baseline,
            lightgbm_prediction={"status": "unavailable"},
            kind="receipt",
        )

        self.assertEqual(result.score, 46)
        self.assertIsNone(result.lightgbm_score)
        self.assertFalse(any("LightGBM" in reason for reason in result.reasons))

    def test_risk_levels_use_one_threshold_set_for_every_transaction_kind(self):
        for kind in ("receipt", "transfer", "sms"):
            self.assertEqual(risk_level_and_action(29, kind)[0], "low")
            self.assertEqual(risk_level_and_action(30, kind)[0], "medium")
            self.assertEqual(risk_level_and_action(60, kind)[0], "high")

    def test_feedback_model_waits_for_reviewed_examples_from_both_classes(self):
        scorer = FraudScorer()
        features = [
            [2.0 + index / 10, 0.1, 0.1, 0, 1, 0, 0, 0]
            for index in range(5)
        ] + [
            [10.0 + index / 10, 0.9, 0.8, 0, 1, 0, 0, 0]
            for index in range(5)
        ]
        labels = [0] * 5 + [1] * 5

        self.assertFalse(
            scorer.update_feedback_model(
                features[:9],
                labels[:9],
                version=(9, "first"),
            )
        )
        self.assertIsNone(scorer.feedback_probability(features[-1]))
        self.assertTrue(
            scorer.update_feedback_model(
                features,
                labels,
                version=(10, "ready"),
            )
        )
        self.assertLess(
            scorer.feedback_probability(features[0]),
            scorer.feedback_probability(features[-1]),
        )


if __name__ == "__main__":
    unittest.main()
