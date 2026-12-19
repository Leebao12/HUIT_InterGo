# Realtime Architecture

## Transport and events

Socket.IO runs over TLS on the API origin. The client authenticates the handshake with a Firebase ID token. The server resolves the User from PostgreSQL and checks account state before admitting a connection.

Canonical server-to-client events are versioned envelopes:

```json
{"eventId":"uuid","type":"chat.message.created","version":1,"occurredAt":"2026-01-01T00:00:00Z","resourceId":"uuid","data":{}}
```

Initial event families: `chat.message.created`, `chat.conversation.read`, `application.status.changed`, `interview.changed`, `notification.created`, and `access.revoked`. Clients refetch authoritative details from REST after receiving a hint.

## Rooms and authorization

- Conversation room names are server-generated and never accepted as proof of access.
- Join, message send and read receipt require current membership, current Company ownership, relevant Application/Job access and current account state.
- Candidate/recruiter membership is recalculated on Company transfer and lock; revoked members are disconnected and removed immediately.
- Admin does not join a general Chat room. Case-based reads use audited REST access and are read-only.

## Delivery guarantees

Socket.IO is low-latency best-effort delivery, not the durable source of messages. A Chat message is committed to PostgreSQL first and written to the outbox in the same transaction. Reconnect fetches missing history through cursor pagination. Event IDs make client handling idempotent.

For a single API process, in-process fanout is sufficient. Before running multiple API replicas, configure a shared Socket.IO adapter and validate revocation propagation; this is a deployment scale decision, not a business-policy choice.

## Failure behavior

If realtime is unavailable, REST history and sending remain available when the REST service is healthy; clients display connection state and retry safely. Do not claim message delivery before database commit. Push notifications are independently controlled by preferences and valid device tokens.
