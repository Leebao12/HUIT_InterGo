# ADR-014: Configurable business catalogs

- Status: Accepted technical default; catalog values remain OPEN
- Date: 2026-10-07
- Context: JobType, WorkMode, Company industry, education preferences, salary-period values, and Interview delivery modes are not finalized by the business baseline, while forms and filters need consistent identifiers.
- Decision: Load versioned catalog values from environment-specific configuration and expose read-only values at `/api/v1/catalogs`. API/database values are identifiers, not a closed enum. Development may include clearly labelled PDF examples; production must supply explicit values for the catalogs it exposes. Persist the selected keys and use exact key equality for recommendation filters; no fuzzy matching.
- Consequences: Flutter does not hard-code design examples as business values. Catalog changes do not require schema migrations; values remain OPEN until the business owner approves them. Salary range filtering remains unavailable until its semantics are approved. Interview mode-specific location/link requirements remain unenforced until BIZ-13 closes.
- Reversal: Replace the config source with a managed catalog service without changing request field types or introducing new state/permissions.
