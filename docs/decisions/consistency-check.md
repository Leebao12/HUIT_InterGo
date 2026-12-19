# Phase 0 Consistency Check

Status: **PASS — Phase 0 baseline reconciled; implementation cross-checks continue by phase.**

Reviewed on 2026-10-07 against the implementation baseline PDF, the UI handoff PDF, all older academic context documents, the OpenAPI contract, and every required Phase 0 artifact. The implementation baseline controls business behavior; UI-only fields and legal-policy choices remain open where the baseline is silent.

## Cross-document checks

| Check | Result | Reconciliation |
| --- | --- | --- |
| Business Rules ↔ Enums | PASS | Every closed role, account, Job, Application, Interview, Report, reason, moderation and Evaluation value is represented in `business/enums.md`. JobType, WorkMode, salary, Interview mode, profile percentage and proactive-change reason policy remain explicitly unfrozen. |
| Enums ↔ State Machines | PASS | Job, moderation, Application, Interview, Report and Account transitions use the canonical status names. Terminal statuses and the hidden orthogonal moderation state are identified. No reschedule-decline or additional business state was added. |
| Authorization Matrix ↔ API | PASS | Protected operations declare allowed roles. Ownership, current Company assignment, account state, HIDDEN behavior and Admin support/case gates are described on the resource routes. Sensitive Admin reads require a support reason and audit; case Chat is read-only and capability-gated. |
| ERD/Schema ↔ Business Rules | PASS | Unique Candidate+Job Application and Conversation pairs, immutable Application/Profile/PDF snapshot, Company ownership history, transition/audit history, one active Interview, overlap/quota constraints, report uniqueness and private-file authorization are represented. Retention remains non-destructive and open. |
| API ↔ ERD/State Machines | PASS | Mutations map to explicit transitions and persistent records. `POST /applications/{id}/open` makes the first detail-open transition intentional; read/list/prefetch requests do not mutate. The first Chat message creates the Conversation atomically. Evaluation fields match the five closed criteria. |
| UI handoff ↔ baseline | PASS with conflicts recorded | Baseline wins over handoff-only role/password/reason/state rules. Missing Admin and Interview screens are included in the screen map. Salary filtering, Apply note, Terms/Privacy enforcement and mode-specific Interview validation remain deferred/open. |
| Technical OPEN items ↔ ADRs | PASS | Every TECH-01..TECH-24 item has a corresponding ADR. The ADR choices remain replaceable without changing business semantics. |

## Conflicts and fixes

All identified source conflicts are recorded as CON-01..CON-14 in `docs/decisions/conflicts.md`. The conflicts are resolved by source precedence or are still open business/legal decisions; none has been silently promoted to a closed rule.

During cross-check, the API contract was corrected to:

- Preserve three roles from the baseline even though the UI cover describes two.
- Use the baseline password minimum without the UI's unsupported complexity rule.
- Keep the authoritative report reason values and include PAUSED/RESUME controls.
- Separate Job lifecycle from moderation.
- Use the exact five Evaluation criteria and immutable submitted Evaluation.
- Require explicit `POST /applications/{applicationId}/open` for the first-view transition.
- Create a Candidate+Job Conversation only with the first message, not when opening an empty thread.
- Keep Company contact fields out of the Candidate-facing Company view.
- Copy the selected mutable primary CV into a distinct immutable Application-snapshot file.
- Keep proactive Interview-change reason fields optional and scope them to the schedule-change operation.
- Keep Interview mode and mode-specific location/link requirements configurable/open.
- Defer handoff-only Apply note and legal registration acceptance until policy and copy are approved.

## Open-policy boundary

Business/policy items BIZ-01..BIZ-16 remain listed in `docs/open-items.md`. They do not block work outside the affected behavior. Implementations must use the documented configurable/development-only handling and must not describe a temporary default as approved policy. BIZ-12 is runtime-configurable: development uses the labelled `DEVELOPMENT_UNAPPROVED` consent version, while production must explicitly configure mode and, when REQUIRED, a version identifier. This is not legal approval. No new reason taxonomy, reschedule-decline transition, permission delegation path, or Job edit lifecycle rule is approved by this review.

## OpenAPI structural validation

`docs/api/openapi.yaml` parsed as OpenAPI 3.1.0 with 69 paths and 88 schemas after adding Chat detail, notification preference, and Recruiter moderation-notice contract schemas. Application projections add the current public Job title and Company name as list labels; they do not change the immutable Candidate/PDF snapshot. Nineteen closed/derived API enum schemas match the documented canonical values exactly. Salary currency was removed from the API because no v1 persistence field or approved business semantics exist (CON-14).

Route review also passed: every protected operation declares `x-allowed-roles`, and every Admin support-purpose operation declares its reason query parameter. All required Phase 0 files exist, and BIZ-01..16/TECH-01..24 are recorded with technical ADR links resolving. These are design-contract checks; runtime enforcement is validated during implementation and testing.

## Implementation cross-check — profile, Company, and Job API

- Candidate profile completeness uses the closed predicate: contact information, at least one Education and at least one Skill. The response uses the account email as contact email when no separate contact email is set; it returns private CV metadata only, never an object path.
- Company API uses current Recruiter ownership. Candidate views include only public Company fields and require an eligible public Job; Recruiter contact email, phone and tax code are omitted.
- Job publish guards require valid Company data, title, description, requirements, configured JobType/WorkMode, location, a future deadline and at least one Skill. Salary remains optional.
- Public Job filtering also checks ACTIVE/NORMAL state, future deadline, required Job content, current active Recruiter ownership and configured catalogs. Pause/resume/close write status history transactionally.
- Job edit states and recommendation location normalization are explicitly configuration-gated under BIZ-16 and BIZ-09. Development defaults do not become production policy.
- Apply and file routes reuse the centralized public-Job predicate. Apply creates only the database `ApplicationSnapshot`/`StoredFile` records plus separate private PDF bytes; API responses never include `objectPath`. The snapshot metadata response maps the schema fields to the declared `id/source/capturedAt/profile/document/contentHash` contract.
- Current-company Recruiter ownership, Job eligibility, and Candidate/Recruiter account status are rechecked inside the Apply transaction under row locks. Application status history, notification, outbox event, consent record (only when configured REQUIRED), and idempotency response commit together.
- File routes validate PDF/JPEG/PNG signatures, persist private object metadata, and authorize streaming from current profile, Company or Application relationships. Admin snapshot-file reads require a reason and write an audit record.
- Backend build passed and the current suite passed 104/104 tests. The migration verifier previously applied the unchanged schema in PGlite with 39 tables. PostgreSQL/Neon, Firebase, Brevo and Firebase Storage live acceptance remains pending configuration.

## Phase 6 implementation cross-check — Interviews and Evaluation

- Backend routes preserve the baseline's six Interview statuses and explicitly supported transitions. No reschedule-decline transition or new status was added; BIZ-03 and BIZ-04 remain open.
- First scheduling and completion write the Application transition, Interview transition, history, In-App notification, and outbox event within the same PostgreSQL transaction.
- Schedule writes use sorted transaction advisory locks, then reload resource state/current Company ownership and check half-open `[start,end)` overlaps. Candidate reschedule requests leave the existing slot in place; acceptance rechecks and replaces it, then awaits Candidate confirmation.
- Scheduler system cancellation at scheduled start records the original/proposed schedule, notifies the Candidate and current Recruiter, and leaves the Application in INTERVIEW. CONFIRMED remains overdue until attendance is recorded.
- Evaluation is five integer scores from 1–5, derives the mean, is restricted to COMPLETED Interviews, and cannot be changed after submission. Candidate access is denied; authorized Admin reads require a support reason and audit.
- Internal Interview notes are excluded from Candidate and Admin detail responses, use append-only versions, and resolve current Recruiter access from the Company relationship.
- `InterviewView` returns the open configurable `modeKey`, and its initial history permits `fromStatus: null`. `GET /v1/interviews` uses the shared `{page,pageSize,total}` metadata envelope.
- The only selected technical default is recorded in ADR-020; the schedule-decline outcome, proactive-change reason taxonomy, and mode-specific validation remain OPEN as recorded in BIZ-03, BIZ-04 and BIZ-13.

## Remaining source-access note

The linked Figma file was inaccessible in this environment. The supplied local UI handoff PDF was inspected and is sufficient to proceed. This is not an implementation blocker.

## Phase 7 implementation cross-check — Chat and notifications

- Flutter Chat uses the REST contract as durable state, sends each message with an idempotency key, authorizes Socket.IO subscriptions per conversation, and refetches on reconnect. Candidate and Recruiter routes share the server-side ownership checks.
- Notification screens display the user's inbox, persist category Push preferences, and request/register an FCM token only after the user opens notification settings. Provider setup failures are surfaced without making the inbox unusable.
- Backend Chat, notification, FCM outbox and Application-link flows pass in the 104-test suite; Flutter analyzer is clean and 39 Flutter tests pass.
- Live Socket.IO/FCM acceptance remains blocked on configured PostgreSQL and Firebase credentials; Android APK rebuild remains blocked before compilation by the host's Gradle/JVM loopback failure.

## Phase 5 implementation cross-check — Applications and snapshots

- Candidate Apply uses the selected `PRIMARY_CV` or `ELECTRONIC_PROFILE`, passes an `Idempotency-Key`, and never infers consent: the Candidate explicitly controls the submitted boolean. Current checkbox copy is marked temporary and unapproved under BIZ-12.
- Candidate and Recruiter Application lists receive current Job and public Company labels. Candidate/Recruiter details display the captured profile and open the immutable PDF through the existing private-file authorization route; Android renders one page at a time.
- Recruiter detail calls `POST /open` only when the user opens the detail route. It does not call `/open` from list rendering or prefetch. HIRED/REJECTED, withdrawal, reason codes, and Evaluation guards match the state machine.
- Backend now passes 104/104 tests; Flutter Apply repository tests verify the idempotency header and Firebase bearer token.

## Phase 8 implementation cross-check — Reports and Admin

- Candidate evidence selection is limited by file type in the picker, while file count and size remain backend-configured under BIZ-02; the client does not claim deployment limits as approved policy.
- Admin evidence uses the authorized binary file endpoint with a required support reason; the backend records the evidence-read audit. Recruiters only receive the published moderation notice projection.
- Admin report resolution supports only baseline WARNING/HIDE_JOB/LOCK_RECRUITER actions. No reschedule-decline, extra role, or new capability delegation was added.
- Admin read-only case-chat UI is implemented from report detail and still requires `CAN_READ_CASE_CHAT`, a support reason, and audit. Company-transfer and permission-management UI remains pending a usable authorized discovery flow. BIZ-08 still controls capability delegation; Admin role alone is not sufficient.
- Company logo/cover upload reuses the existing file-purpose and current-Recruiter ownership checks. The snapshot PDF viewer downloads through `/v1/files/{fileId}` and uses Android's platform renderer; neither path changes business state or file authorization.
- Flutter analyzer is clean and 39/39 tests pass; backend build and 104/104 tests pass. Live provider/database acceptance remains pending configured services.
