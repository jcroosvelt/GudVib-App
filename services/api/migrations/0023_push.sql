-- Up Migration
-- Notifications while the app is closed: one token per device, with what the
-- person asked not to be told about.

ALTER TABLE push_tokens DROP CONSTRAINT push_tokens_provider_token_key;
DROP INDEX push_tokens_device_idx;
ALTER TABLE push_tokens ADD CONSTRAINT push_tokens_device_id_key UNIQUE (device_id);
ALTER TABLE push_tokens
  ADD COLUMN language      text NOT NULL DEFAULT 'fr' CHECK (language IN ('fr', 'en', 'es', 'pt')),
  ADD COLUMN notify_direct boolean NOT NULL DEFAULT true,
  ADD COLUMN notify_groups boolean NOT NULL DEFAULT true,
  ADD COLUMN muted_chats   uuid[] NOT NULL DEFAULT '{}';

-- Down Migration
ALTER TABLE push_tokens
  DROP COLUMN language,
  DROP COLUMN notify_direct,
  DROP COLUMN notify_groups,
  DROP COLUMN muted_chats;
ALTER TABLE push_tokens DROP CONSTRAINT push_tokens_device_id_key;
CREATE INDEX push_tokens_device_idx ON push_tokens (device_id);
DELETE FROM push_tokens;
ALTER TABLE push_tokens ADD CONSTRAINT push_tokens_provider_token_key UNIQUE (provider, token);
