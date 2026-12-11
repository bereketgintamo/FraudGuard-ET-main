import re
from datetime import datetime
from typing import Literal

from pydantic import BaseModel, ConfigDict, EmailStr, Field, field_validator


class Credentials(BaseModel):
    email: EmailStr
    password: str = Field(min_length=10, max_length=128)


class PasswordResetRequest(BaseModel):
    email: EmailStr


class PasswordResetComplete(BaseModel):
    email: EmailStr
    code: str = Field(pattern=r"^\d{8}$")
    new_password: str = Field(min_length=10, max_length=128)


class UserResponse(BaseModel):
    id: int
    email: EmailStr
    role: Literal[
        "user", "admin", "super_admin", "provider_manager", "community_moderator"
    ]
    created_at: datetime
    is_active: bool

    model_config = ConfigDict(from_attributes=True)


class AdminUserSummaryResponse(BaseModel):
    total_accounts: int
    customer_accounts: int
    administrator_accounts: int


class AdminAccountResponse(BaseModel):
    id: int
    role: Literal[
        "user", "admin", "super_admin", "provider_manager", "community_moderator"
    ]
    is_active: bool
    created_at: datetime

    model_config = ConfigDict(from_attributes=True)


class AdminAccountUpdate(BaseModel):
    role: Literal["user", "super_admin", "provider_manager", "community_moderator"]
    is_active: bool


class AdminEvidenceAccessResponse(BaseModel):
    id: int
    evidence_id: int
    administrator_account_id: int | None
    reason: str | None
    created_at: datetime


class EvidenceCustodyAccessRequest(BaseModel):
    reason: str = Field(min_length=10, max_length=500)

    @field_validator("reason", mode="before")
    @classmethod
    def strip_access_reason(cls, value: object) -> object:
        return value.strip() if isinstance(value, str) else value


class UserPrivacySettingsResponse(BaseModel):
    fraud_model_training_consent: bool
    updated_at: datetime | None

    model_config = ConfigDict(from_attributes=True)


class UserPrivacySettingsUpdate(BaseModel):
    fraud_model_training_consent: bool


class UserDataDeletionRequestCreate(BaseModel):
    reason: str | None = Field(default=None, max_length=500)

    @field_validator("reason", mode="before")
    @classmethod
    def strip_deletion_reason(cls, value: object) -> object:
        if isinstance(value, str):
            return value.strip() or None
        return value


class UserDataRequestResponse(BaseModel):
    id: int
    user_id: int | None
    requested_by_email: str | None
    request_type: str
    status: str
    reason: str | None
    review_note: str | None
    reviewed_by: int | None
    created_at: datetime
    updated_at: datetime

    model_config = ConfigDict(from_attributes=True)


class AdminUserDataRequestResponse(BaseModel):
    id: int
    request_type: str
    status: str
    review_note: str | None
    reviewed_by: int | None
    created_at: datetime
    updated_at: datetime

    model_config = ConfigDict(from_attributes=True)


class AdminUserDataRequestUpdate(BaseModel):
    status: Literal["in_review", "completed", "rejected"]
    review_note: str | None = Field(default=None, max_length=500)

    @field_validator("review_note", mode="before")
    @classmethod
    def strip_data_request_note(cls, value: object) -> object:
        if isinstance(value, str):
            return value.strip() or None
        return value


class AuthResponse(BaseModel):
    access_token: str
    token_type: Literal["bearer"] = "bearer"
    user: UserResponse


class ReceiptSubmission(BaseModel):
    bank: str | None = Field(default=None, min_length=1, max_length=40, pattern=r"^[a-z0-9-]+$")
    reference: str | None = Field(default=None, max_length=2048)
    amount: float | None = None
    expected_currency: str | None = Field(default=None, min_length=3, max_length=3, pattern=r"^[A-Z]{3}$")
    account_number: str | None = Field(default=None, max_length=64)
    phone_number: str | None = Field(default=None, max_length=32)
    expected_recipient: str | None = Field(default=None, max_length=200)
    expected_recipient_account: str | None = Field(default=None, max_length=64)
    expected_transaction_time: datetime | None = None
    qr_data: str | None = Field(default=None, max_length=8192)
    expected_destination: str | None = Field(default=None, max_length=500)
    merchant_slug: str | None = Field(default=None, max_length=80)
    evidence_url: str | None = Field(default=None, max_length=500)

    @field_validator("expected_currency", mode="before")
    @classmethod
    def normalize_expected_currency(cls, value: object) -> object:
        return value.strip().upper() if isinstance(value, str) else value

    @field_validator("expected_recipient_account", mode="before")
    @classmethod
    def strip_expected_recipient_account(cls, value: object) -> object:
        return value.strip() if isinstance(value, str) else value

    @field_validator("expected_transaction_time")
    @classmethod
    def require_timezone_on_expected_transaction_time(
        cls, value: datetime | None
    ) -> datetime | None:
        if value is not None and (value.tzinfo is None or value.utcoffset() is None):
            raise ValueError("Expected transaction time must include a timezone.")
        return value


class MistakenTransferCheckSubmission(BaseModel):
    provider: str = Field(min_length=1, max_length=40, pattern=r"^[a-z0-9-]+$")
    reference: str = Field(min_length=1, max_length=2048)
    recipient_account: str = Field(min_length=1, max_length=64)
    sender_phone: str = Field(min_length=9, max_length=20)

    @field_validator("reference", "recipient_account", "sender_phone", mode="before")
    @classmethod
    def strip_mistaken_transfer_values(cls, value: object) -> object:
        return value.strip() if isinstance(value, str) else value


class MistakenTransferCheckResponse(BaseModel):
    ledger_status: Literal[
        "settled", "not_confirmed", "pending", "account_mismatch", "unavailable"
    ]
    sender_risk_match: bool


class TransferSubmission(BaseModel):
    amount: float
    hour: int = Field(ge=0, le=23)
    account_age_days: int = Field(ge=0, le=100_000)
    transactions_24h: int = Field(ge=0, le=100_000)
    new_recipient: bool = False
    sim_changed: bool = False


class SmsSubmission(BaseModel):
    sender: str | None = Field(default=None, max_length=200)
    body: str = Field(min_length=1, max_length=10000)
    received_at: datetime | None = None

    @field_validator("sender", "body", mode="before")
    @classmethod
    def strip_sms_text(cls, value: object) -> object:
        return value.strip() if isinstance(value, str) else value


class APIProviderSubmission(BaseModel):
    name: str = Field(min_length=2, max_length=100)
    provider_type: Literal["bank", "mobile_money", "payment_gateway"]
    base_url: str = Field(min_length=10, max_length=500)
    verification_endpoint: str = Field(min_length=1, max_length=300)
    token_endpoint: str | None = Field(default=None, max_length=500)
    api_key: str | None = Field(default=None, max_length=1000)
    api_secret: str | None = Field(default=None, max_length=1000)
    auth_type: Literal["none", "api_key", "bearer_token", "oauth2"] = "none"
    api_key_header: str = Field(default="X-API-Key", min_length=1, max_length=100)
    request_method: Literal["GET", "POST"] = "POST"
    request_format: Literal["JSON", "XML"] = "JSON"
    request_mapping: dict[str, str] = Field(default_factory=dict, max_length=20)
    response_mapping: dict[str, str] = Field(default_factory=dict, max_length=20)
    timeout_seconds: int = Field(default=10, ge=2, le=30)
    api_version: str | None = Field(
        default=None, max_length=80, pattern=r"^[A-Za-z0-9._-]+$"
    )
    api_version_header: str | None = Field(
        default=None, max_length=100, pattern=r"^[A-Za-z0-9-]+$"
    )
    credential_expires_at: datetime | None = None
    active: bool = False

    @field_validator("name", "base_url", "verification_endpoint", mode="before")
    @classmethod
    def strip_provider_text(cls, value: object) -> object:
        return value.strip() if isinstance(value, str) else value


class APIProviderResponse(BaseModel):
    id: int
    slug: str
    name: str
    provider_type: str
    base_url: str
    verification_endpoint: str
    token_endpoint: str | None
    auth_type: str
    api_key_header: str
    request_method: str
    request_format: str
    request_mapping: dict[str, str]
    response_mapping: dict[str, str]
    timeout_seconds: int
    api_version: str | None
    api_version_header: str | None
    credential_expires_at: datetime | None
    active: bool
    built_in: bool
    connection_status: str
    last_tested_at: datetime | None
    has_api_key: bool
    has_api_secret: bool
    created_at: datetime
    updated_at: datetime

    model_config = ConfigDict(from_attributes=True)


class APIProviderAvailable(BaseModel):
    id: str
    name: str
    provider_type: str


class BankProviderConfigurationResponse(BaseModel):
    bank_slug: str
    bank_name: str
    logo_url: str | None = None
    provider_id: int
    provider_name: str
    provider_type: Literal["third_party", "official_bank_api"]
    temporary_provider: bool
    enabled: bool
    connection_status: str
    configuration_status: str
    last_successful_verification_at: datetime | None


class BankProviderConfigurationUpdate(BaseModel):
    provider_id: int
    enabled: bool
    bank_name: str | None = Field(default=None, min_length=1, max_length=100)

    @field_validator("bank_name", mode="before")
    @classmethod
    def strip_bank_name(cls, value: object) -> object:
        return value.strip() if isinstance(value, str) else value


class BankProviderConfigurationCreate(BaseModel):
    bank_slug: str = Field(
        min_length=2,
        max_length=40,
        pattern=r"^[a-z0-9][a-z0-9-]*$",
    )
    bank_name: str = Field(min_length=1, max_length=100)
    provider_id: int
    enabled: bool = True

    @field_validator("bank_name", mode="before")
    @classmethod
    def strip_bank_name(cls, value: object) -> object:
        return value.strip() if isinstance(value, str) else value


class BankBrandCreate(BaseModel):
    bank_slug: str = Field(
        min_length=2,
        max_length=40,
        pattern=r"^[a-z0-9][a-z0-9-]*$",
    )
    bank_name: str = Field(min_length=1, max_length=100)

    @field_validator("bank_name", mode="before")
    @classmethod
    def strip_bank_name(cls, value: object) -> object:
        return value.strip() if isinstance(value, str) else value


class BankBrandUpdate(BaseModel):
    bank_name: str = Field(min_length=1, max_length=100)

    @field_validator("bank_name", mode="before")
    @classmethod
    def strip_bank_name(cls, value: object) -> object:
        return value.strip() if isinstance(value, str) else value


class BankBrandResponse(BaseModel):
    bank_slug: str
    bank_name: str
    logo_url: str | None = None

    model_config = ConfigDict(from_attributes=True)


class BankProviderConfigurationHistoryResponse(BaseModel):
    id: int
    bank_slug: str
    previous_provider_name: str | None
    provider_name: str
    enabled: bool
    changed_by: int
    changed_at: datetime

    model_config = ConfigDict(from_attributes=True)


class BankProviderChoice(BaseModel):
    id: str
    name: str
    provider_name: str
    enabled: bool
    logo_url: str | None = None


class ProviderConnectionTest(BaseModel):
    status: Literal["reachable", "authentication_failed", "timeout", "connection_error", "unsupported_response"]
    response_status: int | None = None
    message: str


class ProviderHealthCheckResponse(BaseModel):
    id: int
    provider_id: int | None
    provider_name: str
    check_type: str
    status: str
    response_status: int | None
    response_time_ms: int | None
    detail: str | None
    checked_at: datetime

    model_config = ConfigDict(from_attributes=True)


class EvidenceCustodyEventResponse(BaseModel):
    id: int
    evidence_id: int
    action: str
    content_sha256: str
    previous_event_hash: str
    event_hash: str
    metadata_json: dict[str, object] | None
    created_at: datetime

    model_config = ConfigDict(from_attributes=True)


class EvidenceCustodyResponse(BaseModel):
    evidence_id: int
    content_sha256: str
    chain_valid: bool
    events: list[EvidenceCustodyEventResponse]


class ProviderVerificationHistoryResponse(BaseModel):
    id: int
    provider_id: int | None
    provider_name: str
    bank_slug: str | None
    status: str
    response_status: int | None
    requested_at: datetime

    model_config = ConfigDict(from_attributes=True)


class TransactionResponse(BaseModel):
    id: int
    kind: str
    provider: str | None
    reference: str | None
    amount: float
    verification_status: str
    risk_score: int
    model_score: int
    risk_level: str
    action: str
    reasons: list[str]
    verification_details: dict[str, object] | None
    review_status: str
    created_at: datetime

    model_config = ConfigDict(from_attributes=True)


class AdminTransactionResponse(BaseModel):
    id: int
    kind: str
    provider: str | None
    verification_status: str
    risk_score: int
    model_score: int
    risk_level: str
    action: str
    reasons: list[str]
    review_status: str
    created_at: datetime

    model_config = ConfigDict(from_attributes=True)


class FraudModelWindowMetrics(BaseModel):
    sample_count: int
    mean_model_score: float | None
    mean_risk_score: float | None
    high_risk_count: int
    high_risk_rate: float | None


class FraudModelReviewedPerformance(BaseModel):
    sample_count: int
    accuracy: float | None
    precision: float | None
    recall: float | None
    f1_score: float | None
    true_positives: int
    false_positives: int
    true_negatives: int
    false_negatives: int


class FraudModelMonitoringResponse(BaseModel):
    generated_at: datetime
    window_days: int
    current: FraudModelWindowMetrics
    previous: FraudModelWindowMetrics
    mean_model_score_change: float | None
    high_risk_rate_change: float | None
    prediction_drift_evaluated: bool
    prediction_drift_detected: bool | None
    reviewed_performance: FraudModelReviewedPerformance
    performance_alert_evaluated: bool
    possible_performance_degradation: bool | None


class FraudModelEvaluationResponse(BaseModel):
    generated_at: datetime
    window_days: int
    evaluation_status: Literal["insufficient_data", "preliminary"]
    prediction_threshold: int
    data_source: str
    independent_test_set: bool
    performance: FraudModelReviewedPerformance
    limitations: list[str]


class DataRetentionPolicyResponse(BaseModel):
    evidence_retention_days: int
    transaction_retention_days: int
    security_audit_retention_days: int
    cleanup_interval_hours: int


class UserNotificationResponse(BaseModel):
    id: int
    transaction_id: int
    kind: str
    title: str
    message: str
    read_at: datetime | None
    created_at: datetime

    model_config = ConfigDict(from_attributes=True)


class ReviewUpdate(BaseModel):
    status: Literal["Open", "Investigating", "Confirmed Fraud", "False Positive"]


class IncidentEscalationCreate(BaseModel):
    team: Literal["fraud_review", "provider_support", "safety_support"]
    reason: str = Field(min_length=10, max_length=1000)

    @field_validator("reason", mode="before")
    @classmethod
    def strip_escalation_reason(cls, value: object) -> object:
        return value.strip() if isinstance(value, str) else value


class IncidentEscalationUpdate(BaseModel):
    status: Literal["open", "assigned", "investigating", "resolved", "rejected"]
    assigned_admin_id: int | None = None
    admin_note: str | None = Field(default=None, max_length=1000)


class IncidentEscalationResponse(BaseModel):
    id: int
    transaction_id: int
    reporter_id: int
    team: str
    reason: str
    priority: str
    status: str
    assigned_admin_id: int | None
    admin_note: str | None
    created_at: datetime
    updated_at: datetime

    model_config = ConfigDict(from_attributes=True)


class AdminIncidentEscalationResponse(BaseModel):
    id: int
    transaction_id: int
    team: str
    reason: str
    priority: str
    status: str
    assigned_admin_id: int | None
    admin_note: str | None
    created_at: datetime
    updated_at: datetime

    model_config = ConfigDict(from_attributes=True)


class TransactionFeedbackCreate(BaseModel):
    feedback_type: Literal["false_positive", "missed_fraud", "correct_result"]
    comment: str | None = Field(default=None, max_length=500)

    @field_validator("comment", mode="before")
    @classmethod
    def strip_feedback_comment(cls, value: object) -> object:
        if isinstance(value, str):
            return value.strip() or None
        return value


class TransactionFeedbackReview(BaseModel):
    status: Literal["accepted", "rejected", "needs_info"]
    review_note: str | None = Field(default=None, max_length=500)

    @field_validator("review_note", mode="before")
    @classmethod
    def strip_review_note(cls, value: object) -> object:
        if isinstance(value, str):
            return value.strip() or None
        return value


class TransactionFeedbackResponse(BaseModel):
    id: int
    transaction_id: int
    user_id: int
    feedback_type: str
    comment: str | None
    status: str
    reviewed_by: int | None
    review_note: str | None
    created_at: datetime
    updated_at: datetime

    model_config = ConfigDict(from_attributes=True)


class AdminTransactionFeedbackResponse(BaseModel):
    id: int
    transaction_id: int
    feedback_type: str
    comment: str | None
    status: str
    reviewed_by: int | None
    review_note: str | None
    created_at: datetime
    updated_at: datetime

    model_config = ConfigDict(from_attributes=True)


class CommunityReportSubmission(BaseModel):
    category: Literal[
        "phishing", "fake_receipt", "impersonation", "reversal_scam", "other"
    ]
    title: str = Field(min_length=3, max_length=120)
    description: str = Field(min_length=10, max_length=1500)
    indicator: str | None = Field(default=None, max_length=200)
    provider: str | None = Field(default=None, max_length=50)
    reporter_phone: str = Field(min_length=9, max_length=20)
    government_id: str = Field(min_length=4, max_length=100)

    @field_validator("title", "description", mode="before")
    @classmethod
    def strip_required_text(cls, value: object) -> object:
        return value.strip() if isinstance(value, str) else value

    @field_validator(
        "indicator", "provider", "reporter_phone", "government_id", mode="before"
    )
    @classmethod
    def strip_optional_text(cls, value: object) -> object:
        if isinstance(value, str):
            return value.strip() or None
        return value

    @field_validator("reporter_phone")
    @classmethod
    def validate_reporter_phone(cls, value: str) -> str:
        digits = re.sub(r"\D", "", value)
        if digits.startswith("251") and len(digits) == 12:
            digits = digits[3:]
        elif digits.startswith("0") and len(digits) == 10:
            digits = digits[1:]
        if not re.fullmatch(r"[79]\d{8}", digits):
            raise ValueError("Enter a valid Ethiopian mobile number.")
        return f"+251{digits}"

    @field_validator("government_id")
    @classmethod
    def validate_government_id(cls, value: str) -> str:
        normalized = re.sub(r"\s+", "", value)
        if len(normalized) < 4:
            raise ValueError("Enter a valid ID value.")
        return normalized


class RecipientLookupSubmission(BaseModel):
    identifier_type: Literal["phone", "account"]
    value: str = Field(min_length=4, max_length=100)

    @field_validator("value", mode="before")
    @classmethod
    def strip_lookup_value(cls, value: object) -> object:
        return value.strip() if isinstance(value, str) else value


class RecipientLookupResponse(BaseModel):
    result: Literal["reported_risk", "no_active_match"]
    risk_level: Literal["low", "medium", "high"]
    matching_indicators: int
    categories: list[str]
    checked_at: datetime

class CommunityReportStatusUpdate(BaseModel):
    status: Literal["published", "rejected"]


class MerchantVerificationProfileCreate(BaseModel):
    merchant_slug: str = Field(min_length=2, max_length=80, pattern=r"^[a-z0-9][a-z0-9-]*$")
    merchant_name: str = Field(min_length=2, max_length=200)
    provider: str | None = Field(default=None, max_length=100)
    verified_destination: str = Field(min_length=4, max_length=500)
    active: bool = True


class MerchantVerificationProfileUpdate(BaseModel):
    merchant_name: str | None = Field(default=None, max_length=200)
    provider: str | None = Field(default=None, max_length=100)
    verified_destination: str | None = Field(default=None, max_length=500)
    active: bool | None = None


class MerchantVerificationProfileResponse(BaseModel):
    id: int
    merchant_slug: str
    merchant_name: str
    provider: str | None
    verified_destination: str
    active: bool
    verified_by: int
    verified_at: datetime
    created_at: datetime
    updated_at: datetime

    model_config = ConfigDict(from_attributes=True)


class FraudIntelligenceIndicatorCreate(BaseModel):
    indicator_type: Literal["url", "phone", "account", "reference", "message", "merchant"]
    value: str = Field(min_length=1, max_length=500)
    provider: str | None = Field(default=None, max_length=100)
    category: Literal["phishing", "fake_receipt", "impersonation", "reversal_scam", "other"] = "other"
    risk_level: Literal["low", "medium", "high"] = "high"
    expires_at: datetime | None = None

    @field_validator("value", "provider", mode="before")
    @classmethod
    def strip_indicator_fields(cls, value: object) -> object:
        if isinstance(value, str):
            return value.strip() or None
        return value


class FraudIntelligenceIndicatorUpdate(BaseModel):
    status: Literal["active", "expired", "retired"]
    expires_at: datetime | None = None


class UserSessionResponse(BaseModel):
    id: int
    device_name: str | None
    ip_address: str | None
    user_agent: str | None
    created_at: datetime
    last_used_at: datetime
    revoked_at: datetime | None

    model_config = ConfigDict(from_attributes=True)


class SecurityAuditLogResponse(BaseModel):
    id: int
    action: str
    resource_type: str | None
    success: bool
    created_at: datetime

    model_config = ConfigDict(from_attributes=True)


class FraudIntelligenceIndicatorResponse(BaseModel):
    id: int
    indicator_type: str
    value: str
    provider: str | None
    category: str
    risk_level: str
    status: str
    source_report_id: int | None
    reviewed_by: int
    reviewed_at: datetime
    expires_at: datetime | None
    created_at: datetime
    updated_at: datetime

    model_config = ConfigDict(from_attributes=True)


class FraudIntelligencePartnerCreate(BaseModel):
    name: str = Field(min_length=3, max_length=100)

    @field_validator("name", mode="before")
    @classmethod
    def strip_partner_name(cls, value: object) -> object:
        return value.strip() if isinstance(value, str) else value


class FraudIntelligencePartnerUpdate(BaseModel):
    active: bool


class FraudIntelligencePartnerResponse(BaseModel):
    id: int
    name: str
    active: bool
    created_by: int
    created_at: datetime
    last_used_at: datetime | None
    api_key: str | None = None

    model_config = ConfigDict(from_attributes=True)


class FederatedFraudIndicator(BaseModel):
    source_indicator_id: str = Field(min_length=1, max_length=150)
    indicator_type: Literal["url", "phone", "account", "reference", "message", "merchant"]
    value: str = Field(min_length=1, max_length=500)
    provider: str | None = Field(default=None, max_length=100)
    category: Literal["phishing", "fake_receipt", "impersonation", "reversal_scam", "other"]
    risk_level: Literal["low", "medium", "high"]
    status: Literal["active", "expired", "retired"]
    expires_at: datetime | None = None
    updated_at: datetime

    @field_validator("source_indicator_id", "value", "provider", mode="before")
    @classmethod
    def strip_federated_indicator_fields(cls, value: object) -> object:
        if isinstance(value, str):
            return value.strip() or None
        return value


class FederatedFraudIndicatorBatch(BaseModel):
    indicators: list[FederatedFraudIndicator] = Field(min_length=1, max_length=200)


class FederatedFraudIndicatorImportResult(BaseModel):
    received: int
    created: int
    updated: int


class SharedFraudIntelligenceIndicatorResponse(BaseModel):
    id: int
    partner_id: int
    source_indicator_id: str
    indicator_type: str
    value: str
    provider: str | None
    category: str
    risk_level: str
    status: str
    expires_at: datetime | None
    created_at: datetime
    updated_at: datetime

    model_config = ConfigDict(from_attributes=True)


class CommunityReportResponse(BaseModel):
    id: int
    category: str
    title: str
    description: str
    indicator: str | None
    provider: str | None
    status: str
    created_at: datetime

    model_config = ConfigDict(from_attributes=True)


class ExpectedPaymentSubmission(BaseModel):
    provider: str = Field(min_length=1, max_length=40)
    expected_amount: float = Field(gt=0, le=100_000_000)
    reference: str | None = Field(default=None, max_length=2048)
    description: str = Field(default="", max_length=120)

    @field_validator("provider", mode="before")
    @classmethod
    def strip_provider(cls, value: object) -> object:
        return value.strip() if isinstance(value, str) else value

    @field_validator("reference", "description", mode="before")
    @classmethod
    def strip_optional_text(cls, value: object) -> object:
        if isinstance(value, str):
            return value.strip() or None
        return value


class ReconciliationTransaction(BaseModel):
    id: int
    provider: str | None
    reference: str | None
    amount: float
    created_at: datetime


class ExpectedPaymentResult(BaseModel):
    id: int
    provider: str
    expected_amount: float
    reference: str | None
    description: str
    created_at: datetime
    status: Literal["missing", "matched", "amount_mismatch", "duplicate"]
    actual_transactions: list[ReconciliationTransaction]


class ReconciliationResponse(BaseModel):
    expected_payments: list[ExpectedPaymentResult]
    unmatched_received: list[ReconciliationTransaction]


class EducationCreate(BaseModel):
    title: str = Field(min_length=1, max_length=200)
    video_url: str = Field(min_length=1, max_length=500)
    description: str = Field(min_length=1, max_length=1000)
    category: str = "general"


class EducationUpdate(BaseModel):
    title: str = Field(min_length=1, max_length=200)
    description: str = Field(max_length=1000)
    category: str = Field(min_length=1, max_length=50)
    video_url: str | None = Field(default=None, max_length=500)

    @field_validator("title", "category")
    @classmethod
    def trim_required_fields(cls, value: str) -> str:
        value = value.strip()
        if not value:
            raise ValueError("This field cannot be blank.")
        return value


class EducationResponse(BaseModel):
    id: int
    post_type: Literal["video", "text", "image"] = "video"
    title: str
    video_url: str
    image_url: str | None = None
    description: str
    ai_summary: str | None
    category: str
    created_at: datetime

    model_config = ConfigDict(from_attributes=True)
