# Database Schema Notes v1

This is the relational contract companion to `erd.md`. Naming is snake_case; Prisma model names may be PascalCase with explicit `@@map`. IDs are UUID. Tables store business data only; no authentication password, OTP plaintext, Firebase ID token, or file bytes.

## Identity and profile

| Table | Important columns and constraints |
| --- | --- |
| `users` | `id`, unique `firebase_uid`, unique normalized `email`, `display_name`, `role`, `status`, `created_at`, `updated_at`. Role/status from canonical enums. `display_name` is the verified account name captured at registration; Candidate profile keeps its own editable name field. |
| `candidate_profiles` | `user_id` PK/FK, name/contact fields, optional introduction, desired industry/education/location/JobType preference identifiers, avatar file, and primary CV `stored_file_id`; completeness is derived. Preference catalogs remain open. |
| `educations` | `id`, `candidate_user_id`, nullable institution/program/degree/start/end/description; at least one row participates in completeness. |
| `experiences` | `id`, `candidate_user_id`, optional organization/title/start/end/description; optional for completeness. |
| `skills` | `id`, normalized unique `name`; catalog seeded/configured by application, not a permission/business enum. |
| `candidate_skills` | composite unique `(candidate_user_id, skill_id)`. |
| `personal_links` | `id`, candidate FK, label and URL; optional. |
| `stored_files` | `id`, owner user, `purpose`, private `object_path` unique, validated media type, byte size, checksum, timestamps. Only successfully persisted objects have rows; object path is never public. |

## Company and Job

| Table | Important columns and constraints |
| --- | --- |
| `companies` | `id`, name, industry, description, address, contact email/phone required for publish-ready state; optional website/tax code/logo/cover. Cover is UI-handoff presentation data and is never a publish guard. Company-size catalog remains BIZ-09 OPEN and is not persisted in v1 schema. |
| `recruiter_companies` | `id`, `company_id`, `recruiter_user_id`, `started_at`, nullable `ended_at`, transfer audit link; partial unique current assignment per Company. |
| `jobs` | `id`, Company FK, title/description/requirements, optional benefits, configurable nullable `education_requirement_key`, `job_type_key` and `work_mode_key` text, location, nullable salary range/period identifiers, application deadline, `status`, `moderation_status`, timestamps. Lifecycle and moderation are separate. Education catalog/normalization is BIZ-09 OPEN; opening count, experience requirement and work schedule are not persisted in v1. |
| `job_status_history` | Job FK, from/to lifecycle status, actor type/user, occurred time; append-only and committed with transition. |
| `job_moderation_history` | Job FK, from/to NORMAL/HIDDEN, Admin actor, moderation reason/detail, audit link, occurred time; append-only. |
| `job_skills` | composite unique `(job_id, skill_id)`. Publish requires ≥1. |
| `saved_jobs` | candidate + Job unique; timestamps. |

## Application and interview

| Table | Important columns and constraints |
| --- | --- |
| `applications` | `id`, candidate, Job, unique `(candidate_user_id, job_id)`, status, submitted timestamp, idempotency key scoped to actor, nullable terminal reason code/detail. |
| `application_snapshots` | one-to-one unique `application_id`, immutable JSON of the complete Candidate Profile at submission (contact, optional profile fields, and Education/Experience/Skill/Link collections) plus `stored_file_id` with purpose `APPLICATION_SNAPSHOT` and content hash. File is a distinct immutable copy of selected CV or a generated electronic-profile PDF; exclude tokens, passwords, Firebase credentials, unrelated account/security settings. |
| `application_consent_records` | Optional/config-gated v1 record of accepted share-consent text version, actor, target Company and timestamp. Requirement/copy are BIZ-12 OPEN; this table does not establish legal approval and must not be treated as mandatory policy unless configured. |
| `application_status_history` | Application FK, from/to status, actor type/user, reason code/detail, occurred time; append-only. |
| `interviews` | Application FK, round, scheduled start/end, nullable proposed reschedule start/end, status, nullable configurable `mode_key`, optional location/link text, created/updated timestamps. Mode catalog and per-mode required fields remain BIZ-13 OPEN. Check `end > start`; only PENDING_CONFIRMATION, CONFIRMED and RESCHEDULE_REQUESTED are active; only one active Interview per Application. |
| `interview_history` | Interview FK, Application FK and round snapshot for aggregate quota queries, from/to status, actor type/user, reason code/detail, old/proposed times, occurred time; append-only. Count Candidate request events across every Interview record in the same Application+round so a same-round replacement does not reset the quota. |
| `interview_evaluations` | one-to-one Interview FK, exactly five integer scores 1–5 for professional knowledge/skills, communication, problem solving, attitude/professionalism, and position fit; derived numeric mean, submitted by/time; immutable after insert. |
| `interview_internal_notes` | Interview FK, logical `note_id`, version, recruiter user, private text, created time; unique `(note_id, version)` with append-only versions. Current Company owner may add/update via compare-and-write version; Candidate and generic Admin are denied. |

## Chat and notification

| Table | Important columns and constraints |
| --- | --- |
| `conversations` | candidate + Job unique; nullable Application FK unique when set; created/updated time. |
| `chat_messages` | Conversation FK, sender User, text body, sent time, client idempotency key unique per sender; edits/deletes are not part of v1 contract. |
| `conversation_read_states` | Conversation FK + participant User unique, `last_read_message_id`, `last_read_at`; unread is derived from messages after the caller's marker. |
| `notifications` | recipient User, technical category, event key, safe display text, opaque resource type/id, read time, created time. LOCKED/DISABLED recipients cannot read; retention is open. |
| `notification_preferences` | one row per User and category; push-enabled flag. In-App retention/delivery does not depend on push preference. |
| `device_tokens` | user, unique token hash/token, platform, revoked/last-seen timestamps; only active tokens receive push. |

## Report, moderation, security operations

| Table | Important columns and constraints |
| --- | --- |
| `job_reports` | candidate reporter, Job, reason code, required description, status, resolution metadata; partial unique open `(candidate_user_id, job_id)`. |
| `job_report_history` | Report FK, from/to Report status, actor type/user, reason/detail, occurred time; append-only. RESOLVED/DISMISSED transition is committed with action/audit records. |
| `report_evidence` | JobReport FK, private `stored_file_id`, media metadata, created time. Limits are runtime configuration while policy remains open. |
| `moderation_actions` | JobReport/Job/Recruiter target, action code, moderation reason/detail, actor Admin, published-decision fields and timestamp. RESOLVED needs ≥1 action. |
| `admin_permissions` | Admin User, capability code, grantor, granted/revoked time and reason. A partial unique index permits at most one active grant per Admin and capability; unknown capabilities deny by default. |
| `account_status_history` | User FK, from/to account status, actor type/user, reason and occurred time; append-only with session revocation effects. |
| `audit_logs` | actor, action, resource type/id, reason/case, safe JSON metadata, request ID, timestamp. Append-only to runtime role. |
| `otp_challenges` | user/email, hashed six-digit value, purpose, issued/expiry/resend/attempt counters, consumed/invalidated times, IP hash/rate bucket metadata. No plaintext OTP. |
| `outbox_events` | event type/version, aggregate reference, safe payload, created/available/delivered timestamps, attempts and last safe error code. |
| `idempotency_records` | actor, operation, key, request hash, response reference/status and expiry; TTL is operational replay protection, not business-data retention. |

## Types and indexing

- State identifiers: PostgreSQL enum or constrained text aligned to the API values. Configurable JobType/WorkMode remain text, not closed enums.
- Use `numeric(3,2)` for Evaluation mean and salary numeric precision selected without implying currency/period semantics; currency/period remain explicit nullable identifiers pending BIZ-07.
- Index foreign keys used by authorization queries, `jobs(status, moderation_status, deadline)`, candidate/job uniqueness lookups, interview schedule ranges, conversation message cursor `(conversation_id, created_at, id)`, notification inbox `(user_id, created_at)`, and outbox pending work.
- Use soft state/void metadata only where explicitly needed; do not add a general “deleted” business state.
- Timestamps are `timestamptz`; API uses ISO 8601 UTC. App displays Asia/Ho_Chi_Minh.

## Migration policy

Prisma Migrate owns versioned migrations. PostgreSQL-specific partial indexes, triggers or range constraints are reviewed SQL migration statements and are checked into the same migration history. Migrations are additive where feasible; destructive changes require data-preservation analysis and must not encode unresolved retention policy.
