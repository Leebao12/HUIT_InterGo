# InternGo Implementation Plan

> Execution mode: implement this plan phase by phase in the current repository. Do not pause for ordinary reversible engineering choices. Stop only for a business-policy decision that blocks correct behavior and cannot be isolated behind configuration or an abstraction.

**Goal:** Build InternGo as a runnable Android-first Flutter MVP backed by an Express/TypeScript API and PostgreSQL, with the authentication, recruitment, interview, realtime, moderation, security, and release flows defined by the authoritative baseline.

**Architecture:** A modular backend owns business rules, authorization, persistence, storage access, scheduled work, and realtime delivery. Flutter is a role-aware client using REST and Socket.IO; Firebase supplies identity, FCM, and private object storage; Brevo delivers password-reset OTP email.

**Tech stack:** Flutter/Dart, Riverpod, GoRouter, Dio, Node.js, Express, TypeScript, Prisma ORM and Prisma Migrate, PostgreSQL/Neon, Firebase Auth/Admin/FCM/Storage, Socket.IO, Brevo, Render.

**Sources:** docs/reference/InternGo_TaiLieu_TrienKhai_Tu_A_Z_Nhom3_v1.0.pdf is the business and technical authority; docs/reference/InternGo.pdf is the visual authority where compatible; the two Nhom12 DOCX files are context only.

## Global constraints

- One account has exactly one role: CANDIDATE, RECRUITER, or ADMIN.
- Firebase identifies the caller; PostgreSQL and the backend determine role, status, ownership, and permission.
- The source-of-truth chain is Business Rules → Enums → ERD → API Contract → Backend → Flutter UI.
- Do not add a business state, role, permission, transition, retention period, file limit, or reason code unless the baseline supports it.
- Store private files in Firebase Storage without permanent public URLs; authorize every access through the backend.
- Candidate CV is one PDF, at most 5 MB; Application snapshots are immutable.
- Preserve the baseline's exact Job, Application, Interview, Report, and Moderation state names and transition guards.
- All user-facing application copy is Vietnamese; use the supplied design tokens, 48 dp touch targets, 390×844 primary frame, and 360×800 responsive check.
- Keep real credentials out of the repository. External integrations must fail clearly when required configuration is absent; do not fake production success.
- Business/policy OPEN items remain explicit in docs/open-items.md. Technical defaults are reversible and recorded in ADRs.

## Phase 0 — Requirements and design artifacts

**Files:** docs/business/*, docs/open-items.md, docs/decisions/conflicts.md, docs/architecture/*, docs/ui/*, docs/database/*, docs/api/*, docs/adr/*, docs/implementation-plan.md.

- [x] Inspect the complete reference set and record precedence, conflicts, and Figma access status.
- [x] Consolidate closed business rules and canonical enums.
- [x] Define state machines and authorization matrix from the baseline.
- [x] Create ERD v1 and schema notes without converting unresolved business choices into approved rules.
- [x] Define OpenAPI v1, stable error codes, pagination, and idempotency expectations.
- [x] Record reversible technical choices in ADRs.
- [x] Cross-check rules ↔ enums ↔ state machines ↔ authorization ↔ ERD ↔ API; record and fix inconsistencies in `docs/decisions/consistency-check.md`.

## Phase 1 — Repository foundation

### Task 1 — Foundation

- Create mobile/, backend/, database/, scripts/, and documentation support directories.
- Bootstrap Flutter with Riverpod, GoRouter, Dio, Material 3, the InternGo theme, and role-based route guards.
- Bootstrap a modular Express/TypeScript backend with validation, centralized errors, request IDs, safe structured logs, CORS, Helmet, and health/readiness endpoints.
- Add Prisma schema/migrations, seed entry point, and an optional local PostgreSQL development profile.
- Add environment validation and examples. Never require production credentials merely to import code.
- Add Firebase client/admin integration boundaries. Do not emulate successful production authentication.
- Add a Flutter diagnostic screen only for development so the client can call /api/health without inventing a product screen.
- Acceptance: backend starts; database readiness is reported accurately; Flutter can call the configured health endpoint; release configuration has no localhost default.

## Phase 2 — Authentication and account security

### Task 2 — Authentication

- Firebase email/password registration and login; immutable role selection; backend ID-token verification and PostgreSQL User mapping.
- Account status and role-based navigation; secure first-admin script and can_create_admin checks.
- Backend-managed OTP reset: six digits, five-minute expiry, five wrong attempts, 60-second resend interval, three requests/hour/email, configurable IP throttling, previous OTP invalidation, Firebase password update, session revocation.
- Acceptance: authorized account data is backend-derived; locked accounts lose API and Socket access; successful reset requires login again.

## Phase 3 — Candidate profile, Company, and private files

### Task 3 — Profile, Company, and files

- [x] Backend Candidate profile and Education/Experience/Skill/PersonalLink collections; completeness requires contact information plus at least one Education and one Skill.
- [x] One primary private CV PDF; validate PDF signature server-side and enforce the 5 MB cap.
- [x] Backend Recruiter Company CRUD; core Company fields are required and Candidate-facing responses omit private contacts.
- [x] Backend-authorized CV/avatar/Company-image upload and current-file streaming; CV removal deletes the active private object and metadata.
- [x] Flutter Candidate profile, Education/Experience/Skills/links, avatar/CV, and Recruiter Company forms.
- [x] Recruiter Company logo/cover upload controls use the existing private image upload and Company ownership APIs; server configuration remains authoritative for size.

## Phase 4 — Jobs and discovery

### Task 4 — Jobs and discovery

- [x] Backend Recruiter DRAFT create/edit, publish validation, pause/resume/close; system expiration for ACTIVE/PAUSED deadlines.
- [x] Backend Candidate search, detail, save/unsave, and visibility filtering over lifecycle, deadline, moderation, recruiter status, configured catalogs and valid Company.
- [x] Backend rule-based recommendation: at least one matching Skill, every supplied supported preference matches, exclude applied Jobs, newest first, explain reasons, no score or percentage.
- [x] Flutter Candidate discovery, recommendation, saved-list, and Job detail screens.
- [x] Flutter Recruiter Job draft editor and lifecycle controls; salary fields remain deferred under BIZ-07 because the business unit/period semantics are open.

## Phase 5 — Applications and immutable snapshots

### Task 5 — Applications and snapshots

- [x] Candidate Apply enforces one Candidate-Job Application, selects uploaded CV or generates a Vietnamese profile PDF, creates immutable profile/PDF snapshot, consent record per configuration, initial history, notification, and outbox event.
- [x] Idempotency-Key response replay; transaction rechecks and locks current public Job, Candidate account, and Company owner before commit.
- [x] Recruiter list/detail; first explicit detail open changes SUBMITTED to REVIEWING exactly once.
- [x] Candidate withdraw from SUBMITTED/REVIEWING with reason; direct HIRED/REJECTED from REVIEWING requires Evaluation for each completed Interview.
- [x] Flutter Apply, idempotent submission, Application list/detail, Candidate snapshot-profile preview, withdraw, Recruiter explicit-open/reject/hire.
- [x] Candidate/Recruiter in-app snapshot PDF viewer downloads over the authorized private-file route and renders pages with Android `PdfRenderer` (ADR-024).

## Phase 6 — Interviews and evaluation

### Task 6 — Interviews and evaluation

- [x] Backend Interview list/detail and schedule, confirm, reschedule request/accept, cancellation, proactive schedule change, attendance, Evaluation, and private-note APIs.
- [x] First schedule moves REVIEWING → INTERVIEW; completed attendance returns the Application to REVIEWING; same-round replacement after NOT_HELD preserves INTERVIEW.
- [x] PostgreSQL transaction advisory locks guard active-Interview uniqueness and half-open Candidate/Recruiter overlap checks; unresolved reschedule requests keep the old slot reserved.
- [x] Scheduler cancels PENDING_CONFIRMATION and unresolved RESCHEDULE_REQUESTED at scheduled start, writes history, and creates In-App/outbox notifications. CONFIRMED never auto-completes.
- [x] Evaluation has five integer 1–5 scores, arithmetic mean, no N/A, is available only after COMPLETED, and becomes immutable after submission.
- [x] Internal Recruiter notes are append-only versions, private to the current Company owner, and audited.
- [x] Flutter Interview list/detail/scheduling/confirm/reschedule/cancel/attendance/Evaluation/internal-note screens.
- [ ] Live PostgreSQL concurrency acceptance; the API and screens are implemented, but no Neon/PostgreSQL credentials are configured.
- Do not expose the unresolved reschedule-decline transition or invent a Recruiter reason taxonomy.

## Phase 7 — Chat and notifications

### Task 7 — Chat and notifications

- [x] Candidate-Job Conversation unique pair, first message before Apply, link after Apply, persisted text messages, idempotency, read markers/unread counts, stable cursor pagination, and ownership-checked Socket.IO authorization/delivery.
- [x] Enforce read-only behavior for terminal Applications, PAUSED/CLOSED/EXPIRED Jobs, HIDDEN Jobs, locked users, expired deadlines, and transferred Companies.
- [x] Persist In-App notifications; register/revoke Android device tokens; apply category push preferences; dispatch FCM through a leased, retryable outbox and revoke invalid tokens.
- [x] Flutter Candidate/Recruiter Chat and notification inbox/preferences screens.
- [ ] Live Firebase FCM and multi-session Socket.IO acceptance with configured provider credentials and PostgreSQL.

## Phase 8 — Reports and Admin

### Task 8 — Reports and Admin

- [x] Candidate report form/list with locked reason values, required description, optional image evidence, and one open report per Candidate-Job.
- [x] Admin report queue/detail, REVIEWING, RESOLVED/DISMISSED, required action on RESOLVED, Job hide, Recruiter lock, private evidence viewer with support reason, and audit-log screen.
- [x] Recruiter published moderation-notice list; never expose raw report, reporter identity or evidence to Recruiters.
- [x] Backend Company transfer and account lock/unlock endpoints with audit.
- [x] Admin read-only case-chat screen from a report detail, with a support-purpose prompt; message access remains capability-gated and audited.
- [ ] Admin Company-transfer and permission-management UI await an authorized discovery/list flow. Do not add capability delegation while BIZ-08 is open.

## Phase 9 — Seed, documentation, security, and QA

### Task 9 — QA and seed

- Deterministic non-sensitive seed for Candidate, Recruiter, Company, Jobs, Applications, Interviews, messages, notifications, and reports.
- Backend unit/integration tests, Flutter unit/widget tests, and end-to-end business flows from docs/testing.
- Review authorization, race protection, private file access, token revocation, log redaction, responsive layouts, large text, error states, and migration safety.

## Phase 10 — Deployment and Android release

### Task 10 — Deployment and release

- Configure separate development/staging/production environments for Neon, Firebase, Brevo, and Render.
- Run migrations and seed demo data through documented commands.
- Deploy API and scheduler worker; verify health/readiness.
- Build an Android release APK with environment-specific API configuration; verify it does not depend on localhost.
- Complete docs/deployment and docs/demo-script.md.

## Technical defaults recorded in ADRs

- Prisma ORM with Prisma Migrate (ADR-001).
- Separate scheduler worker with a database advisory lock and a local runner (ADR-002).
- Central page/pageSize pagination: default 20, maximum 100; cursor pagination for message history (ADR-003).
- Configurable IP throttle default of 10 requests per 15 minutes per IP for OTP request endpoints (ADR-004).
- Backend-proxied streaming for private files, avoiding a signed-URL TTL decision (ADR-005).
- Development-only evidence limits: up to 3 images, 5 MiB each, JPEG/PNG/WebP; production must explicitly set its values (ADR-006).
- Bounded Multer multipart parsing and signature checks (ADR-018); Firebase Admin Storage behind a replaceable private-object adapter (ADR-019).
- Android snapshot PDF pages render through a replaceable MethodChannel adapter using the platform renderer (ADR-024); the file is fetched through the existing bearer-authorized API.
- UTC storage; display and input in Asia/Ho_Chi_Minh unless a user-provided timezone is later supported (ADR-007).

## Review focus

- Double-submit and concurrent Apply: unique Candidate-Job plus transaction.
- Job visibility under HIDDEN, expired deadline, locked Recruiter, and invalid Company: centralized policy.
- Snapshot after profile edit or Company transfer: immutable content and current ownership authorization.
- Interview overlap and exact start-time expiry: half-open intervals and idempotent worker transitions.
- Unauthorized Chat/file/deep-link access after lock or transfer: re-fetch backend policy at every operation.
- Open retention/evidence/reason policies: no automatic purge and no unapproved enum/state.

## Execution notes

- Implement vertical slices; keep schema, API, business services, and Flutter contracts synchronized.
- Run formatter, static analysis, builds, tests, migrations, and relevant flows at each phase.
- Record Completed, Tests passed, Known issues, Open external setup, and Next phase in docs/progress.md after every phase.
- The final acceptance checklist is in docs/deployment/android-release.md and the authoritative release checklist.
