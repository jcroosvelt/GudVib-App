-- Up Migration
-- Time capsules: a sealed block the server hands out only once its date has
-- come. It never holds the key, which travels in the encrypted message.

CREATE TABLE message_capsules (
  id         uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  chat_id    uuid NOT NULL REFERENCES chats(id) ON DELETE CASCADE,
  creator_id uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  sealed     bytea NOT NULL CHECK (octet_length(sealed) BETWEEN 1 AND 65536),
  unlock_at  timestamptz NOT NULL,
  -- A file of the capsule, uploaded as any other: nobody is handed it either
  -- before the date.
  media_id   uuid UNIQUE REFERENCES attachment_uploads(id) ON DELETE SET NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX message_capsules_chat_idx ON message_capsules (chat_id);
CREATE INDEX message_capsules_creator_idx ON message_capsules (creator_id, unlock_at);

-- Down Migration
DROP TABLE message_capsules;
