# ADR-004: Password-reset IP throttling

- Status: Accepted technical default
- Date: 2026-10-07
- Context: Baseline fixes email-based OTP limit (3/hour) but leaves IP throttling configurable.
- Decision: Add a configurable default of 10 reset requests per IP per 15-minute window, alongside—not in place of—the fixed per-email policy. Use PostgreSQL-backed shared counters initially so API replicas share limits. Hash or truncate stored IP data according to operational needs.
- Deployment: Express proxy trust defaults to `0`; deployments behind a reverse proxy must configure `TRUST_PROXY_HOPS` to the exact trusted hop count before relying on per-IP throttling.
- Consequences: Default is an abuse-control setting, not a new account/business rule. Tune through deployment config and monitor false positives.
- Reversal: Change the technical threshold/store through configuration without changing OTP policy.
