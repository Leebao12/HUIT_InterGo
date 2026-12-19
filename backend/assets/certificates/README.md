# Supabase database trust

`supabase-prod-ca-2021.crt` is a public root CA downloaded from the InternGo
project's Supabase Dashboard → Database → Settings → Download certificate on
2026-10-16. It contains no private key or credentials.

- Subject/issuer: Supabase Root 2021 CA, Supabase Inc.
- SHA-256 fingerprint: `80:70:25:AD:50:D4:ED:21:9D:2C:9C:7D:29:9C:00:4F:82:4E:B0:0C:F7:F6:5A:FE:F6:07:D0:7B:72:E6:CA:FA`.
- Valid until: 2031-04-26 10:56:53 UTC.

The runtime uses it only for Supabase Postgres/pooler hostnames, with
`sslmode=verify-full`. An explicit `sslrootcert` in the connection URI is
preserved. Other PostgreSQL providers keep their existing TLS configuration.
The Docker image includes this file through its assets directory.

When the provider rotates its CA, download the replacement from the trusted
dashboard, review its fingerprint/validity, update the fixture assertion, and
deploy before the old CA expires. Do not disable certificate verification.

Official documentation: https://supabase.com/docs/guides/platform/ssl-enforcement
