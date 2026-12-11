# FraudGuard ET - Digital Payment Fraud Detection and Verification

Flutter client and FastAPI backend for payment receipt verification and transaction risk review.

## Backend connection

The app connects automatically to the deployed Render API at
`https://fraudguard-et-1.onrender.com`. No device IP address, URL entry, or
local tunnel is required. Previously saved backend URLs are discarded.

---

## Run locally

### 1. Start the API
Python 3.10-3.13 is recommended. In PowerShell:

```powershell
cd backend
python -m pip install -r requirements.txt
# Start the server (host 0.0.0.0 is required for phone access)
python -m uvicorn app.main:app --host 0.0.0.0 --port 8000
```

### 2. Run Flutter
From the project root:
```bash
flutter pub get
flutter run
```

**Note:** The Flutter app continues to use the deployed Render API when run
locally. Starting the local backend above does not change the app's endpoint.

## Implemented features
- **QR & Receipt Scanning**: Uses Google ML Kit to scan both QR codes and text from paper or screenshots.
- **Message Analyzer**: Detects scams in messages via local rules and backend analysis.
- **Community Safety**: Search published fraud reports, check recipient phone/account indicators, and submit reports for moderator review.
- **Offline Safety**: Run local message rules without a network and optionally cache hashed reviewed indicators for offline matching.
- **Languages and Voice**: Main app English and Amharic; safety analysis supports English, Amharic, Afaan Oromo, Tigrinya, and Somali. Voice availability depends on the device.
- **Backend**: Connects to the deployed Render API automatically.

## Central risk assessment

Receipt, transfer, and SMS results use one backend assessment engine to combine
rule findings, Isolation Forest anomaly scores, and an optional activated
LightGBM estimate. Reviewed feedback can further adjust the score. Scores map
consistently to Low (0-29), Medium (30-59), or High (60-100); each result
includes explanations from the signals that were detected. Risk assessment
does not change the separate payment-provider verification status, and a
fraud warning is not proof of fraud.

## Safety analysis and voice assistance

The message analyzer and Android recent-SMS scanner include explainable rules
for suspicious links, credential requests, and social-engineering patterns
such as advance-fee requests, remote-access requests, and mistaken-payment
refund pressure. The backend SMS analysis can also flag sender-name lookalikes
when trusted sender names are configured. The on-device scanner cannot
authenticate SMS sender IDs; users are advised to confirm payments in the
official provider app.

Safety analysis can be displayed in English, Amharic, Afaan Oromo, Tigrinya,
and Somali. The AI assistant accepts a selected response language. Speech
recognition and spoken output depend on the language packs and voices installed
on the user's device, so availability is checked at runtime. The translations
and rule phrases should be reviewed by fluent speakers before production use.

## Community reports, recipient checks, and offline intelligence

Users can search published community reports and check a seller's Ethiopian
phone number or bank account against active reviewed fraud indicators before
paying. The lookup is authenticated and rate-limited; it returns aggregate risk
and categories rather than the searched identifier. A match is a warning, not
proof, and no match is not proof that the recipient is safe. Public community
intelligence masks phone and account values.

Community report submission requires an Ethiopian mobile number and government
ID. The ID is collected to discourage abuse but is **not verified** against a
government/KYC service. Reporter phone and ID are encrypted at rest and omitted
from moderator and public API responses. Reports remain pending until moderator
review, and each reporter identity is limited to three submissions per 24
hours. Encryption and identity-digest keys derive from `JWT_SECRET`; rotating
that secret makes existing encrypted reporter fields unreadable. Configure and
protect this secret accordingly, and use a dedicated managed encryption key
before production deployment.

Offline mode always runs local message rules and can download a cache of hashed
active indicators and risk metadata while online. Message, URL, Ethiopian
mobile, and account candidates are matched locally against that cache; raw
indicator values are not intentionally saved in the cache. The screen reports
cache age and warns when it is older than seven days. Cached intelligence is
only supplemental, may be stale, and cannot verify bank settlement or replace
an online provider check.

Receipt-image checks can report editing-software metadata, trailing data, and
disagreeing capture/modification timestamps. These are limited file-level
indicators—not visual forensic analysis, proof of alteration, or proof that an
image is genuine.

## Settlement mismatch and mistaken-transfer checks

Receipt verification lets the user enter an expected amount (and currency
ETB by default) before scanning. It can also compare an expected recipient
account and timezone-aware timestamp. Provider responses must be mapped in the
admin API-provider configuration to `amount`, `currency`, `recipient_account`,
and `transaction_time`; missing fields produce an unable-to-verify result,
not a match. Account numbers are masked in stored comparison details. Any
reported difference in the compared fields produces a high-risk mismatch
alert.

The Education page includes a mistaken-transfer check. A bank/API provider
must be active and return a completed status, the exact reference, and the
recipient account before the result says the transfer settled to the user's
account. Sender-number matches use active, reviewed `reversal_scam` phone
indicators from community reports or trusted fraud-intelligence feeds; a
match is a risk signal, not proof, and no match is not proof of safety. If
there is no suitable provider integration, the ledger status remains
unavailable. The app advises users not to send a separate refund and to ask
their bank to handle any reversal.

The Education page also includes a short interactive practice mode covering
edited receipt clues, reused references, urgent spoofed-message links, and
mistaken-transfer refund pressure. Visual clues are educational warnings only;
bank confirmation remains necessary.

## Optional LightGBM fraud classifier

LightGBM is an optional supervised classifier that supplements the existing
rules, Isolation Forest, provider verification, and feedback model. It is
unavailable until an administrator trains and explicitly activates a validated
candidate. An unavailable or failed model does not change existing results.
Provider verification status remains independent of the model, and a model
warning is not proof of fraud. Model scores are not calibrated probabilities.
Only a prediction at or above its validation-selected threshold may raise the existing
risk score; the provider verification outcome is never changed by the model.

The repository currently contains no labelled training dataset. Do not claim
model accuracy or production readiness until a suitable, authorized dataset has
been collected and evaluated.

### Training and approval

Install the backend requirements, sign in as an administrator, then upload an
approved CSV to `POST /admin/fraud-model/lightgbm/train` using the `dataset`
multipart field. The upload is validated and processed in memory; the source
CSV is not retained. The API returns test and validation metrics for an
inactive candidate. Review the report before activating it with
`POST /admin/fraud-model/lightgbm/{version}/activate`. Use
`POST /admin/fraud-model/lightgbm/rollback` to restore the prior active model.
`GET /admin/fraud-model/lightgbm` lists the active model and candidates.
All management endpoints require an administrator and write audit events.

The CSV must contain exactly these columns (no names, phone numbers, account
numbers, raw messages, URLs, receipt images, credentials, or extra fields):

```text
record_id,duplicate_group,label,created_at,amount_log1p,amount_present,hour,hour_present,account_age_log1p,account_age_present,event_receipt,event_transfer,event_sms,provider_verified,provider_not_verified,provider_unavailable,provider_status_known,recipient_matched,recipient_mismatch,recipient_status_known,reference_present,receipt_evidence_present,receipt_fields_complete,duplicate_reference,duplicate_receipt,transactions_24h_log1p,new_recipient,sim_changed,message_length_log1p,message_present,message_has_url,suspicious_message_rules,suspicious_url_rule,qr_present,qr_destination_suspicious
```

`label` is `0` for confirmed legitimate and `1` for confirmed fraud.
`record_id` must be a unique pseudonymous identifier; `duplicate_group` must
group the same transaction or duplicate evidence so it cannot cross evaluation
splits. Timestamps must be ISO-8601. The feature columns use the same fixed
schema and order for training and live predictions. Use only reviewed labels
supported by evidence and authorized for this purpose; user feedback alone is
not a confirmed label.

Training requires at least 100 samples per class, with at least 20 samples per
class in validation and 30 per class in the final time-ordered test set, plus
60 distinct duplicate groups. Groups are kept together and split
chronologically (70% training, 15% validation, 15% test). A candidate is
eligible for activation only if its test recall is at
least 0.80 and its false-positive rate is at most 0.10. These are initial
project gates, not achieved results or a substitute for supervisor and domain
expert review. A failed gate leaves the candidate inactive.

Model artifacts and active/rollback pointers are stored under
`FRAUD_MODEL_DIR` (defaults to `backend/var/fraud_models/`, excluded from
version control). Render is configured to use its persistent disk at
`/var/data/fraud_models`.

## Production Notes
- The app uses the HTTPS Render API; no device-specific network settings or
  local HTTP endpoint are needed.
- Disabling Impeller is recommended for older devices (like Samsung M-series) to prevent black screens.

## Deploy the backend to Render

1. Push this repository to GitHub and create a new **Blueprint** in Render from that repository.
2. Render will read `render.yaml` and create the FastAPI service, PostgreSQL database, and persistent upload disk.
3. During setup, enter the admin email(s) for `ADMIN_EMAILS`. If you host a browser-based client, set `CORS_ORIGINS` in the service environment to its exact origin(s); the Android app does not use CORS.
4. The app is configured for `https://fraudguard-et-1.onrender.com`; no phone
   or computer IP address needs to be added to Render.

Keep the generated `JWT_SECRET` private. The PostgreSQL database stores app records, and the mounted disk stores uploaded education media across service restarts and deploys.

### Password reset email

Configure these environment variables on the backend to enable password resets:

- `SMTP_HOST`: your email provider's SMTP server.
- `SMTP_PORT`: SMTP port (defaults to `587`).
- `SMTP_USERNAME` and `SMTP_PASSWORD`: SMTP credentials; set both or leave both empty.
- `SMTP_FROM_EMAIL`: verified sender address.
- `SMTP_STARTTLS`: must remain `true` so reset codes are sent over an encrypted connection.

For Brevo, use `SMTP_HOST=smtp-relay.brevo.com`, `SMTP_PORT=587`, and
`SMTP_STARTTLS=true`. Set `SMTP_USERNAME` to the SMTP login shown under Brevo's
SMTP settings (it may differ from your Brevo account email), and
`SMTP_PASSWORD` to a generated **SMTP key**, not an API key. Use a sender address
verified in Brevo for `SMTP_FROM_EMAIL`. If port 587 is blocked, Brevo supports
port 2525 with TLS.

The app sends an eight-digit, single-use code that expires after 15 minutes. Reset
requests are rate-limited per account. If SMTP is not configured, the reset
screen reports that the service is unavailable.

### Administrator roles and privacy boundary

The admin app opens a separate administration workspace; customer payment,
message-analysis, and transaction-history screens are not shown to admin roles.
The backend enforces three scoped roles:

- **Super Admin:** account role/status management and other administrative
  settings; also has provider-management and community-moderation permissions.
- **Provider Manager:** provider and bank/wallet integration configuration,
  testing, activation, and health/history views only.
- **Community Moderator:** community report review, publication/removal, and
  fraud-indicator moderation only.

The initial super administrator is provisioned by `ADMIN_EMAILS`. Super Admins
can assign roles or deactivate accounts using pseudonymous account IDs; the
management API omits account emails. Role/status changes revoke existing
sessions, deactivated accounts cannot log in, and at least one active Super
Admin must remain. Legacy `admin` accounts retain Super Admin permissions.
Admin dashboards do not expose customer emails, SMS bodies, transaction
amounts/references, or uploaded evidence. Common email and Ethiopian phone
patterns are redacted from free-text moderation content, but this cannot remove
every possible identifying detail.

### Bank and wallet API management

Provider Managers can register, edit, deactivate, test, and remove integrations
without changing application code. The starter selection includes eight banks
(CBE, Awash, Dashen, BOA, Wegagen, Hibret, Nib, and Zemen) and five mobile
wallets (Telebirr, CBE Birr, M-PESA, Amole, and HelloCash). This list is not an
exhaustive catalog; additional providers can be added in the admin screen. New
brands use **Cheki (Temporary Provider)** until an institution integration is
configured. A Cheki assignment is not an official bank or wallet confirmation.

Providers have separate registered, tested, and active states. Integrations
must be saved and successfully connection-tested before activation. Configure
the institution's HTTPS base URL and endpoint, authentication, request/response
field mappings, timeout, and credentials. If the institution uses a version
header, set both its API version and header name. An optional credential expiry
date is enforced by the connector; expired credentials cannot be used for
verification. A provider can be deactivated without deleting its configuration.
Timeouts and provider errors are recorded in health/verification history.

Credentials are encrypted in the backend database and are never returned to
the client. Configure `PROVIDER_ENCRYPTION_KEY` on the backend with a Fernet
key and keep it backed up; changing or losing this key makes saved provider
credentials unreadable. Generate one with
`python -c "from cryptography.fernet import Fernet; print(Fernet.generate_key().decode())"`.

Provider URLs must use HTTPS and resolve to public IP addresses. Map the
response status explicitly (for example
`{"status":"data.status","amount":"data.amount","reference":"data.reference"}`);
an HTTP 200 alone never verifies a receipt. A connection test confirms endpoint
reachability and authentication only; it does not verify a payment. After
activation, assign the integration to the matching bank or wallet. The user's
selection routes to that assignment; other services keep their own assignment.
If the selected provider is unavailable, the result stays unverified and is
sent through FraudGuard's risk rules; it is not silently verified or switched
to another provider.

Sensitive evidence is only downloadable by its owning customer. An exceptional
admin evidence-custody check reveals integrity metadata, not the receipt image,
requires a reason, and writes an audit event. There is no government role or
in-app government access path to customer private data; any legal request must
be handled outside the application through an independently authorized legal
process. Data-retention periods are exposed in the admin dashboard and enforced
by the configured cleanup policy.

Bank logos can be uploaded as PNG, JPEG, or WebP files up to 2 MB. They are
stored in the persistent uploads directory and shown in the receipt verification
screen. A bank must be assigned an active provider and enabled to appear there.

Credentials are encrypted in the backend database and are never returned to
the client. Configure
`PROVIDER_ENCRYPTION_KEY` on the backend with a Fernet key and keep it backed up;
changing or losing this key makes saved provider credentials unreadable. Generate
one with `python -c "from cryptography.fernet import Fernet; print(Fernet.generate_key().decode())"`.

Provider URLs must use HTTPS and resolve to public IP addresses. Map the response
status explicitly (for example `{"status":"data.status","amount":"data.amount","reference":"data.reference"}`);
an HTTP 200 alone never verifies a receipt. The connection test confirms endpoint
reachability and authentication only. A provider must also be activated by an
administrator before it appears in the receipt verification form. Verification
history is available in the provider page and is retained if a provider is deleted.
If the selected provider is not configured, the bank's assigned Cheki fallback is
used. If an assigned provider is unavailable, the result stays unverified and is
sent through FraudGuard's risk rules; it is not silently verified or switched to
another provider.

Administrator views use aggregate account counts and risk/verification summaries
instead of user account lists. They omit account emails, SMS bodies, transaction
amounts and references, and uploaded evidence. Free-text moderation views redact
standard email and Ethiopian phone formats; this pattern-based redaction cannot
guarantee removal of every identifying detail a user might include.

The backend creates the provider-assignment and bank-branding tables and adds
the required columns on startup. For a manual SQLite schema migration, apply
`backend/migrations/001_bank_provider_configuration.sql` once to the existing
database before starting the updated backend. The migration registers Cheki
and the eight bank defaults and creates a per-service configuration audit
history. PostgreSQL deployments receive the same schema updates through the
backend's SQLAlchemy initialization, including the bank brand and logo tables;
do not run the SQLite-specific SQL file against PostgreSQL.

Cheki is temporary, not an official bank API. A decoded or parsed receipt, an
HTTP success, a timeout, or any unavailable/invalid response is never treated as
a confirmed payment. Only Cheki's explicit verification response can produce a
verified result; all outcomes and provider/bank details are saved to transaction
history.
