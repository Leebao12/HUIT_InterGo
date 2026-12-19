# ADR-022: Report submission and moderation transaction boundaries

- Status: Accepted technical default
- Date: 2026-10-07
- Context: Report submission accepts optional private evidence and is idempotent. The state machine requires report history, moderation actions, status changes, and audit records to remain consistent under concurrent requests. Account revocation and private object storage are external to PostgreSQL transactions.
- Decision: Serialize open-report creation for a Candidate+Job with a transaction advisory lock. Stage evidence under generated private object paths, then write the Report, evidence metadata, initial history, and idempotency response in one PostgreSQL transaction; delete staged objects on handled transaction failure or idempotent replay. Lock each Report row before moderation transitions. Commit moderation/account/audit/history changes together, then revoke Firebase refresh tokens and Socket.IO sessions; the idempotent Recruiter lock endpoint remains the retry path if the provider call fails after the database commit.
- Consequences: Concurrent requests cannot create multiple open Reports or apply duplicate moderation transitions. External operations are explicit post-commit steps; private files remain inaccessible without database authorization. The selected mechanics do not add Report states, moderation actions, permission grants, or retention behavior.
- Reversal: A future ADR may replace advisory locks or the evidence staging mechanism after preserving the same database uniqueness and transaction guarantees.
