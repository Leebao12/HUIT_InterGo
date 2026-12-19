# ADR-012: Repository layout

- Status: Accepted technical default
- Date: 2026-10-07
- Context: The repository began as a documentation/reference workspace; client and backend source locations were open.
- Decision: Keep one repository with `mobile/` for the Flutter project, `backend/` for the Node/TypeScript API and worker, `database/` for operational SQL/seeds as needed, `scripts/` for development/admin utilities, and `docs/` for contracts and guides. Backend dependencies use npm; Flutter dependencies use pub.
- Consequences: Mobile and backend toolchains remain isolated while sharing one reviewed contract. Root scripts may orchestrate commands but will not couple generated package locks.
- Reversal: Move a component to a separate repository without changing documented API and data contracts.
