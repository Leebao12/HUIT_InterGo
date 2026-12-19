# ADR-007: Timestamp storage and display

- Status: Accepted technical default
- Date: 2026-10-07
- Context: Backend and mobile time zone handling must be deterministic; MVP is for a Vietnamese audience.
- Decision: Store timestamps as PostgreSQL `timestamptz` normalized to UTC, exchange ISO 8601 UTC values, and display/edit using `Asia/Ho_Chi_Minh` by default. Preserve the entered instant when converting.
- Consequences: No local-time ambiguity in persistence or overlap checks. A future multi-region product can add user locale preferences without a schema migration to historical timestamps.
- Reversal: Display preference can change independently; database instants remain UTC.
