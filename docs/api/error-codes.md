# API Error Codes

All API failures use the same envelope:

```json
{"success":false,"error":{"code":"APPLICATION_STATE_INVALID","message":"The application cannot be changed in its current state.","details":{}},"requestId":"uuid"}
```

The `success` field is false. `requestId` is a correlation ID. `message` is safe display text and may be localized later. Clients branch on `code`, never on message. `details` contains field-level validation information only when safe. Do not return stack traces, secrets, OTPs, provider payloads, report identities, or unauthorized resource data.

| HTTP | Code | Meaning |
| --- | --- | --- |
| 400 | `VALIDATION_ERROR` | Request syntax, field, enum, or cross-field validation failed. |
| 400 | `IDEMPOTENCY_KEY_REUSED` | Same idempotency key was reused with a different request body. |
| 401 | `AUTHENTICATION_REQUIRED` | Missing, invalid, expired or revoked Firebase identity. |
| 401 | `SESSION_REVOKED` | Account state requires fresh authentication. |
| 403 | `ACCOUNT_LOCKED` | Account is locked; protected actions and delivery are denied. |
| 403 | `ACCOUNT_DISABLED` | Account is disabled; protected actions are denied. |
| 403 | `FORBIDDEN` | Role, capability, ownership or case authorization failed. |
| 404 | `RESOURCE_NOT_FOUND` | Resource absent or intentionally concealed due to access policy. |
| 409 | `RESOURCE_CONFLICT` | Uniqueness or concurrent state conflict. |
| 409 | `APPLICATION_ALREADY_EXISTS` | Candidate already applied to this Job. |
| 409 | `APPLICATION_STATE_INVALID` | Application transition is not allowed from current status. |
| 409 | `JOB_NOT_ACCEPTING_APPLICATIONS` | Job is not eligible for a new Application. |
| 409 | `JOB_STATE_INVALID` | Job lifecycle transition is not allowed. |
| 409 | `INTERVIEW_STATE_INVALID` | Interview action is not allowed from its current state, or the requested start is no longer in the future. |
| 409 | `INTERVIEW_TIME_CONFLICT` | Candidate or Recruiter has an overlapping active Interview. |
| 409 | `INTERVIEW_RESCHEDULE_LIMIT` | Candidate reached the two-request quota for this Application + round. |
| 409 | `EVALUATION_REQUIRED` | Completed Interview requires an Evaluation before final decision. |
| 409 | `EVALUATION_IMMUTABLE` | Submitted Evaluation cannot be changed. |
| 409 | `REPORT_ALREADY_OPEN` | Candidate already has an open Report for this Job. |
| 409 | `REPORT_RESOLUTION_REQUIRES_ACTION` | RESOLVED outcome requires at least one moderation action. |
| 409 | `COMPANY_TRANSFER_CONFLICT` | Transfer precondition or current-owner state changed. |
| 409 | `FILE_STATE_INVALID` | File is not in a valid state for this operation. |
| 409 | `CHAT_READ_ONLY` | Conversation history is available but its current Job, Application, moderation, or owner state blocks new messages. |
| 413 | `FILE_TOO_LARGE` | File exceeds current configured limit. |
| 415 | `UNSUPPORTED_MEDIA_TYPE` | File content/type is not accepted. |
| 422 | `BUSINESS_RULE_VIOLATION` | Validly shaped request violates a closed business guard. |
| 422 | `APPLICATION_CONSENT_REQUIRED` | Only when the configurable BIZ-12 consent requirement is enabled and Candidate has not accepted the configured text. |
| 429 | `RATE_LIMITED` | Request limit exceeded; may include `Retry-After`. |
| 429 | `OTP_INVALID_OR_EXPIRED` | OTP is incorrect, expired, consumed, superseded or attempts exhausted. |
| 429 | `OTP_RESEND_TOO_SOON` | Resend interval has not elapsed. |
| 429 | `OTP_REQUEST_LIMITED` | Email or IP OTP request limit exceeded. |
| 500 | `INTERNAL_ERROR` | Unexpected safe generic failure. |
| 503 | `DEPENDENCY_UNAVAILABLE` | Required integration is temporarily unavailable. |
| 503 | `SERVICE_NOT_CONFIGURED` | Required production configuration is absent. |

Every error response includes a correlation `requestId`; validation details may include `field`, `reason` and safe `allowedValues`.
