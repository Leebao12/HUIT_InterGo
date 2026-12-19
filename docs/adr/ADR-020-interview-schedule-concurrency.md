# ADR-020: Interview schedule concurrency

- Status: Accepted
- Date: 2026-10-07
- Decision owners: implementation default; no business policy is changed

## Context

The Interview baseline requires one active Interview per Application and no overlapping active schedules for a Candidate or Recruiter. PostgreSQL cannot express those cross-row, cross-resource conditions as a simple unique constraint. Two concurrent schedule or reschedule requests could both observe a free interval and commit unless they coordinate.

## Decision

Use PostgreSQL transaction-scoped advisory locks keyed by the Application, Interview, Company, Candidate, and current Recruiter IDs involved in a mutation. Acquire distinct keys in sorted order. After acquiring locks, reload the resource and current Company ownership, then validate overlap using half-open intervals `[start, end)` and update the expected current status with an optimistic `updateMany` guard.

New schedules lock the Application and both scheduling participants before checking active-Interview uniqueness and overlap. Proposals and schedule changes lock the existing Interview, its Application, and participants before checking the proposed interval. The existing unique keys and status checks remain the database-level backstop.

Interview list filters use an inclusive `from`/`to` range on `scheduledStart`, stable ordering by `(scheduledStart, id)`, and the existing page-size defaults (20, maximum 100).

## Consequences

- This is specific to the PostgreSQL deployment target and can be replaced by a dedicated lock table or another transaction coordinator without changing Interview business states.
- Every future schedule mutation and Company-transfer path must use compatible lock keys and revalidate active Company ownership before writing. A transfer locks the Company plus old/new Recruiter IDs.
- Route tests verify transition guards and interval query construction with a mocked Prisma client. A configured PostgreSQL concurrency acceptance test remains part of live database verification.
- No overlap boundary, Interview state, reschedule quota, or reason taxonomy is changed by this technical decision.
