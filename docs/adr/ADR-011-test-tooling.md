# ADR-011: Test tooling

- Status: Accepted technical default
- Date: 2026-10-07
- Context: Test runner details were not part of business requirements.
- Decision: Use Vitest for backend unit/API tests and the Flutter SDK `flutter_test` runner with mocktail for Flutter tests. Use a disposable PostgreSQL database for integration tests rather than in-memory substitutes for PostgreSQL behavior.
- Consequences: Tests can exercise use cases and true constraints while external Firebase/Brevo calls use injected fakes. No assertion may treat fake-provider success as a production integration check.
- Reversal: Replace runners while preserving the documented acceptance flows and real PostgreSQL coverage.
