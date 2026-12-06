# NishioHub email communications

The Rails API owns every email request. React never connects to Mailtrap. Only `info@nishiohub.com` and `support@nishiohub.com` are allowed as official senders. `MailIdentity` validates the optional sender environment values and generates contextual display names. Automated mail replies go to Support; school, partnership and general inquiry replies go to Info. A validated visitor address is used only as an internal inquiry's Reply-To, never as its From address. Safeguarding notices use Support instead.

## Configuration and activation

Use the placeholders in `nishioHub-api/.env.example` for local development and `ops/production.env.example` for the server. Do not commit live values, put credentials in Vite variables, bake them into images, or paste them into deployment logs.

| Variable | Value / purpose |
| --- | --- |
| `APP_NAME` | NishioHub |
| `APP_HOST` | nishiohub.com |
| `FRONTEND_URL` | HTTPS frontend origin, normally `https://nishiohub.com` |
| `APP_ENV` | `development`, `staging` or `production` |
| `MAILTRAP_SMTP_HOST` | Exact host from the appropriate Mailtrap Integration screen |
| `MAILTRAP_SMTP_PORT` | STARTTLS port, normally 587; use the dashboard's value |
| `MAILTRAP_SMTP_USERNAME` | Separate Sandbox / production username |
| `MAILTRAP_SMTP_PASSWORD` | Separate Sandbox / production password or SMTP token |
| `MAILTRAP_WEBHOOK_SIGNING_SECRET` | Secret shown on the webhook details screen; backend only |
| `MAILER_FROM_NAME` | NishioHub; no line breaks or address delimiters |
| `MAILER_FROM_EMAIL`, `MAILER_INFO_EMAIL` | `info@nishiohub.com` |
| `MAILER_SUPPORT_EMAIL`, `MAILER_REPLY_TO` | `support@nishiohub.com` |
| `EMAIL_TOKEN_SECRET` | Existing strong secret for expiring account links; keep stable and secret |

Development uses Mailtrap Email Sandbox (`sandbox.smtp.mailtrap.io`). Staging must use its own Sandbox credentials and `APP_ENV=staging`, even if Rails runs with `RAILS_ENV=production`. Production uses `live.smtp.mailtrap.io` on the transactional stream. The initializer refuses a live transport in development/staging and refuses a Sandbox host in production. STARTTLS is required and certificates are verified. Implicit TLS port 465 is not configured; choose a STARTTLS port supplied by Mailtrap.

When SMTP is unconfigured, tracked jobs defer and eventually fail; nothing falls back to a real local SMTP server. Tests always force Action Mailer's test adapter even if SMTP variables are present. Configuration status means values are present, not that credentials or DNS have been independently verified.

Before activation:

1. Create a separate Mailtrap Sandbox and copy its Integration credentials for local/staging testing.
2. In production Mailtrap, add **nishiohub.com** under Sending Setup and select the transactional stream.
3. Complete domain verification as described below and copy the exact SMTP credentials into the server's protected `/var/www/nishioHub/.env`.
4. Apply migrations and start the worker using the reviewed release. No production deploy has been performed as part of this implementation.
5. Configure the signed webhook below if included in your plan.
6. As a Super Admin, open `/admin/communications` → Email Configuration, inspect the worker heartbeat, and use **Send Test to Me**. This queues a fixed test message to the signed-in account address, limited to three per hour.
7. Check the Sandbox/provider logs and actual mailbox. Verify display names, text and HTML parts, logo, mobile rendering and frontend links before enabling required email verification.

## DNS: manual approval required

Copy the **exact record names and values generated for this domain by Mailtrap**. Do not copy example records from another domain. This change does not modify DNS.

- Verify the domain ownership record and all DKIM records in Mailtrap's Sending Setup.
- For SPF, inspect the existing TXT record at the domain first. Maintain **one** SPF policy at that name; integrate the Mailtrap authorization shown by its dashboard into the existing policy, preserve existing mailbox-provider authorization and respect the DNS lookup limit. Do not publish a second competing SPF policy.
- Review the existing DMARC record and alignment with the mailbox provider before choosing or changing a policy. Use Mailtrap's guidance and the organization's approved policy; this document intentionally does not invent record values or a reporting mailbox.
- Optional tracking-domain records must also come from Mailtrap. Open/click tracking is not used by this implementation.
- Preserve all MX records and incoming/outgoing mailbox configurations for Info and Support. Domain sending verification is separate from hosting those inboxes.
- Recheck verification in Mailtrap after DNS propagation and only activate sending after an authorized DNS administrator approves the records.

Official references: [SMTP setup](https://github.com/mailtrap/mailtrap-docs/blob/main/documentation/email-api-smtp/smtp-integration.md), [domain sending setup](https://docs.mailtrap.io/email-api-smtp/setup/sending-domain), [webhook authentication and events](https://github.com/mailtrap/mailtrap-docs/blob/main/documentation/email-api-smtp/webhooks.md). Use the dashboard as the authority for account-specific credentials and DNS records.

## Durable processing and Docker

The two initial migrations create Solid Queue's official tables and the delivery/preferences/rate-limit/webhook outbox tables in the **existing PostgreSQL database**. A third migration adds the durable webhook processing fields and a fourth adds recipient/status and retention indexes. No Redis or second database is required.

```
bundle exec rails db:migrate
bundle exec ruby bin/jobs
```

For Docker, the `worker` service reuses the API image, backend-only environment, and persistent storage, and runs `bin/jobs`. It runs one process with two threads across `mailers` and `default` queues, preserving existing report generation jobs. Dispatcher and recurring scheduler run under Solid Queue. Keep the database connection pool large enough for queue and worker threads; the default five connections covers this configuration. Budget the API and worker's connections together when scaling PostgreSQL.

The deployment script now starts API, UI and worker after migration and includes worker health in activation. The worker healthcheck checks a recent Solid Queue Worker heartbeat. The five-minute recurring outbox task recovers missed enqueue operations, marks interrupted sends uncertain, and prunes delivery logs after 90 days and hashed rate-limit rows after two days. Processed webhook events remain for 90 days; unprocessed events are retained for recovery. Finished queue jobs are cleaned hourly. Backups have their own retention policy and need equivalent access restrictions.

GitHub Actions does not need SMTP credentials. Keep them only in the protected server environment already used by Docker Compose. Existing server SSH secrets remain unchanged. Review and approve a release before deployment; do not expose `docker compose config` output because it expands secrets. `docker compose config --quiet` validates without printing them.

## Delivery behavior and idempotency

Business callbacks write fixed-template `EmailDelivery` rows inside their database transaction. Only after commit does the row enqueue `EmailDeliveryJob` with its numeric identifier. A unique database idempotency key prevents duplicate business events. Jobs claim a delivery under a row lock and release the database connection before network I/O.

Temporary SMTP busy/open-timeout/DNS errors use bounded exponential backoff, five attempts maximum. Permanent errors retain only the exception class. Read timeouts, connection interruptions and worker termination can have an uncertain outcome after SMTP acceptance; these are marked `uncertain` and **never automatically resent**. Inspect the provider logs before resolving them. Super Admin retry is allowed only for failed/deferred rows that were not already accepted by SMTP and are below five actual attempts and repeats eligibility checks. Queue-level duplicate execution cannot resend accepted or terminal rows.

`sent` means SMTP accepted the message. It does not mean a recipient received it. `delivered` comes only from an authenticated and correlated Mailtrap callback. No email bodies, passwords, reset tokens, private message text or SMTP response bodies are stored in delivery logs. Sensitive request parameters are filtered and Action Mailer rendered-body logging is disabled. Email categories and subjects are fixed server text. SMTP acceptance and confirmed delivery have separate counts and timestamps. Failure rates use attempted deliveries; the confirmation percentage uses accepted deliveries and remains incomplete when callbacks are missing.

Hard bounces/complaints suppress further sends to that address while their delivery records are retained. Provider unsubscribe blocks optional notifications without disabling account security mail. Mailtrap's provider suppression list remains authoritative; do not bypass it. Administrators should review bounce addresses with account owners through supported channels. No unrestricted suppression override endpoint is provided.

## Mailtrap webhooks

Configure the transactional stream and nishiohub.com domain to POST **JSON** to:

`https://api.nishiohub.com/api/v1/webhooks/mailtrap`

Set `MAILTRAP_WEBHOOK_SIGNING_SECRET` to the webhook's displayed signing secret. The endpoint checks `Mailtrap-Signature`: hexadecimal HMAC-SHA256 of the untouched request body using the secret as text, in constant time. Missing signatures are rejected. Secret rotation must update the server alongside Mailtrap. JSONL is deliberately not accepted; select JSON in the dashboard. Requests are bounded to 1 MB / 1,000 events; Mailtrap currently batches up to 500. A valid batch returns HTTP 200 after persisting recognized events, then the mailers queue processes them.

SMTP adds `X-MT-Category` and `X-MT-Custom-Variables` containing a delivery identifier and a server-derived correlation reference. Signed callbacks must match that reference, recipient, domain and stream before assigning Mailtrap's provider message ID. Follow-up events can correlate by that verified provider ID. Never infer delivery identity using only an address. Unknown events, open/click events and invalid/unrelated correlations are ignored without changing delivery status.

Supported states include delivery, bounce, soft bounce, spam/complaint, unsubscribe, suspension and reject. Event IDs prevent duplicates. Older ordinary events cannot undo later events; terminal complaints/bounces/suppression cannot be revived by a late delivery callback. Timestamp bounds and retained event IDs restrict replay. Worker interruption retries only the durable event ID, without saving the complete webhook body.

If your plan omits webhooks or strips the custom variables, SMTP acceptance still works but confirmed delivery analytics stay unavailable until correlation is verified. Do not label SMTP acceptance as confirmed delivery or manually associate a callback based only on the recipient.

## Supported business workflows

Existing models drive welcome, verification/resend, password reset/change, email change (old and new mailbox), activation/suspension, mentor application status, mentor assignment, booking creation/status/schedule changes, program enrollment/completion, event registration/cancellation, achievements, inquiry acknowledgments/internal notices and event-hosting decisions. Existing in-app notifications can produce a **generic** optional email that links back to their authorized platform location. Private message content remains in PostgreSQL and is never copied into email.

The reminder job uses confirmed bookings (one-hour window) and existing event registration reminder settings. It is opt-in, idempotent for the scheduled occurrence, skips past/cancelled activities and checks eligibility again immediately before delivery. Transactional event registration messages include public event title, date, time, location/format and registration status. Mentor/session emails deliberately omit participant names and private session content.

Workflow states absent from existing models are **not invented**. There is no independent school registration approval, verified guardian invitation/consent, program application approval state, mentor-under-review state or newsletter campaign engine in this change. Generic booking completion notifications support the existing session lifecycle; specialized feedback/onboarding campaign sequences require a supported business trigger before enabling them.

## Safeguarding and consent limits

The schema contains no verified guardian relationship, guardian mailbox verification or guardian consent record. Self-entered profile birth dates are not sufficient to authorize learner email campaigns. Therefore:

- Learners receive only essential, generic account and expressly requested transaction updates.
- Optional mail is eligible only for verified staff or approved mentor applicants with an adult birth date, and each topic defaults off until explicitly opted in.
- Learner optional email, guardian emails and marketing to all accounts remain disabled. No unsupervised adult-to-child email relay is created.
- Newsletters/promotional preferences cannot be enabled. No newsletter send endpoint exists, so no marketing unsubscribe mechanism is activated. Optional transactional notifications link to authenticated email preferences and can be turned off at any time.
- Safeguarding inquiry messages are never included in email. They are excluded from ordinary admin inquiry listings and update actions; only Super Admin accounts can review them in the secure platform. The Support inbox receives only a generic reference and secure platform link.
- Super Admin role access is the current restricted staff boundary. A dedicated safeguarding officer role, supervisor escalation rules, verified guardian permissions and narrower safeguarding audit policy should be designed before expanding this workflow.

## API endpoints and UI

| Endpoint | Access / behavior |
| --- | --- |
| `POST /api/v1/auth/forgot-password` | Generic account-enumeration-resistant response; hashed IP/account rate limits |
| `POST /api/v1/auth/reset-password` | Purpose-bound, expiring token; updates password, increments auth version and revokes refresh sessions |
| `POST /api/v1/auth/verify-email` | Explicit frontend confirmation; existing GET verification endpoint retained for compatibility |
| `POST /api/v1/auth/resend-verification` | Existing credential-based endpoint, or authenticated own-account request; rate limited and asynchronous |
| `GET/PATCH /api/v1/me/email-preferences` | Authenticated user's preferences; essential mail unaffected |
| `GET /api/v1/admin/communications` | Super Admin; filtered/paginated logs, actual analytics and non-secret runtime configuration |
| `GET /api/v1/admin/communications/templates` | Super Admin; fixed reviewed template definitions |
| `GET /api/v1/admin/communications/templates/:event` | Super Admin; safe HTML/text preview without account tokens or executable template editing |
| `POST /api/v1/admin/communications/test` | Super Admin; fixed message to own account only, three/hour |
| `POST /api/v1/admin/communications/:id/retry` | Super Admin; bounded retry of safely failed records, audited |
| `POST /api/v1/webhooks/mailtrap` | HMAC-authenticated provider callback, no browser credentials |

Existing public inquiry, mentor, enrollment, event and achievement endpoints remain in place. Contact categories add account assistance, school inquiry and restricted safeguarding. Existing inquiry IP rate limits remain enforced. A hidden website field is rejected if populated; add CAPTCHA only if monitored abuse justifies it.

Frontend routes: `/admin/communications`, `/email-preferences`, `/verify-email`, `/forgot-password`, `/reset-password`. The Super Admin sidebar and account Settings link to the appropriate pages. The communications UI includes loading skeletons, errors/retry, filters, paging, real charts, delivery details, safe retry and sandboxed fixed-template previews. Test email never accepts a recipient from the frontend. Reset and verification forms do not auto-consume tokens on page load and remove consumed tokens from history.

## Adding a communication

Add a fixed entry to `EmailCatalog`, selecting a contextual identity. Write an `EmailDelivery.record!` inside the existing business transaction with a stable operation key and the authorized user's primary account address. Let `after_create_commit` enqueue it. Do not include arbitrary subject/body content or user-entered recipient lists. Essential categories must be justified by an actual requested transaction; announcements and reminders must remain opt-in. Put shared HTML in `app/views/mail_components`; always provide a text version and HTTPS frontend links. Keep real tokens out of previews and logs.

Automated checks include Rails tests for sender/reply-to identities, HTML/text templates, token purpose/expiry/replay, duplicate queue processing, rollback, retries, ambiguous failure, verified consent gates, inquiry routing/redaction, role authorization and signed duplicate/out-of-order webhooks. React API contract tests live in `nishioHub-ui/tests/communications-api.test.mjs`. Run Rails with the test adapter and the test database; never point automated email tests at production.

## Troubleshooting

- **No email:** check configuration status, start `worker`, inspect its heartbeat and pending/failed rows. Missing credentials defer tracked deliveries instead of sending locally.
- **SMTP authentication error:** copy credentials from the same verified sending domain and environment; do not use mailbox login credentials or production tokens in Sandbox.
- **TLS connection error:** verify a STARTTLS port and server outbound network access; do not disable certificate verification.
- **Accepted but not delivered:** check Mailtrap logs/suppressions and webhook configuration. Acceptance alone is not delivery.
- **Webhook 401:** verify exact secret, header and untouched raw-body handling; do not log the secret or raw sensitive payload.
- **Uncertain send:** review Mailtrap's message log before considering another action. Automatic retry is intentionally disabled.
- **Preference disabled:** confirm verified staff/approved adult mentor eligibility; learner optional email needs a verified guardian workflow first.

No production email, DNS change or production deployment was performed during implementation. Manual Sandbox inbox/Gmail/Outlook/Apple Mail rendering and real Mailtrap delivery/DNS validation remain deployment acceptance checks.

## Implementation map

- `app/services/mail_identity.rb`, `email_catalog.rb`, `email_token.rb`: centralized identities, reviewed event definitions and expiring account links.
- `app/mailers/application_mailer.rb`, `communication_mailer.rb`, `platform_mailer.rb`; `app/views/layouts/mailer.*` and `app/views/mail_components/`: HTML/text branding, safe previews and existing mailer compatibility.
- `app/models/email_delivery.rb`, `email_preference.rb`, `email_request_limit.rb`, `email_webhook_event.rb`: transactional outbox, consent, hashed rate limits and durable webhook receipts.
- `app/jobs/email_delivery_job.rb`, `mailtrap_webhook_job.rb`, `email_maintenance_job.rb`, `email_reminders_job.rb`: bounded sends, signed delivery updates, recovery/retention and opt-in reminders.
- `app/controllers/api/v1/communications_controller.rb`, `email_preferences_controller.rb`, `mailtrap_webhooks_controller.rb`: management, self-service preferences and provider callbacks. Existing auth/inquiry/settings controllers retain their routes and role gates.
- Existing User, MentorApplication, Booking, MenteeProfile, ProgramMembership, EventRegistration, Event, LearningCertificate, GoalMilestone, AchievementAward, PublicInquiry and Notification callbacks connect supported business events.
- Migrations: `20261126000000_create_solid_queue.rb`, `20261126000100_create_email_communications.rb`, `20261126000200_track_email_webhook_processing.rb`, `20261126000300_index_email_operations.rb`. All are additive; they do not change mailbox or existing business records.
- UI: `src/pages/AdminCommunications.tsx`, `EmailPreferences.tsx`, `EmailAccount.tsx`; `src/lib/communications-api.ts`, `email-account-schema.ts`. Existing App routes, admin navigation, Contact, Login and Settings expose the new behavior using Tailwind and existing form/UI libraries.
- Operations: Docker worker, queue/recurring configuration, environment examples, deployment/rollback handling, documentation and CI tests. Runtime Compose validation requires current Docker Compose v2; the local machine's legacy Compose v1 rejects the pre-existing top-level project name. Static YAML/secret-isolation checks and the deployment-script tests were run locally.

## Validation performed

- Full Rails regression run: **534 tests, 5,050 assertions, no failures/errors**. After the final transport/callback race guard, the focused email suite also passed: **23 tests, 466 assertions, no failures/errors**.
- React: TypeScript checks, ESLint and Vite production build passed. The existing large-bundle warning remains; this change does not claim bundle optimization.
- Node contract checks passed for communications endpoints, safe test recipients, preference updates and account-form validation, including configured password lengths and UTF-8 password byte limits. Existing video-source checks also passed.
- Operations: **13 deployment/SSH configuration tests** passed; shell syntax and static Compose environment/worker checks passed. Solid Queue's development configuration and production worker/recurring schedule both validated without starting workers.
- Local and test database migrations were applied. No live SMTP delivery, provider account/DNS changes or production deployment occurred. A current Docker Compose v2 environment is still required for runtime image/service acceptance, followed by the manual Mailtrap Sandbox and email-client checks above.

## Mailtrap in the Integrations page

Mailtrap is available at `/admin/integrations` in the Communication category. Its **Manage** panel exposes actual SMTP configuration presence, environment, worker heartbeat, webhook-secret presence, queue counts and last acceptance/delivery timestamps. It never returns SMTP usernames, passwords, signing secrets or the encrypted configuration fingerprint. Email Delivery Logs link to the existing Super Admin Communications screen; operational integration logs remain available to authorized administrators.

**Check SMTP Connection** uses the same server configuration as Action Mailer, requires verified STARTTLS, and authenticates without sending mail. It is throttled to one check per 30 seconds. A changed configuration fingerprint invalidates the previous successful check. **Send Test to Me** queues the existing fixed branded test to the requesting administrator only, shares the three/hour limit with other email test screens, and records an audit/integration log. These actions require both `dashboard.read` and `system.manage`.

**Pause Sending** affects the actual email worker. Eligible queued messages are held as pending without consuming an SMTP attempt. **Resume Sending** schedules outbox recovery immediately; the recurring maintenance task also recovers held messages. Already in-flight SMTP requests may complete when sending is paused. **Disable Sending** clears dashboard-stored SMTP credentials and pauses delivery. Environment fallback values remain unchanged; sending stays paused until an administrator resumes it.

Super Admins can save Mailtrap SMTP host, STARTTLS port, username, password and an optional webhook signing secret in the Manage panel. Values are encrypted server-side, never returned to the browser, and blank saved fields retain their previous values. Saved SMTP settings take precedence over environment defaults. Each message resolves current settings without requiring a worker restart. Development/staging accept Sandbox SMTP only; production accepts the live transactional host. SMTP checks authenticate without sending. Other integrations retain their existing encrypted credential forms, connection checks, pause/resume, disconnect and logs; those checks verify access, and do not imply that unrelated payment/meeting/business workflows are implemented. The provider count now comes from the catalog, including Mailtrap.

New API: `POST /api/v1/admin/integrations/mailtrap/test-email`. Existing `check`, `status` and DELETE routes support Mailtrap safely. Apply migration `20261203000000_create_integration_definitions.rb` for the custom provider catalog.

Integration-page verification: the complete Rails suite passed with **544 tests and 5,128 assertions**, zero failures/errors. Frontend TypeScript, lint and production build passed, along with integration/communications API contract checks and 13 deployment tests. SMTP authentication tests use an isolated fake transport; the real connection check and own-address test are available in the Mailtrap panel for manual acceptance with configured credentials. No production email or deployment was performed.

## Contact-page messages and mailbox copies

Contact submissions are saved with a reference in the administrative inquiry inbox and queued for delivery to Info (general, partnerships, schools, mentorship, programs and events) or Support (technical/account/billing help and feedback). The ordinary staff email includes the sender's name, email, optional phone number, inquiry subject and message in HTML and plain text. HTML is escaped; Reply-To uses the validated visitor email while From remains an official NishioHub address. The visitor acknowledgment does not repeat their submitted message.

Safeguarding messages remain redacted from email and accessible only through the restricted platform workflow. Private platform chat bodies are unaffected and are not relayed through email.

Persistence occurs before background delivery so SMTP failures never discard a contact request. Delivery status and retry history live in the email outbox; complete contact content is stored only in PublicInquiry, rather than duplicated in email logs. The contact form reports that the message is saved and queued, not that recipient delivery has already been confirmed. The API and worker must have Mailtrap configured and sending enabled for live delivery.


## Admin contact management

Both Admin and Super Admin accounts with `system.manage` can open `/admin/inquiries` (also `/admin/contacts`). The workspace uses `/api/v1/admin/contact-inquiries` for search, category/status/priority/assignee/date filters, pagination, real statistics, CSV exports, and new inquiries. Record endpoints provide version-checked updates, notes, replies, restricted escalation, and private file uploads/downloads/removal. Existing event-hosting approval remains available at `/admin/request-reviews?id=INQUIRY_ID` through the Related tab.

Replies are saved as `InquiryEntry` records and queued in the email outbox in the same transaction, addressed only to the original inquiry sender. Stable client identifiers prevent duplicate replies on retry; delivery status is shown in Activity. Internal notes and staff files are never included in outgoing replies. The configured Mailtrap SMTP credentials and a running email worker are required to send queued mail. Incoming replies to the official mailbox are handled there; this workspace does not synchronize inbound mailbox messages.

Safeguarding inquiries and escalated records are visible only to Super Admins, excluded from CSV exports, and unavailable to ordinary email replies. Escalating permanently restricts the existing inquiry, its notes and files. The interface reports an unassessed concern rather than claiming a safeguarding clearance. Audit activity is retained separately from message bodies. New ordinary inquiries also use the public form's existing acknowledgment and official-inbox notification pipeline.

## Dashboard-managed integration catalog

Super Admins can register provider definitions in Integrations → Add Integration →
Register a Custom Integration. These entries, their credential-field definitions,
and configured secrets are persisted rather than added to the source catalog.
Custom providers require an installed connector before connection checks or
business workflows can run. No user-defined scripts or arbitrary network probes
are executed. The existing provider adapters retain their fixed service hosts.
Payment-provider writes and checks require Finance Gateway permission and an
adult administrator. No live payment-provider account was connected by this change.
