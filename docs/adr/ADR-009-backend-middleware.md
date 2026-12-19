# ADR-009: Backend validation and logging libraries

- Status: Accepted technical default
- Date: 2026-10-07
- Context: Input validation and structured logging libraries were open implementation details.
- Decision: Use Zod for request/config schemas, Pino for structured safe logs, Helmet for HTTP security headers and an explicit CORS allow-list. Central middleware maps validation failures to stable API error codes.
- Consequences: Runtime validation is shared with typed DTOs where practical. Redaction is centrally configured; no raw request body/token logging.
- Reversal: Swap libraries without changing error envelope, validation behavior or redaction policy.
