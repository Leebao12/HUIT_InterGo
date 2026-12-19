# Backend Architecture

## Runtime

Node.js + Express + TypeScript. The API and worker are separate process entrypoints over shared application/domain packages. PostgreSQL access uses Prisma ORM and Prisma Migrate; reviewed SQL migrations implement PostgreSQL-only indexes, exclusion constraints or triggers when Prisma schema cannot express them safely.

## Request pipeline

1. Correlation ID and safe structured logging.
2. Body-size/content-type limits and request throttling.
3. Firebase bearer token verification.
4. PostgreSQL user lookup and account-state guard.
5. Route schema validation and authorization policy.
6. Use case / transaction.
7. Consistent success or error envelope.

Routes are thin. Use cases own business transitions; repositories own persistence; policy functions own resource authorization. Avoid duplicating transition logic in controllers or Flutter.

The Firebase-authenticated registration route is the sole account-lookup exception: it verifies the Firebase ID token and creates the first PostgreSQL User/profile record for that UID. It accepts only CANDIDATE or RECRUITER, then uses the normal database-backed middleware on subsequent requests.

## Module boundaries

`auth`, `users`, `candidate-profile`, `companies`, `jobs`, `saved-jobs`, `applications`, `interviews`, `evaluations`, `conversations`, `notifications`, `reports`, `moderation`, `admin`, `files`, `audit`, `health`, `outbox`, and `scheduler`.

Cross-module state changes go through use cases and share one transaction where the baseline requires atomicity. Explicitly separate domain events from provider delivery.

## Persistence and transaction patterns

- PostgreSQL is the business source of truth. Database enum/text identifiers match `docs/business/enums.md`.
- Every state transition appends an immutable history row in the same transaction.
- Snapshot creation, file metadata and Application insertion are atomic from the business perspective; uploaded object cleanup is retryable if DB commit fails.
- Outbox rows are inserted in the same transaction as the triggering event.
- Use unique constraints for Candidate+Job Application and Conversation, and partial unique constraints for open reports and active Interviews.
- Multi-row state changes lock affected rows or use conditional updates to prevent races.

## Background work

An independently runnable scheduler processes due Job/Interview transitions and outbox work. It uses PostgreSQL advisory lock, stable ordering, per-row conditional transitions and bounded batches. Time-dependent business rules are covered by boundary-time tests; timestamps are UTC.

## Configuration

Fail startup for missing mandatory production integration configuration. Report-evidence upload limits are required in production because their business-approved values remain open. Local development may use explicitly labelled development defaults. See `docs/open-items.md` and `docs/adr/`.
