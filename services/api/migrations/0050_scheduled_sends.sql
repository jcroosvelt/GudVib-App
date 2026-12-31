-- Up Migration
-- What is written now and leaves later, kept by the server so that it leaves
-- even when the writer's phone is off. What is private is sealed by the device:
-- its key went to the recipients, encrypted like any message, and never here.
CREATE TABLE scheduled_sends (
  id         uuid PRIMARY KEY,
  user_id    uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  device_id  uuid REFERENCES user_devices(id) ON DELETE SET NULL,
  kind       text NOT NULL CHECK (kind IN ('chat', 'status', 'post')),
  -- NULL once nothing is left to send.
  next_at    timestamptz,
  every_days smallint NOT NULL DEFAULT 0 CHECK (every_days IN (0, 1, 3, 7)),
  -- Where the writer lives: a repeated send keeps the hour of their clock.
  zone       text NOT NULL DEFAULT 'UTC',
  runs       integer NOT NULL DEFAULT 0,
  sealed     bytea CHECK (octet_length(sealed) BETWEEN 1 AND 65536),
  chat_ids   uuid[] NOT NULL DEFAULT '{}',
  media_ids  uuid[] NOT NULL DEFAULT '{}',
  -- A public publication, which the server reads like any other.
  channel_id uuid REFERENCES channels(id) ON DELETE CASCADE,
  posts      jsonb,
  created_at timestamptz NOT NULL DEFAULT now(),
  CHECK ((kind = 'post') = (channel_id IS NOT NULL AND posts IS NOT NULL)),
  CHECK ((kind = 'post') = (sealed IS NULL))
);
CREATE INDEX scheduled_sends_due_idx ON scheduled_sends (next_at) WHERE next_at IS NOT NULL;
CREATE INDEX scheduled_sends_user_idx ON scheduled_sends (user_id);

ALTER TABLE message_envelopes DROP CONSTRAINT message_envelopes_kind_check;
ALTER TABLE message_envelopes ADD CONSTRAINT message_envelopes_kind_check
  CHECK (kind IN ('message', 'commit', 'welcome', 'removed', 'due'));

-- Down Migration
DELETE FROM message_envelopes WHERE kind = 'due';
ALTER TABLE message_envelopes DROP CONSTRAINT message_envelopes_kind_check;
ALTER TABLE message_envelopes ADD CONSTRAINT message_envelopes_kind_check
  CHECK (kind IN ('message', 'commit', 'welcome', 'removed'));
DROP TABLE scheduled_sends;
