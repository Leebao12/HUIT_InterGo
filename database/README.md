# PostgreSQL development profile

`docker-compose.yml` starts PostgreSQL 17 for local development. Its built-in username/password defaults are local-only convenience values. Do not reuse them in Neon, staging, or production.

Set `DATABASE_URL` in the repository-root `.env` to the container connection, for example `postgresql://interngo:interngo_dev_only@localhost:5432/interngo?schema=public`. In `backend/`, run `npm run db:generate`, `npm run db:migrate:dev`, then `npm run db:seed`.

The checked-in Prisma migration history is authoritative for database changes. PostgreSQL-specific indexes and exclusion constraints live in reviewed SQL migration files alongside Prisma-generated DDL.
