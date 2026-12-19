# ADR-010: Idempotency replay window

- Status: Accepted technical default
- Date: 2026-10-07
- Context: Client retries need safe response replay; the baseline does not specify a replay retention period.
- Decision: Use a configurable 24-hour idempotency-key replay window by default. Scope keys by user and operation and compare request hashes. Enforce permanent business uniqueness independently in PostgreSQL.
- Consequences: A stale retry after the replay window may receive a conflict/duplicate response rather than response replay; it cannot create a duplicate Application, Report or Conversation where business uniqueness forbids it. This is an operational cache window and does not establish a business-data retention policy.
- Reversal: Tune centrally or replace the replay store without altering business uniqueness rules.
