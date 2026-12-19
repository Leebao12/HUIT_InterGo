# ADR-005: Private file delivery

## Amendment 2026-10-15 — provider-independent private files

Cloud miễn phí dùng Supabase private Storage qua cùng `PrivateObjectStore`; giữ kiểm tra quyền hiện tại trong backend và proxy streaming, không trả public object URL. Firebase Storage vẫn là adapter tùy chọn cho môi trường được cấu hình. Không dùng filesystem tạm của Render làm kho dữ liệu.

- Status: Accepted technical default
- Date: 2026-10-07
- Context: Signed URL lifetime was not specified and private CV/evidence authorization must be checked against current database permissions.
- Decision: Keep Firebase Storage objects private and proxy authorized file downloads through the backend as a stream. The API does not expose a public storage URL.
- Consequences: Authorization can be revoked immediately and object paths remain private. Backend bandwidth/timeout limits must be configured; large streaming responses must not be buffered.
- Reversal: A later signed-URL design needs a newly approved security review and short-lived token, but does not change business ownership rules.
