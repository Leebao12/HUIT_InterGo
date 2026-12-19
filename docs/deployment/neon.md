# Neon PostgreSQL Setup

- Create isolated development/staging/production Neon projects and least-privilege runtime credentials.
- Require TLS in deployed `DATABASE_URL`; keep credentials in environment/secret manager.
- Apply committed Prisma migrations before starting new app version. Review Postgres-specific SQL migration statements and required extensions/permissions.
- Seed only staging/demo accounts and synthetic data. Never seed production with shared default credentials.
- Configure connection limits/pooling for the hosting runtime; keep worker/API concurrency within the Neon plan.
- Verify transaction behavior, partial unique indexes, `timestamptz`, active Interview overlap constraints and backup/restore process before public release.
- Retention and permanent deletion remain open: do not add an automatic purge job until BIZ-01/BIZ-05 policy is approved.
