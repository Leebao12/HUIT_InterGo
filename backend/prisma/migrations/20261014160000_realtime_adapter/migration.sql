-- Transport metadata only. Business Chat/outbox/history tables remain unchanged.
CREATE TABLE socket_io_attachments (
    id BIGSERIAL PRIMARY KEY,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    payload BYTEA NOT NULL
);
CREATE INDEX socket_io_attachments_created_at_idx ON socket_io_attachments(created_at);
