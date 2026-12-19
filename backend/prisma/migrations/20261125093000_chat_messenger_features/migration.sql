ALTER TABLE "chat_messages"
  ADD COLUMN "reply_to_message_id" UUID,
  ADD COLUMN "recalled_at" TIMESTAMPTZ(6);

ALTER TABLE "chat_messages"
  ADD CONSTRAINT "chat_messages_reply_to_message_id_fkey"
  FOREIGN KEY ("reply_to_message_id") REFERENCES "chat_messages"("id")
  ON DELETE SET NULL ON UPDATE CASCADE;

CREATE INDEX "chat_messages_reply_to_message_id_idx" ON "chat_messages"("reply_to_message_id");

CREATE TABLE "chat_message_deletions" (
  "message_id" UUID NOT NULL,
  "user_id" UUID NOT NULL,
  "deleted_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,

  CONSTRAINT "chat_message_deletions_pkey" PRIMARY KEY ("message_id", "user_id")
);

CREATE INDEX "chat_message_deletions_user_id_message_id_idx" ON "chat_message_deletions"("user_id", "message_id");

ALTER TABLE "chat_message_deletions"
  ADD CONSTRAINT "chat_message_deletions_message_id_fkey"
  FOREIGN KEY ("message_id") REFERENCES "chat_messages"("id")
  ON DELETE CASCADE ON UPDATE CASCADE;

ALTER TABLE "chat_message_deletions"
  ADD CONSTRAINT "chat_message_deletions_user_id_fkey"
  FOREIGN KEY ("user_id") REFERENCES "users"("id")
  ON DELETE CASCADE ON UPDATE CASCADE;
