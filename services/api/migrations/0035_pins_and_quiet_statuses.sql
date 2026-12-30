-- Up Migration

-- Pinned messages, and the authors or groups whose statuses stay silent.
ALTER TABLE push_tokens
  ADD COLUMN notify_pinned boolean NOT NULL DEFAULT false,
  ADD COLUMN muted_statuses uuid[] NOT NULL DEFAULT '{}';

-- Down Migration

ALTER TABLE push_tokens DROP COLUMN notify_pinned, DROP COLUMN muted_statuses;
