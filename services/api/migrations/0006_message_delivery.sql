-- Up Migration

-- What an envelope carries, and the order in which a device must process them.
ALTER TABLE message_envelopes
  ADD COLUMN kind text NOT NULL DEFAULT 'message' CHECK (kind IN ('message', 'commit', 'welcome')),
  ADD COLUMN seq bigint GENERATED ALWAYS AS IDENTITY;
CREATE INDEX message_envelopes_queue_idx ON message_envelopes (recipient_device_id, seq);

-- Down Migration

DROP INDEX message_envelopes_queue_idx;
ALTER TABLE message_envelopes DROP COLUMN kind, DROP COLUMN seq;
