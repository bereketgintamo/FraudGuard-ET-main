import csv
import importlib.util
import io
import tempfile
import unittest
from datetime import datetime, timedelta, timezone
from pathlib import Path

import joblib
import numpy as np

from app.lightgbm_model import (
    CSV_METADATA_COLUMNS,
    FEATURE_SCHEMA_VERSION,
    FEATURE_NAMES,
    _candidate_paths,
    _parse_dataset,
    _split_by_duplicate_group,
    _write_json_atomic,
    activate_candidate,
    combine_risk_score,
    extract_features,
    LightGBMTrainingError,
    model_status,
    predict,
    rollback_model,
    train_candidate,
)


class _FakeBooster:
    def predict(self, features, pred_contrib=False):
        contributions = np.zeros(len(FEATURE_NAMES) + 1)
        contributions[0] = 0.5
        return np.asarray([contributions])


class _FakeClassifier:
    booster_ = _FakeBooster()
    n_features_in_ = len(FEATURE_NAMES)

    def predict_proba(self, features):
        return np.asarray([[0.2, 0.8]])


def _csv_bytes(extra_columns: tuple[str, ...] = ()) -> bytes:
    headers = (*CSV_METADATA_COLUMNS, *FEATURE_NAMES, *extra_columns)
    output = io.StringIO(newline="")
    writer = csv.writer(output)
    writer.writerow(headers)
    features = [0] * len(FEATURE_NAMES)
    features[FEATURE_NAMES.index("event_receipt")] = 1
    writer.writerow(
        [
            "pseudonymous-1",
            "duplicate-group-1",
            0,
            "2026-01-01T00:00:00Z",
            *features,
            *(["private text"] * len(extra_columns)),
        ]
    )
    return output.getvalue().encode("utf-8")


class LightGBMFeatureTests(unittest.TestCase):
    def test_feature_schema_is_fixed_and_does_not_encode_identifiers(self):
        features = extract_features(
            kind="sms",
            amount=None,
            message_length=50,
            message_has_url=True,
            rule_ids={"R10"},
        )
        self.assertEqual(len(features), len(FEATURE_NAMES))
        values = dict(zip(FEATURE_NAMES, features))
        self.assertEqual(values["event_sms"], 1.0)
        self.assertEqual(values["amount_present"], 0.0)
        self.assertEqual(values["suspicious_url_rule"], 1.0)
        social_features = extract_features(
            kind="sms",
            message_length=50,
            rule_ids={"R24"},
        )
        self.assertEqual(
            dict(zip(FEATURE_NAMES, social_features))["suspicious_message_rules"],
            1.0,
        )
        self.assertTrue(all(isinstance(value, float) for value in features))

    def test_unavailable_model_keeps_the_existing_score(self):
        with tempfile.TemporaryDirectory() as temporary:
            result = predict([0.0] * len(FEATURE_NAMES), Path(temporary))
        self.assertEqual(result, {"status": "unavailable", "reason": "no_active_model"})
        self.assertEqual(combine_risk_score(42, result), 42)

    def test_available_model_can_only_raise_the_existing_score(self):
        prediction = {
            "status": "available",
            "fraud_probability": 0.75,
            "prediction_threshold": 0.5,
            "elevated_risk": True,
        }
        self.assertEqual(combine_risk_score(20, prediction), 75)
        self.assertEqual(combine_risk_score(90, prediction), 90)
        below_threshold = {**prediction, "elevated_risk": False}
        self.assertEqual(combine_risk_score(20, below_threshold), 20)

    def test_corrupt_active_pointer_falls_back_to_unavailable(self):
        with tempfile.TemporaryDirectory() as temporary:
            Path(temporary, "active.json").write_text("{broken", encoding="utf-8")
            with self.assertLogs("app.lightgbm_model", level="ERROR"):
                result = predict([0.0] * len(FEATURE_NAMES), Path(temporary))
        self.assertEqual(
            result,
            {"status": "unavailable", "reason": "active_pointer_invalid"},
        )

    def test_active_model_returns_uncalibrated_score_and_safe_explanation(self):
        version = "c" * 32
        with tempfile.TemporaryDirectory() as temporary:
            directory = Path(temporary)
            model_path, metadata_path = _candidate_paths(directory, version)
            joblib.dump(_FakeClassifier(), model_path)
            _write_json_atomic(
                metadata_path,
                {
                    "version": version,
                    "schema_version": FEATURE_SCHEMA_VERSION,
                    "feature_names": list(FEATURE_NAMES),
                    "prediction_threshold": 0.5,
                    "eligible_for_activation": True,
                },
            )
            _write_json_atomic(directory / "active.json", {"version": version})
            result = predict([0.0] * len(FEATURE_NAMES), directory)

        self.assertEqual(result["status"], "available")
        self.assertEqual(result["fraud_probability"], 0.8)
        self.assertFalse(result["probability_calibrated"])
        self.assertEqual(result["contributing_signals"], ["Transaction amount"])


class LightGBMDatasetTests(unittest.TestCase):
    def test_dataset_rejects_unapproved_extra_columns(self):
        with self.assertRaisesRegex(ValueError, "Extra columns are rejected"):
            _parse_dataset(_csv_bytes(("raw_message",)))

    def test_dataset_rejects_features_outside_the_shared_schema(self):
        data = _csv_bytes().decode("utf-8")
        lines = data.splitlines()
        fields = lines[1].split(",")
        fields[4 + FEATURE_NAMES.index("event_receipt")] = "0"
        lines[1] = ",".join(fields)
        with self.assertRaisesRegex(ValueError, "violates the feature schema"):
            _parse_dataset("\n".join(lines).encode("utf-8"))

    def test_dataset_parses_only_the_shared_numeric_schema(self):
        rows = _parse_dataset(_csv_bytes())
        self.assertEqual(len(rows), 1)
        self.assertEqual(rows[0]["label"], 0)
        self.assertEqual(len(rows[0]["features"]), len(FEATURE_NAMES))
        self.assertNotIn("record_id", rows[0]["features"])

    def test_training_refuses_to_fit_without_sufficient_real_labels(self):
        if importlib.util.find_spec("lightgbm") is None:
            self.skipTest("LightGBM dependency is not installed.")
        with tempfile.TemporaryDirectory() as temporary:
            with self.assertRaisesRegex(LightGBMTrainingError, "(?i)at least 100"):
                train_candidate(_csv_bytes(), Path(temporary))
            self.assertEqual(list(Path(temporary).iterdir()), [])

    def test_duplicate_groups_never_cross_time_ordered_splits(self):
        start = datetime(2026, 1, 1, tzinfo=timezone.utc)
        rows = [
            {
                "duplicate_group": f"group-{index}",
                "created_at": start + timedelta(days=index),
                "label": index % 2,
                "features": [0.0] * len(FEATURE_NAMES),
            }
            for index in range(90)
        ]
        partitions = _split_by_duplicate_group(rows)
        group_sets = [
            {row["duplicate_group"] for row in partition} for partition in partitions
        ]
        self.assertFalse(group_sets[0] & group_sets[1])
        self.assertFalse(group_sets[0] & group_sets[2])
        self.assertFalse(group_sets[1] & group_sets[2])
        self.assertLessEqual(
            max(row["created_at"] for row in partitions[0]),
            min(row["created_at"] for row in partitions[1]),
        )
        self.assertLessEqual(
            max(row["created_at"] for row in partitions[1]),
            min(row["created_at"] for row in partitions[2]),
        )

    def test_candidate_activation_and_rollback_keep_prior_artifacts(self):
        with tempfile.TemporaryDirectory() as temporary:
            directory = Path(temporary)
            versions = ["a" * 32, "b" * 32]
            for version in versions:
                model_path, metadata_path = _candidate_paths(directory, version)
                joblib.dump(_FakeClassifier(), model_path)
                _write_json_atomic(
                    metadata_path,
                    {
                        "version": version,
                        "schema_version": FEATURE_SCHEMA_VERSION,
                        "feature_names": list(FEATURE_NAMES),
                        "prediction_threshold": 0.5,
                        "eligible_for_activation": True,
                        "test_metrics": {"recall": 0.9, "false_positive_rate": 0.05},
                    },
                )

            activate_candidate(versions[0], directory)
            activate_candidate(versions[1], directory)
            status = model_status(directory)
            self.assertEqual(status["active_model"]["version"], versions[1])
            self.assertEqual(status["previous_version"], versions[0])

            previous = rollback_model(directory)
            self.assertEqual(previous["version"], versions[0])
            self.assertEqual(model_status(directory)["active_model"]["version"], versions[0])

    def test_candidate_that_fails_gates_cannot_be_activated(self):
        version = "d" * 32
        with tempfile.TemporaryDirectory() as temporary:
            directory = Path(temporary)
            model_path, metadata_path = _candidate_paths(directory, version)
            joblib.dump(_FakeClassifier(), model_path)
            _write_json_atomic(
                metadata_path,
                {
                    "version": version,
                    "schema_version": FEATURE_SCHEMA_VERSION,
                    "feature_names": list(FEATURE_NAMES),
                    "prediction_threshold": 0.5,
                    "eligible_for_activation": False,
                    "test_metrics": {"recall": 0.1, "false_positive_rate": 0.5},
                },
            )
            with self.assertRaisesRegex(ValueError, "did not pass"):
                activate_candidate(version, directory)


if __name__ == "__main__":
    unittest.main()
