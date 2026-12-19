# ADR-003: API pagination defaults

- Status: Accepted technical default
- Date: 2026-10-07
- Context: Pagination sizes/cursors were unspecified.
- Decision: List endpoints use `page` + `pageSize`, default pageSize 20 and maximum 100. Use stable keyset cursors for Chat message history; ordinary bounded lists use page/pageSize with deterministic ordering. Limits are centralized configuration.
- Consequences: Predictable payload size; API responses include `nextCursor` or `page/pageSize/total` as appropriate. Page-number behavior can migrate to cursors without altering business rules.
- Reversal: Tune limits centrally or move individual lists to keyset pagination.
