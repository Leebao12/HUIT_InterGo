# ADR-021: Chat concurrency and realtime delivery

- Status: Accepted
- Date: 2026-10-07
- Decision owners: implementation default; no business policy is changed

## Context

A Candidate may send the first message before Apply, and Apply must link any existing Candidate+Job Conversation. Those operations can race. Chat access also depends on current Company ownership, Job state, moderation, and terminal Application status. A Recruiter transfer must stop sending later events to the former owner without relying on stale client room membership.

## Decision

- Acquire the same PostgreSQL transaction advisory lock keyed by the Candidate+Job pair in first-message creation and Apply. Re-read the Application/Conversation after acquiring the lock; create or link the Conversation within the owning transaction.
- Use Socket.IO rooms scoped to authenticated User IDs. Each connection verifies a Firebase ID token and an ACTIVE PostgreSQL account. Message events are emitted after the REST transaction commits and only to the current active recipient and sender. A `chat:authorize` event rechecks current Conversation ownership before the client opens history.
- Store each message, its In-App notification, and an outbox event in one transaction. The worker claims bounded outbox batches with a 120-second lease, sends category-enabled FCM to active users' unrevoked Android devices, revokes invalid tokens, and retries transient failures with capped exponential backoff.
- Socket.IO and FCM payloads carry resource references and safe display copy only. On reconnect, clients fetch authorized message history over REST; message IDs let the client deduplicate repeated realtime delivery.

## Consequences

- A later messaging adapter or durable cross-replica Socket.IO adapter can replace these details without adding business states or permissions.
- The current Socket.IO gateway and outbox worker are suitable for a single API deployment. Horizontal Socket.IO fanout still needs a shared adapter, as noted in the system architecture.
- Outbox retry may deliver a Push more than once after a partial provider failure. Consumers can deduplicate by the stable `eventId`; delivery is not represented as user-visible business state.
- Retention, message editing/deletion, and additional platform-specific Push rules remain out of scope while their business policies are unspecified.
