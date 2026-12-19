# Realtime API v1

Socket.IO is attached to the same HTTPS origin as the REST API. REST remains the durable contract for message creation, history, read markers, and notification inbox data.

## Connection

- Connect to the API origin with Socket.IO and send the Firebase ID token in `auth.token` (or an `Authorization: Bearer <token>` handshake header).
- The server verifies the token, resolves the PostgreSQL User, and accepts only an ACTIVE account. Every accepted socket joins a server-controlled `user:<userId>` room; clients cannot choose or join rooms.
- A reconnect requires a fresh Firebase token. The client reloads conversation/message/notification data through REST.

## Events

| Direction | Event | Payload | Behavior |
| --- | --- | --- | --- |
| Client → server | `chat:authorize` | `{ "conversationId": "<uuid>" }` | Acknowledges `{success:true,data:{id,isReadOnly}}` only after current Candidate or Company-owner access is rechecked. Admin case access stays on the separate reason/capability-gated API. |
| Server → client | `chat:message` | `{id,conversationId,senderUserId,text,createdAt}` | Emitted after a message transaction commits. Delivery targets active sender and current recipient user rooms; message `id` is the deduplication key. |

Create messages with `POST /v1/conversations/{conversationId}/messages` (or `POST /v1/jobs/{jobId}/messages` for the first message), using `Idempotency-Key`. Socket.IO does not bypass REST validation, idempotency, access checks, or persisted outbox/notification effects.

## Failure behavior

- A denied connection returns a stable Socket.IO error name such as `AUTHENTICATION_REQUIRED`, `ACCOUNT_LOCKED`, or `SERVICE_NOT_CONFIGURED`; the server does not include account details.
- A denied `chat:authorize` acknowledgement returns a safe `error.code` and no resource data.
- Realtime delivery is best effort after commit. The client refetches the REST history after reconnect or a missed event.
- FCM is dispatched separately by the outbox worker. Push category preference affects Push only; it does not suppress In-App records.
