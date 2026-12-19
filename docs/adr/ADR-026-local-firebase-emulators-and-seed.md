# ADR-026: Local Firebase Emulators and Demo Seed

- Status: Accepted
- Date: 2026-10-08
- Decision owners: engineering

## Context

The Flutter authentication and private-file flows depend on Firebase Auth and Storage, but local development must not require a production Firebase project or credentials. Demo seed data also creates Firebase Auth identities and private snapshot objects, so running it against an unintended cloud project would be unsafe.

## Decision

Use Firebase Auth and Storage Emulator Suite for the local development profile. Configure the Flutter client and Firebase Admin SDK to use the same `demo-interngo` project and emulator endpoints. Demo seeding is permitted only when all of these are true: `NODE_ENV=development`, the Firebase project ID begins with `demo-`, and both Auth and Storage emulator hosts are configured.

## Consequences

- Local registration/sign-in tokens, demo accounts, and private files remain in emulators.
- Production Firebase Admin and client paths remain intact and do not use emulator endpoints.
- Seed fails closed when it detects a non-demo project or missing emulator host.
- Emulator state is local development data and may be reset independently from production systems.
