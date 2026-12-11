import csv
import io
import json
import logging
import math
import os
import pickle
import re
import threading
import uuid
from collections import Counter, defaultdict
from datetime import datetime, timezone
from pathlib import Path
from typing import Any

import joblib
import numpy as np
from sklearn.metrics import (
    accuracy_score,
    confusion_matrix,
    f1_score,
    precision_score,
    recall_score,
    roc_auc_score,
)

logger = logging.getLogger(__name__)

FEATURE_SCHEMA_VERSION = "1"
FEATURE_NAMES = (
    "amount_log1p",
    "amount_present",
    "hour",
    "hour_present",
    "account_age_log1p",
    "account_age_present",
    "event_receipt",
    "event_transfer",
    "event_sms",
    "provider_verified",
    "provider_not_verified",
    "provider_unavailable",
    "provider_status_known",
    "recipient_matched",
    "recipient_mismatch",
    "recipient_status_known",
    "reference_present",
    "receipt_evidence_present",
    "receipt_fields_complete",
    "duplicate_reference",
    "duplicate_receipt",
    "transactions_24h_log1p",
    "new_recipient",
    "sim_changed",
    "message_length_log1p",
    "message_present",
    "message_has_url",
    "suspicious_message_rules",
    "suspicious_url_rule",
    "qr_present",
    "qr_destination_suspicious",
)

FEATURE_DESCRIPTIONS = {
    "amount_log1p": "Transaction amount",
    "amount_present": "Amount was provided",
    "hour": "Transaction hour",
    "hour_present": "Transaction time was provided",
    "account_age_log1p": "Account age",
    "account_age_present": "Account age was provided",
    "event_receipt": "Receipt verification",
    "event_transfer": "Transfer assessment",
    "event_sms": "Message analysis",
    "provider_verified": "Provider confirmed the payment",
    "provider_not_verified": "Provider did not confirm the payment",
    "provider_unavailable": "Provider result was unavailable",
    "provider_status_known": "Provider returned a status",
    "recipient_matched": "Recipient matched",
    "recipient_mismatch": "Recipient did not match",
    "recipient_status_known": "Recipient result was available",
    "reference_present": "Transaction reference was provided",
    "receipt_evidence_present": "Receipt evidence was attached",
    "receipt_fields_complete": "Required receipt fields were present",
    "duplicate_reference": "Reference was previously submitted",
    "duplicate_receipt": "Receipt evidence was previously submitted",
    "transactions_24h_log1p": "Recent transaction count",
    "new_recipient": "Recipient was marked as new",
    "sim_changed": "Recent SIM change was reported",
    "message_length_log1p": "Message length",
    "message_present": "A message was analyzed",
    "message_has_url": "Message contained a URL",
    "suspicious_message_rules": "Suspicious message rules matched",
    "suspicious_url_rule": "Suspicious URL rule matched",
    "qr_present": "QR data was present",
    "qr_destination_suspicious": "QR destination rule matched",
}
BOOLEAN_FEATURES = {
    "amount_present",
    "hour_present",
    "account_age_present",
    "event_receipt",
    "event_transfer",
    "event_sms",
    "provider_verified",
    "provider_not_verified",
    "provider_unavailable",
    "provider_status_known",
    "recipient_matched",
    "recipient_mismatch",
    "recipient_status_known",
    "reference_present",
    "receipt_evidence_present",
    "receipt_fields_complete",
    "duplicate_reference",
    "duplicate_receipt",
    "new_recipient",
    "sim_changed",
    "message_present",
    "message_has_url",
    "suspicious_message_rules",
    "suspicious_url_rule",
    "qr_present",
    "qr_destination_suspicious",
}

CSV_METADATA_COLUMNS = ("record_id", "duplicate_group", "label", "created_at")
MAX_DATASET_BYTES = 5 * 1024 * 1024
MAX_DATASET_ROWS = 20_000
MIN_SAMPLES_PER_CLASS = 100
MIN_VALIDATION_PER_CLASS = 20
MIN_TEST_PER_CLASS = 30
MIN_RECALL = 0.80
MAX_FALSE_POSITIVE_RATE = 0.10
VERSION_PATTERN = re.compile(r"^[a-f0-9]{32}$")


class LightGBMTrainingError(ValueError):
    def __init__(self, code: str, message: str):
        super().__init__(message)
        self.code = code


def model_directory() -> Path:
    configured = os.getenv("FRAUD_MODEL_DIR")
    if configured:
        return Path(configured)
    return Path(__file__).resolve().parents[1] / "var" / "fraud_models"


def extract_features(
    *,
    kind: str,
    amount: float | None = None,
    hour: int | None = None,
    account_age_days: int | None = None,
    provider_status: str | None = None,
    recipient_status: str | None = None,
    reference_present: bool = False,
    receipt_evidence_present: bool = False,
    receipt_fields_complete: bool = False,
    duplicate_reference: bool = False,
    duplicate_receipt: bool = False,
    transactions_24h: int = 0,
    new_recipient: bool = False,
    sim_changed: bool = False,
    message_length: int = 0,
    message_has_url: bool = False,
    rule_ids: set[str] | frozenset[str] = frozenset(),
    qr_present: bool = False,
) -> list[float]:
    if kind not in {"receipt", "transfer", "sms"}:
        raise ValueError("Unsupported LightGBM event kind.")

    unavailable_statuses = {
        "unable_to_verify",
        "connection_error",
        "pending",
        "unavailable",
    }
    known_provider_status = provider_status in {
        "verified",
        "not_verified",
        *unavailable_statuses,
    }
    known_recipient_status = recipient_status in {"matched", "mismatch"}
    suspicious_message_ids = {"R09", "R11", "R12", "R24"}
    values = {
        "amount_log1p": math.log1p(max(float(amount or 0), 0)),
        "amount_present": float(amount is not None),
        "hour": float(hour or 0),
        "hour_present": float(hour is not None),
        "account_age_log1p": math.log1p(max(int(account_age_days or 0), 0)),
        "account_age_present": float(account_age_days is not None),
        "event_receipt": float(kind == "receipt"),
        "event_transfer": float(kind == "transfer"),
        "event_sms": float(kind == "sms"),
        "provider_verified": float(provider_status == "verified"),
        "provider_not_verified": float(provider_status == "not_verified"),
        "provider_unavailable": float(provider_status in unavailable_statuses),
        "provider_status_known": float(known_provider_status),
        "recipient_matched": float(recipient_status == "matched"),
        "recipient_mismatch": float(recipient_status == "mismatch"),
        "recipient_status_known": float(known_recipient_status),
        "reference_present": float(reference_present),
        "receipt_evidence_present": float(receipt_evidence_present),
        "receipt_fields_complete": float(receipt_fields_complete),
        "duplicate_reference": float(duplicate_reference),
        "duplicate_receipt": float(duplicate_receipt),
        "transactions_24h_log1p": math.log1p(max(int(transactions_24h), 0)),
        "new_recipient": float(new_recipient),
        "sim_changed": float(sim_changed),
        "message_length_log1p": math.log1p(max(int(message_length), 0)),
        "message_present": float(kind == "sms"),
        "message_has_url": float(message_has_url),
        "suspicious_message_rules": float(bool(suspicious_message_ids.intersection(rule_ids))),
        "suspicious_url_rule": float("R10" in rule_ids),
        "qr_present": float(qr_present),
        "qr_destination_suspicious": float(
            bool({"R18", "R19", "R21"}.intersection(rule_ids))
        ),
    }
    return [values[name] for name in FEATURE_NAMES]


def _read_json(path: Path) -> dict[str, Any] | None:
    try:
        value = json.loads(path.read_text(encoding="utf-8"))
    except FileNotFoundError:
        return None
    if not isinstance(value, dict):
        raise ValueError(f"Invalid LightGBM metadata file: {path.name}")
    return value


def _write_json_atomic(path: Path, value: dict[str, Any]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    temporary = path.with_name(f".{path.name}.{uuid.uuid4().hex}.tmp")
    temporary.write_text(
        json.dumps(value, separators=(",", ":"), sort_keys=True),
        encoding="utf-8",
    )
    os.replace(temporary, path)


def _candidate_paths(directory: Path, version: str) -> tuple[Path, Path]:
    if not VERSION_PATTERN.fullmatch(version):
        raise ValueError("Invalid model version.")
    return (
        directory / f"candidate-{version}.joblib",
        directory / f"candidate-{version}.json",
    )


def _validate_candidate(
    model_path: Path,
    metadata: dict[str, Any] | None,
) -> Any:
    if not model_path.is_file() or metadata is None:
        raise FileNotFoundError("Candidate model was not found.")
    if (
        metadata.get("schema_version") != FEATURE_SCHEMA_VERSION
        or metadata.get("feature_names") != list(FEATURE_NAMES)
    ):
        raise ValueError("Candidate model uses an unsupported feature schema.")
    threshold = metadata.get("prediction_threshold")
    metrics = metadata.get("test_metrics")
    if (
        metadata.get("eligible_for_activation") is not True
        or not isinstance(threshold, (int, float))
        or not 0 <= float(threshold) <= 1
        or not isinstance(metrics, dict)
        or metrics.get("recall", 0) < MIN_RECALL
        or metrics.get("false_positive_rate", 1) > MAX_FALSE_POSITIVE_RATE
    ):
        raise ValueError("Candidate model did not pass the activation performance gates.")
    try:
        model = joblib.load(model_path)
    except (
        ImportError,
        OSError,
        EOFError,
        ValueError,
        KeyError,
        pickle.UnpicklingError,
    ) as exc:
        raise ValueError("Candidate model artifact could not be loaded.") from exc
    if (
        getattr(model, "n_features_in_", None) != len(FEATURE_NAMES)
        or not callable(getattr(model, "predict_proba", None))
        or not hasattr(model, "booster_")
    ):
        raise ValueError("Candidate model artifact does not match the feature schema.")
    return model


def _parse_dataset(data: bytes) -> list[dict[str, Any]]:
    if not data:
        raise LightGBMTrainingError("empty_dataset", "The CSV file is empty.")
    if len(data) > MAX_DATASET_BYTES:
        raise LightGBMTrainingError("dataset_too_large", "CSV files must be 5 MB or less.")
    try:
        text = data.decode("utf-8-sig")
    except UnicodeDecodeError as exc:
        raise LightGBMTrainingError("invalid_encoding", "The CSV must use UTF-8 encoding.") from exc

    reader = csv.DictReader(io.StringIO(text, newline=""))
    expected_columns = (*CSV_METADATA_COLUMNS, *FEATURE_NAMES)
    if (
        reader.fieldnames is None
        or len(reader.fieldnames) != len(set(reader.fieldnames))
        or set(reader.fieldnames) != set(expected_columns)
    ):
        raise LightGBMTrainingError(
            "invalid_columns",
            "CSV headers must contain exactly record_id, duplicate_group, label, created_at, "
            "and the documented LightGBM feature columns. Extra columns are rejected.",
        )

    rows: list[dict[str, Any]] = []
    seen_ids: set[str] = set()
    for row_number, raw in enumerate(reader, start=2):
        if row_number > MAX_DATASET_ROWS + 1:
            raise LightGBMTrainingError(
                "too_many_rows", f"CSV files may contain at most {MAX_DATASET_ROWS} rows."
            )
        if None in raw or any(value is None for value in raw.values()):
            raise LightGBMTrainingError(
                "malformed_row", f"CSV row {row_number} has missing fields."
            )
        record_id = raw["record_id"].strip()
        group_id = raw["duplicate_group"].strip()
        if not record_id or len(record_id) > 128 or record_id in seen_ids:
            raise LightGBMTrainingError(
                "invalid_record_id",
                f"CSV row {row_number} must have a unique, non-empty pseudonymous record_id.",
            )
        if not group_id or len(group_id) > 128:
            raise LightGBMTrainingError(
                "invalid_duplicate_group",
                f"CSV row {row_number} must have a non-empty duplicate_group identifier.",
            )
        seen_ids.add(record_id)
        try:
            label = int(raw["label"])
            created_at = datetime.fromisoformat(raw["created_at"].strip().replace("Z", "+00:00"))
            if label not in {0, 1}:
                raise ValueError
            if created_at.tzinfo is None:
                created_at = created_at.replace(tzinfo=timezone.utc)
            features = [float(raw[name]) for name in FEATURE_NAMES]
        except (TypeError, ValueError, OverflowError) as exc:
            raise LightGBMTrainingError(
                "invalid_value",
                f"CSV row {row_number} has an invalid label, timestamp, or feature.",
            ) from exc
        if not all(math.isfinite(value) for value in features):
            raise LightGBMTrainingError(
                "non_finite_feature", f"CSV row {row_number} contains a non-finite feature."
            )
        feature_map = dict(zip(FEATURE_NAMES, features))
        invalid_boolean = any(
            feature_map[name] not in {0.0, 1.0} for name in BOOLEAN_FEATURES
        )
        invalid_event = sum(
            feature_map[name] for name in ("event_receipt", "event_transfer", "event_sms")
        ) != 1
        invalid_hour = (
            feature_map["hour"] < 0
            or feature_map["hour"] > 23
            or (
                feature_map["hour_present"] == 1
                and not feature_map["hour"].is_integer()
            )
        )
        invalid_status = (
            feature_map["provider_verified"]
            + feature_map["provider_not_verified"]
            + feature_map["provider_unavailable"]
            > 1
            or feature_map["recipient_matched"] + feature_map["recipient_mismatch"] > 1
            or feature_map["provider_status_known"]
            != feature_map["provider_verified"]
            + feature_map["provider_not_verified"]
            + feature_map["provider_unavailable"]
            or feature_map["recipient_status_known"]
            != feature_map["recipient_matched"] + feature_map["recipient_mismatch"]
        )
        invalid_magnitude = any(
            feature_map[name] < 0
            for name in (
                "amount_log1p",
                "account_age_log1p",
                "transactions_24h_log1p",
                "message_length_log1p",
            )
        )
        invalid_presence = (
            feature_map["message_present"] != feature_map["event_sms"]
            or (
                feature_map["amount_present"] == 0
                and feature_map["amount_log1p"] != 0
            )
            or (
                feature_map["hour_present"] == 0
                and feature_map["hour"] != 0
            )
            or (
                feature_map["account_age_present"] == 0
                and feature_map["account_age_log1p"] != 0
            )
        )
        if (
            invalid_boolean
            or invalid_event
            or invalid_hour
            or invalid_status
            or invalid_magnitude
            or invalid_presence
        ):
            raise LightGBMTrainingError(
                "invalid_feature_value", f"CSV row {row_number} violates the feature schema."
            )
        rows.append(
            {
                "record_id": record_id,
                "duplicate_group": group_id,
                "label": label,
                "created_at": created_at.astimezone(timezone.utc),
                "features": features,
            }
        )

    if not rows:
        raise LightGBMTrainingError("empty_dataset", "The CSV contains no training rows.")
    return rows


def _split_by_duplicate_group(
    rows: list[dict[str, Any]],
) -> tuple[list[dict[str, Any]], list[dict[str, Any]], list[dict[str, Any]]]:
    groups: dict[str, list[dict[str, Any]]] = defaultdict(list)
    for row in rows:
        groups[row["duplicate_group"]].append(row)
    if any(len({row["label"] for row in grouped_rows}) > 1 for grouped_rows in groups.values()):
        raise LightGBMTrainingError(
            "conflicting_duplicate_labels",
            "Rows in the same duplicate_group must have the same reviewed label.",
        )
    ordered_groups = sorted(
        groups.items(),
        key=lambda item: (
            max(row["created_at"] for row in item[1]),
            item[0],
        ),
    )
    group_count = len(ordered_groups)
    if group_count < 60:
        raise LightGBMTrainingError(
            "insufficient_groups",
            "At least 60 distinct duplicate_group values are required for leakage-aware splits.",
        )

    train_end = max(1, int(group_count * 0.70))
    validation_end = max(train_end + 1, int(group_count * 0.85))
    if validation_end >= group_count:
        validation_end = group_count - 1
    partitions = (
        ordered_groups[:train_end],
        ordered_groups[train_end:validation_end],
        ordered_groups[validation_end:],
    )
    return (
        [row for _, group_rows in partitions[0] for row in group_rows],
        [row for _, group_rows in partitions[1] for row in group_rows],
        [row for _, group_rows in partitions[2] for row in group_rows],
    )


def _binary_metrics(
    labels: np.ndarray,
    probabilities: np.ndarray,
    threshold: float,
) -> dict[str, float | int]:
    predictions = (probabilities >= threshold).astype(int)
    tn, fp, fn, tp = (
        int(value)
        for value in confusion_matrix(labels, predictions, labels=[0, 1]).ravel()
    )
    return {
        "accuracy": float(accuracy_score(labels, predictions)),
        "precision": float(precision_score(labels, predictions, zero_division=0)),
        "recall": float(recall_score(labels, predictions, zero_division=0)),
        "f1": float(f1_score(labels, predictions, zero_division=0)),
        "false_positive_rate": fp / (fp + tn) if fp + tn else 0.0,
        "roc_auc": float(roc_auc_score(labels, probabilities)),
        "true_positives": tp,
        "false_positives": fp,
        "true_negatives": tn,
        "false_negatives": fn,
        "sample_count": int(len(labels)),
    }


def train_candidate(data: bytes, directory: Path | None = None) -> dict[str, Any]:
    try:
        from lightgbm import LGBMClassifier
    except ImportError as exc:
        raise LightGBMTrainingError(
            "dependency_unavailable",
            "LightGBM is not installed. Install backend requirements before training.",
        ) from exc

    rows = _parse_dataset(data)
    counts = Counter(row["label"] for row in rows)
    if min(counts.get(0, 0), counts.get(1, 0)) < MIN_SAMPLES_PER_CLASS:
        raise LightGBMTrainingError(
            "insufficient_labels",
            f"At least {MIN_SAMPLES_PER_CLASS} reviewed examples of each class are required.",
        )

    training, validation, testing = _split_by_duplicate_group(rows)
    for name, partition, minimum in (
        ("validation", validation, MIN_VALIDATION_PER_CLASS),
        ("test", testing, MIN_TEST_PER_CLASS),
    ):
        partition_counts = Counter(row["label"] for row in partition)
        if min(partition_counts.get(0, 0), partition_counts.get(1, 0)) < minimum:
            raise LightGBMTrainingError(
                f"insufficient_{name}_labels",
                f"The time-ordered {name} split needs at least {minimum} examples of each class.",
            )

    X_train = np.asarray([row["features"] for row in training], dtype=float)
    y_train = np.asarray([row["label"] for row in training], dtype=int)
    X_validation = np.asarray([row["features"] for row in validation], dtype=float)
    y_validation = np.asarray([row["label"] for row in validation], dtype=int)
    X_test = np.asarray([row["features"] for row in testing], dtype=float)
    y_test = np.asarray([row["label"] for row in testing], dtype=int)

    model = LGBMClassifier(
        n_estimators=100,
        learning_rate=0.05,
        num_leaves=15,
        max_depth=5,
        subsample=0.8,
        subsample_freq=1,
        colsample_bytree=0.8,
        reg_lambda=1.0,
        class_weight="balanced",
        random_state=2026,
        n_jobs=1,
        verbosity=-1,
    )
    model.fit(X_train, y_train, feature_name=list(FEATURE_NAMES))
    validation_probabilities = model.predict_proba(X_validation)[:, 1]

    threshold_candidates = np.linspace(0.1, 0.9, 33)
    selected_threshold = max(
        (
            (
                float(
                    f1_score(
                        y_validation,
                        validation_probabilities >= threshold,
                        zero_division=0,
                    )
                ),
                -float(
                    _binary_metrics(
                        y_validation,
                        validation_probabilities,
                        float(threshold),
                    )["false_positive_rate"]
                ),
                float(threshold),
            )
            for threshold in threshold_candidates
        ),
        key=lambda item: (item[0], item[1], item[2]),
    )[2]
    test_probabilities = model.predict_proba(X_test)[:, 1]
    test_metrics = _binary_metrics(y_test, test_probabilities, selected_threshold)
    validation_metrics = _binary_metrics(
        y_validation, validation_probabilities, selected_threshold
    )
    eligible = (
        test_metrics["recall"] >= MIN_RECALL
        and test_metrics["false_positive_rate"] <= MAX_FALSE_POSITIVE_RATE
    )
    version = uuid.uuid4().hex
    created_at = datetime.now(timezone.utc).isoformat()
    metadata: dict[str, Any] = {
        "version": version,
        "created_at": created_at,
        "schema_version": FEATURE_SCHEMA_VERSION,
        "feature_names": list(FEATURE_NAMES),
        "dataset_sample_count": len(rows),
        "class_counts": {"legitimate": counts[0], "fraud": counts[1]},
        "split_counts": {
            "train": len(training),
            "validation": len(validation),
            "test": len(testing),
        },
        "validation_metrics": validation_metrics,
        "test_metrics": test_metrics,
        "prediction_threshold": float(selected_threshold),
        "minimum_recall_gate": MIN_RECALL,
        "maximum_false_positive_rate_gate": MAX_FALSE_POSITIVE_RATE,
        "eligible_for_activation": bool(eligible),
        "probability_calibrated": False,
    }

    target_directory = directory or model_directory()
    model_path, metadata_path = _candidate_paths(target_directory, version)
    target_directory.mkdir(parents=True, exist_ok=True)
    temporary_model = model_path.with_name(f".{model_path.name}.{uuid.uuid4().hex}.tmp")
    joblib.dump(model, temporary_model)
    os.replace(temporary_model, model_path)
    _write_json_atomic(metadata_path, metadata)
    return metadata


def model_status(directory: Path | None = None) -> dict[str, Any]:
    target_directory = directory or model_directory()
    active = _read_json(target_directory / "active.json")
    previous = _read_json(target_directory / "previous.json")
    candidates: list[dict[str, Any]] = []
    for metadata_path in sorted(target_directory.glob("candidate-*.json")):
        metadata = _read_json(metadata_path)
        if metadata is not None:
            version = metadata.get("version")
            model_path = (
                _candidate_paths(target_directory, version)[0]
                if isinstance(version, str) and VERSION_PATTERN.fullmatch(version)
                else None
            )
            metadata["artifact_available"] = bool(model_path and model_path.is_file())
            candidates.append(metadata)
    active_version = active.get("version") if active else None
    active_metadata = None
    if isinstance(active_version, str) and VERSION_PATTERN.fullmatch(active_version):
        active_model_path, active_metadata_path = _candidate_paths(
            target_directory, active_version
        )
        if active_model_path.is_file():
            active_metadata = _read_json(active_metadata_path)
    return {
        "status": "available" if active_metadata else "unavailable",
        "active_model": active_metadata,
        "previous_version": previous.get("version") if previous else None,
        "candidates": candidates,
        "feature_schema_version": FEATURE_SCHEMA_VERSION,
        "feature_names": list(FEATURE_NAMES),
        "probability_calibrated": False,
    }


def activate_candidate(version: str, directory: Path | None = None) -> dict[str, Any]:
    target_directory = directory or model_directory()
    model_path, metadata_path = _candidate_paths(target_directory, version)
    metadata = _read_json(metadata_path)
    _validate_candidate(model_path, metadata)
    current = _read_json(target_directory / "active.json")
    if current and current.get("version") != version:
        _write_json_atomic(target_directory / "previous.json", current)
    _write_json_atomic(target_directory / "active.json", {"version": version})
    _clear_model_cache(target_directory)
    return metadata


def rollback_model(directory: Path | None = None) -> dict[str, Any]:
    target_directory = directory or model_directory()
    previous = _read_json(target_directory / "previous.json")
    if not previous or not isinstance(previous.get("version"), str):
        raise FileNotFoundError("No previous model is available for rollback.")
    version = previous["version"]
    model_path, metadata_path = _candidate_paths(target_directory, version)
    metadata = _read_json(metadata_path)
    _validate_candidate(model_path, metadata)
    current = _read_json(target_directory / "active.json")
    _write_json_atomic(target_directory / "active.json", previous)
    if current:
        _write_json_atomic(target_directory / "previous.json", current)
    _clear_model_cache(target_directory)
    return metadata


_CACHE_LOCK = threading.RLock()
_MODEL_CACHE: dict[str, tuple[str, Any, dict[str, Any]]] = {}


def _clear_model_cache(directory: Path) -> None:
    with _CACHE_LOCK:
        _MODEL_CACHE.pop(str(directory.resolve()), None)


def predict(features: list[float], directory: Path | None = None) -> dict[str, Any]:
    target_directory = directory or model_directory()
    try:
        active = _read_json(target_directory / "active.json")
    except (OSError, ValueError):
        logger.exception("Could not read the active LightGBM model pointer.")
        return {"status": "unavailable", "reason": "active_pointer_invalid"}
    version = active.get("version") if active else None
    if not isinstance(version, str) or not VERSION_PATTERN.fullmatch(version):
        return {"status": "unavailable", "reason": "no_active_model"}
    model_path, metadata_path = _candidate_paths(target_directory, version)
    try:
        metadata = _read_json(metadata_path)
    except (OSError, ValueError):
        logger.exception("Could not read metadata for active LightGBM model %s.", version)
        return {"status": "unavailable", "reason": "model_metadata_invalid"}
    if metadata is None or not model_path.is_file():
        logger.error("Active LightGBM model %s has missing metadata or artifact.", version)
        return {"status": "unavailable", "reason": "active_artifact_missing"}
    if (
        metadata.get("schema_version") != FEATURE_SCHEMA_VERSION
        or metadata.get("feature_names") != list(FEATURE_NAMES)
        or not isinstance(metadata.get("prediction_threshold"), (int, float))
        or not 0 <= float(metadata["prediction_threshold"]) <= 1
    ):
        logger.error("Active LightGBM model %s has an incompatible feature schema.", version)
        return {"status": "unavailable", "reason": "incompatible_feature_schema"}

    cache_key = str(target_directory.resolve())
    with _CACHE_LOCK:
        cached = _MODEL_CACHE.get(cache_key)
        if cached is None or cached[0] != version:
            try:
                model = joblib.load(model_path)
            except (
                ImportError,
                OSError,
                EOFError,
                ValueError,
                KeyError,
                pickle.UnpicklingError,
                AttributeError,
            ):
                logger.exception("Could not load active LightGBM model %s.", version)
                return {"status": "unavailable", "reason": "model_load_failed"}
            cached = (version, model, metadata)
            _MODEL_CACHE[cache_key] = cached

    vector = np.asarray([features], dtype=float)
    if vector.shape != (1, len(FEATURE_NAMES)) or not np.isfinite(vector).all():
        raise ValueError("LightGBM prediction features do not match the feature schema.")
    model = cached[1]
    try:
        from lightgbm.basic import LightGBMError
    except ImportError:
        logger.exception("LightGBM is unavailable for active model %s.", version)
        return {"status": "unavailable", "reason": "dependency_unavailable"}
    try:
        probability = float(model.predict_proba(vector)[0, 1])
        contributions = model.booster_.predict(vector, pred_contrib=True)[0][:-1]
    except (
        AttributeError,
        IndexError,
        TypeError,
        ValueError,
        RuntimeError,
        LightGBMError,
    ):
        logger.exception("Active LightGBM model %s failed during prediction.", version)
        return {"status": "unavailable", "reason": "prediction_failed"}
    if not math.isfinite(probability) or not 0 <= probability <= 1:
        logger.error("Active LightGBM model %s returned an invalid score.", version)
        return {"status": "unavailable", "reason": "invalid_prediction"}

    leading_features = sorted(
        (
            (float(contribution), name)
            for name, contribution in zip(FEATURE_NAMES, contributions)
            if contribution > 0
        ),
        reverse=True,
    )[:3]
    return {
        "status": "available",
        "model": "LightGBM",
        "model_version": version,
        "fraud_probability": probability,
        "probability_calibrated": False,
        "prediction_threshold": metadata["prediction_threshold"],
        "elevated_risk": probability >= float(metadata["prediction_threshold"]),
        "contributing_signals": [
            FEATURE_DESCRIPTIONS[name] for _, name in leading_features
        ],
    }


def combine_risk_score(existing_score: int, prediction: dict[str, Any]) -> int:
    if (
        prediction.get("status") != "available"
        or prediction.get("elevated_risk") is not True
    ):
        return existing_score
    probability = float(prediction["fraud_probability"])
    threshold = float(prediction["prediction_threshold"])
    model_score = (
        100
        if threshold >= 1
        else round(50 + (probability - threshold) / (1 - threshold) * 50)
    )
    return max(existing_score, model_score)
