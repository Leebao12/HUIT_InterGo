# ADR-008: Flutter state, routing, and networking

- Status: Accepted technical default
- Date: 2026-10-07
- Context: The baseline fixes Riverpod for state management but leaves routing and REST client libraries open.
- Decision: Use GoRouter for navigation/role-aware route handling and Dio for REST with shared interceptors. Use baseline-mandated Riverpod for feature-scoped state. Keep Firebase Auth/FCM behind adapters and the API contract as the client boundary.
- Consequences: Common dependency injection and test seams; route guards remain UX only and never replace backend authorization. Libraries are replaceable without changing API or business semantics.
- Reversal: Replace an individual adapter/library behind existing feature interfaces and preserve routing behavior.
