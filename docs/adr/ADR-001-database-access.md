# ADR-001: PostgreSQL access and migrations

- Status: Accepted technical default
- Date: 2026-10-07
- Context: Backend persistence and migration tool were technically open. The implementation prompt names Prisma as the preferred default. PostgreSQL-specific partial and exclusion constraints are required by the business model.
- Decision: Use Prisma ORM 7, Prisma Migrate, and Prisma's PostgreSQL driver adapter with `pg`. Prisma 7 is the current generally available major line; revisit Prisma 8 after its release candidate reaches general availability. Add reviewed SQL statements to migration history for PostgreSQL features that Prisma cannot represent. Do not place policy logic solely in ORM middleware.
- Consequences: Shared TypeScript types and migration workflow; PostgreSQL-specific safeguards remain explicit and reviewable. Replacing the ORM later is possible without changing API/business semantics.
- Reversal: A future ADR may replace the data-access layer after schema and migration equivalence are demonstrated.
