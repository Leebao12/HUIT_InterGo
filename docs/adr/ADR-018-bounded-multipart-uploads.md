# ADR-018: Bounded multipart uploads

- Status: Accepted technical default
- Date: 2026-10-07
- Context: CV and image endpoints accept multipart uploads. The API needs a parser that enforces limits before handlers use file contents and validates bytes rather than trusting client MIME labels.
- Decision: Use Multer memory storage with exactly one file, bounded fields/parts, and a configured byte ceiling. Inspect PDF/JPEG/PNG signatures before writing an object. File bytes remain bounded by the closed CV limit or the configured image limit.
- Consequences: Small supported uploads can be validated before storage and database metadata is committed. Upload sizes must remain bounded; larger future formats need a streaming/quarantine design.
- Reversal: Replace Multer with another parser while preserving the same field, size, content-validation, and authorization guarantees.
