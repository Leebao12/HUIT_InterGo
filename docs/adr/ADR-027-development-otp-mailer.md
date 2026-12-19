# ADR-027: Development OTP Mailer

- Status: Accepted
- Date: 2026-10-08
- Decision owners: engineering

## Context

Password-reset verification needs to be usable in a local environment before a Brevo account and API key are configured. Returning OTP values in API responses would weaken the production boundary and could accidentally leak secrets.

## Decision

Select the email adapter by `NODE_ENV`: development uses a development-only mailer that writes the OTP to structured backend logs with an explicit `development-only` label; all other environments use the Brevo adapter. The reset API returns the same generic accepted response in both modes and does not include the OTP.

## Consequences

- Local password-reset flows can be exercised without an external mail service.
- OTP values are visible only in logs from a process explicitly configured as development.
- Production never falls back to development logging when Brevo is missing or unavailable.
