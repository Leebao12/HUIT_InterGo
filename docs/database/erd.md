# InternGo ERD v1

Status: design baseline for API/Foundation implementation. PostgreSQL is authoritative. All entity identifiers are UUID unless noted; timestamps are UTC `timestamptz`. Database states follow `docs/business/enums.md`.

```mermaid
erDiagram
  USER ||--o| CANDIDATE_PROFILE : has
  USER ||--o{ RECRUITER_COMPANY : manages
  COMPANY ||--o{ RECRUITER_COMPANY : ownership_history
  COMPANY ||--o{ JOB : publishes
  JOB ||--o{ JOB_STATUS_HISTORY : transitions
  JOB ||--o{ JOB_MODERATION_HISTORY : moderation
  JOB ||--o{ JOB_SKILL : requires
  SKILL ||--o{ JOB_SKILL : tagged
  CANDIDATE_PROFILE ||--o{ CANDIDATE_SKILL : has
  SKILL ||--o{ CANDIDATE_SKILL : selected
  CANDIDATE_PROFILE ||--o{ EDUCATION : records
  CANDIDATE_PROFILE ||--o{ EXPERIENCE : records
  CANDIDATE_PROFILE ||--o{ PERSONAL_LINK : lists
  USER ||--o{ STORED_FILE : owns
  CANDIDATE_PROFILE o|--o{ STORED_FILE : avatar_cv
  COMPANY o|--o{ STORED_FILE : logo_cover
  APPLICATION_SNAPSHOT ||--|| STORED_FILE : document
  CANDIDATE_PROFILE ||--o{ SAVED_JOB : saves
  JOB ||--o{ SAVED_JOB : saved
  CANDIDATE_PROFILE ||--o{ APPLICATION : submits
  JOB ||--o{ APPLICATION : receives
  APPLICATION ||--|| APPLICATION_SNAPSHOT : freezes
  APPLICATION ||--o| APPLICATION_CONSENT_RECORD : consent_if_configured
  APPLICATION ||--o{ APPLICATION_STATUS_HISTORY : transitions
  APPLICATION ||--o{ INTERVIEW : schedules
  INTERVIEW ||--o{ INTERVIEW_HISTORY : transitions
  INTERVIEW ||--o| INTERVIEW_EVALUATION : evaluates
  INTERVIEW ||--o{ INTERVIEW_INTERNAL_NOTE : notes
  CANDIDATE_PROFILE ||--o{ CONVERSATION : participates
  JOB ||--o{ CONVERSATION : relates
  APPLICATION o|--o| CONVERSATION : optionally_links
  CONVERSATION ||--o{ CHAT_MESSAGE : contains
  CONVERSATION ||--o{ CONVERSATION_READ_STATE : read_markers
  USER ||--o{ CONVERSATION_READ_STATE : reads
  USER ||--o{ NOTIFICATION : receives
  USER ||--o{ DEVICE_TOKEN : registers
  USER ||--o{ JOB_REPORT : submits
  JOB ||--o{ JOB_REPORT : reported
  JOB_REPORT ||--o{ REPORT_EVIDENCE : attaches
  STORED_FILE ||--o| REPORT_EVIDENCE : evidence_file
  JOB_REPORT ||--o{ MODERATION_ACTION : resolves
  JOB_REPORT ||--o{ JOB_REPORT_HISTORY : transitions
  USER ||--o{ ACCOUNT_STATUS_HISTORY : status_changes
  USER ||--o{ AUDIT_LOG : acts
  USER ||--o{ OUTBOX_EVENT : triggers
  USER ||--o{ OTP_CHALLENGE : requests
  USER ||--o{ ADMIN_PERMISSION : granted
```

## Relationship rules

- One User has one role. Candidate-only profile is one-to-one with User; Recruiter Company management is represented by a current/history assignment rather than role duplication.
- A Company has one current managing Recruiter. `recruiter_company` keeps transfer history; at most one current row per Company.
- A Candidate may have one Application per Job identity for all time, including after withdrawal. Application and Conversation uniqueness are database enforced.
- Every Application has exactly one immutable Snapshot. Snapshot references a distinct immutable `APPLICATION_SNAPSHOT` PDF object: copy the selected primary CV or generate a PDF from the electronic profile. It never aliases the mutable primary-CV reference.
- Job lifecycle, Job moderation, Report status and account access changes retain append-only transition history; sensitive Admin operations also create an AuditLog in the same transaction.
- A Conversation is unique per Candidate+Job and can exist before Apply. `application_id` is nullable and linked when Apply occurs.
- Only one active Interview per Application. Candidate and Recruiter schedule overlap is prohibited for active intervals; intervals are half-open `[start,end)`. Reschedule quota is counted across Interview history rows by Application+round, including same-round replacements.
- At most one SUBMITTED/REVIEWING JobReport per Candidate+Job. RESOLVED/DISMISSED reports remain for history pending retention policy.
- `outbox_event` is durable integration delivery work. `audit_log`, histories and submitted snapshots are not deleted by automated jobs while retention policy remains open.

## Database-only safeguards

Use unique/FK/check constraints for identity uniqueness, non-negative salary bounds when supplied, positive interview interval, scores 1–5, sequence/round limits and immutable ownership links. Use PostgreSQL partial unique indexes for current Company manager, open reports and active Interviews. Use a reviewed SQL migration with `btree_gist` exclusion constraint for active Interview time overlap if it proves compatible with expected deployment permissions; otherwise implement a serializable/locked overlap check with concurrency tests. Never rely only on client validation.

## Open items that affect schema

- Job type/work mode and salary catalogs remain configurable text identifiers and nullable fields until BIZ-07 closes.
- Interview mode remains a nullable configurable text identifier until BIZ-13 closes; per-mode location/link validation is not frozen.
- Retention/deletion is open; no permanent-deletion schema or purge scheduling is introduced.
- Evidence count/size/content limits remain configuration values; evidence rows do not encode an approved cap.
- Profile percentage is not stored; calculate only the closed completeness boolean until BIZ-06 closes.
