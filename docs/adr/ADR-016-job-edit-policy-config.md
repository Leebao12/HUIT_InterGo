# ADR-016: Configure Job edit states while BIZ-16 is open

- Status: Accepted technical default; business policy remains OPEN.
- Context: The baseline defines Job lifecycle transitions and publish guards, but does not say which lifecycle states permit editing Job content or how edits to an ACTIVE Job affect current Applicants.
- Decision: Read editable lifecycle states from `JOB_EDITABLE_STATUSES`. Development defaults to `DRAFT` to support draft authoring. Production defaults to no editable states until the business owner configures an approved value. The API rejects updates outside configured states and still applies ownership, hidden-Job, validation, and transition guards.
- Consequences: The temporary behavior is explicit and replaceable without a schema or business-state change. This ADR does not approve a lifecycle editing policy and does not enable active edits in production.
