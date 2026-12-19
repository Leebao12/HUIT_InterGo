# ADR-019: Firebase private object store adapter

## Amendment 2026-10-15 — Supabase free adapter

Theo lựa chọn miễn phí, thêm `STORAGE_PROVIDER=supabase` với private bucket được xác minh lúc startup. Adapter phải giữ đủ save/copy/read/delete và snapshot copy riêng. Key chỉ ở server; quyền đọc file vẫn do backend xác minh từ Postgres. Cloud config không còn bắt Firebase Storage bucket khi chọn Supabase; Firebase Auth/FCM thật được giữ nguyên.

- Status: Accepted technical default
- Date: 2026-10-07
- Context: The baseline selects Firebase Storage and requires current backend authorization for private CVs, Application snapshots, and evidence. Storage credentials may be absent in local development and tests.
- Decision: Define a `PrivateObjectStore` boundary with save, copy, stream, and delete operations. Production uses Firebase Admin Storage and an explicitly configured bucket; tests inject an in-memory/mock adapter. The API stores opaque object paths in PostgreSQL and never returns public URLs.
- Consequences: Authorization stays in the API and can be revoked from current PostgreSQL relationships. Snapshot copies use the storage provider copy operation. Private object operations are unavailable when the adapter is not configured.
- Reversal: Swap the adapter implementation without changing database ownership, file-purpose, or authorization rules.
