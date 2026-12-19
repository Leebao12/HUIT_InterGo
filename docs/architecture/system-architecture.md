# System Architecture

## Scope and status

This is the v1 logical architecture derived from `docs/reference/InternGo_TaiLieu_TrienKhai_Tu_A_Z_Nhom3_v1.0.pdf` and the UI handoff. Business rules and access controls are canonical in `docs/business/`; this document describes component boundaries, not new policy.

## Context

```mermaid
flowchart LR
  C[Flutter Android app\nCandidate / Recruiter / Admin] -->|HTTPS REST + Firebase ID token| API[Node.js / Express API\nNorthflank Free]
  C <-->|Socket.IO over TLS\nFirebase ID token| RT[Realtime gateway\nchat:message / read / recall]
  API --> DB[(PostgreSQL / Supabase)]
  RT --> DB
  API --> AUTH[Firebase Authentication]
  WK --> FCM[Firebase Cloud Messaging]
  API --> FS[Private Supabase Storage\ninterngo-private]
  API --> MAIL[Brevo transactional email]
  WK[Scheduler & Outbox worker\nin-process] --> DB
  WK --> API
```

## Components

| Component | Responsibility | Trust boundary |
| --- | --- | --- |
| Flutter app | Android UX, local form validation, Firebase sign-in, REST and Socket.IO clients, FCM token registration | Client input is untrusted; UI visibility is never authorization. |
| Firebase Authentication | Verify identity and manage password/reset completion and refresh-session revocation | Firebase ID tokens are verified server-side; Firebase UID maps to one PostgreSQL User. |
| Express API | Authentication middleware, authorization, validation, business transactions, REST contract, private-file proxy | Sole policy enforcement point for client requests. |
| Realtime gateway | Authenticated Socket.IO connections (`websocket` + `polling`), user-scoped delivery (`chat:message`, `chat:message_updated`, `chat:read`), reply/recall/delete-for-me support | Rechecks account state at connect and Conversation access before opening history. Rooms are server-owned User IDs, not client-selected Conversation IDs. |
| PostgreSQL | Durable business records, histories, snapshots, permissions, outbox, idempotency and constraints | Source of truth for roles, account state and resource state (hosted on Supabase). |
| Supabase Storage | Private object storage (`interngo-private`) for CVs, generated snapshots, evidence and images | No public-read objects; object paths are opaque and server-controlled via `PrivateObjectStore`. |
| File service | Bounded multipart parsing, signature validation, metadata transactions, current-relationship authorization, and backend streaming over `PrivateObjectStore` | Upload IDs and object paths are not access tokens; every read rechecks PostgreSQL. |
| Snapshot renderer | PDFKit plus the bundled OFL Be Vietnam Pro font generates the electronic-profile PDF before immutable storage | The stored profile JSON and PDF bytes are captured once at Apply; later profile/CV edits do not alter them. |
| Firebase Cloud Messaging | Push transport to registered devices | Push is best effort and contains no sensitive resource data. |
| Brevo | Deliver password-reset OTP email | OTP verification and throttling remain backend-managed. |
| Scheduler/outbox worker | Job expiration, unresolved Interview expiry, and leased outbox delivery for category-gated FCM | Idempotent DB transitions and bounded outbox retry coordinated with advisory locks. |

## Request and data flow

1. The app signs in with Firebase Authentication and sends the ID token to the API.
2. The API verifies the token, resolves `firebase_uid`, then checks account state, role, ownership, resource state and capabilities against PostgreSQL.
3. A business mutation validates the transition and commits the resource, history, audit (when required), and outbox event in one transaction.
4. After a Chat message commits, the API emits a best-effort Socket.IO event to active sender/current-recipient User rooms. The worker claims the durable outbox and dispatches category-enabled FCM after rechecking account, preference, and device state; a provider failure does not roll back the message.
5. Private file upload/download uses backend authorization and private storage paths. The client never receives an unrestricted storage URL.

## Deployment topology

- One deployable API service on **Northflank** (Free tier `nf-compute-10`, Europe - West London) exposes `/api/v1` and the Socket.IO endpoint, with automatic CI/CD from `main`.
- An in-process worker shares the backend process and database (`RUN_SCHEDULER=true`); a PostgreSQL advisory lock prevents duplicate scheduler/outbox execution.
- PostgreSQL and private file storage (`interngo-private`) are hosted on **Supabase** (Free tier, `eu-west-2` London). Production environment secrets are injected by Northflank, not committed.
- The Flutter artifact is an Android APK/AAB. A local development setup may run API, PostgreSQL-compatible local database, and Flutter independently.
- Horizontal API replicas are supported only after session/revocation and Socket.IO fanout use shared durable state. Socket.IO adapter choice is a technical implementation concern and is documented separately before scale-out.

## Reliability and consistency

- PostgreSQL transactions define the commit boundary for status changes, histories and outbox entries.
- Request-level idempotency is required for Apply, report submission, and other retry-prone create operations; unique constraints remain the final duplicate guard.
- Scheduler handlers use bounded batches, row locks/conditional updates and retry-safe effects.
- FCM and Brevo are downstream integrations. Outbox records preserve pending Push deliveries for retries; Socket.IO is best-effort and clients recover by refetching authorized REST history.
- UTC is persisted as `timestamptz`; app presentation uses `Asia/Ho_Chi_Minh`.

## Observability and privacy

- Structured logs include request/correlation ID, actor ID when known, route, outcome, latency and stable error code.
- Never log passwords, OTP values, ID/access tokens, CV/evidence bytes, Firebase credentials or full sensitive payloads.
- Audit records are distinct from diagnostic logs, append-only to application roles, and access controlled.
- Health endpoints distinguish process liveness from dependency readiness and do not expose credentials or internal topology.

## Source of truth

Business state and permission truth: PostgreSQL (Supabase). Identity proof and password credentials: Firebase Authentication. Files: private Supabase Storage (`interngo-private`). Delivery state: PostgreSQL outbox plus provider results. Flutter caches are disposable projections.
