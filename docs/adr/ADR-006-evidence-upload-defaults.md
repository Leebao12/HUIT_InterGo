# ADR-006: Development defaults for report evidence

- Status: Accepted development-only default; policy remains OPEN
- Date: 2026-10-07
- Context: The authoritative baseline says report evidence is optional but does not finalize maximum count, byte size or image formats.
- Decision: For local development only, configure up to 3 images, 5 MiB each, JPEG/PNG/WebP. Production startup fails closed unless explicit `REPORT_EVIDENCE_MAX_FILES`, `REPORT_EVIDENCE_MAX_BYTES` and `REPORT_EVIDENCE_MIME_TYPES` are set. These configuration values are not represented as approved policy.
- Consequences: Implementation/testing can proceed while production publication remains blocked on BIZ-02 configuration. UI must display configured constraints and never claim the defaults are policy.
- Reversal: Change configuration once policy owner approves values; no schema change required.
