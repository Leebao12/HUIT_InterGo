# Test Plan

## Test layers

| Layer | Scope | Required environment |
| --- | --- | --- |
| Backend unit | State guards, authorization predicates, OTP rules, recommendation matching, serialization/error mapping | Vitest; provider adapters faked. |
| Backend integration | REST auth boundary, transaction/history/outbox behavior, uniqueness, concurrency and database constraints | Disposable PostgreSQL; never SQLite or an in-memory substitute for Postgres behavior. |
| Flutter unit/widget | DTO mapping, repositories, role-aware routing, form states, error-code mapping, responsive/accessibility basics | `flutter_test`; mocktail for adapter seams. |
| End-to-end | Candidate → Recruiter → Interview → Chat → Report/Admin flow and lock/transfer revocation | Staging integrations/test accounts; real Firebase/Neon only in isolated non-production environment. |
| Release verification | Android release build, backend health/readiness, migration, environment URL, private file/access smoke checks | Staging; no secret values in logs/artifacts. |

## Mandatory invariants

- Apply race: concurrent duplicate submissions yield one Application and one immutable Snapshot.
- First explicit Recruiter Application detail fetch changes SUBMITTED→REVIEWING exactly once; list/prefetch does not.
- Completed Interview blocks final Hire/Reject until Evaluation exists; Evaluation scores are five exact dimensions, integers 1–5, mean arithmetic and immutable.
- Candidate/Recruiter active Interviews do not overlap; touching interval endpoints are allowed by half-open `[start,end)` semantics.
- Pending/unresolved reschedule transitions cancel at scheduled start; confirmed events do not auto-complete after end.
- Open Report uniqueness is enforced under concurrency; RESOLVED requires at least one action.
- Job lifecycle and moderation are orthogonal; restoring HIDDEN never reopens CLOSED/EXPIRED or past-deadline Jobs.
- Authorization rechecks status/owner/capability on file fetch, Chat join/send, deep link, Company transfer and account lock.
- Application snapshot remains unchanged after profile/CV/Company updates.
- No credentials/OTP/private file content in logs, error responses, push payloads or Chat events.
- Production refuses to start report upload when policy configuration is missing; no automated data purge runs while retention is OPEN.

## Quality gates

For each vertical slice: formatter, static analysis, unit tests, relevant PostgreSQL integration tests, mobile build/widget tests, and documented manual flow. Run platform/build commands only where SDK/environment is installed. Record unavailable external integrations as unverified rather than passing.
