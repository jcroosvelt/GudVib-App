-- Up Migration
-- The operator's two voices: "Équipe GudVib" writes to everyone, "Annonces"
-- carries advertising. They are channels everyone follows, run by the platform's
-- administrators, and like any channel they are not encrypted.
ALTER TABLE channels
  ADD COLUMN official text UNIQUE CHECK (official IN ('team', 'ads')),
  ALTER COLUMN owner_id DROP NOT NULL,
  ADD CONSTRAINT channels_owner_check CHECK (owner_id IS NOT NULL OR official IS NOT NULL);
INSERT INTO channels (official, invite_code, name, verified, comments_enabled, kind)
VALUES
  ('team', gen_random_uuid()::text, 'Équipe GudVib', true, false, 'channel'),
  ('ads', gen_random_uuid()::text, 'Annonces', true, false, 'channel');

-- A publication with an end is a status: shown with the statuses until then,
-- never in the conversation.
ALTER TABLE channel_posts
  ADD COLUMN status_until timestamptz,
  ADD COLUMN status_style jsonb;
CREATE INDEX channel_posts_status_idx ON channel_posts (status_until)
  WHERE status_until IS NOT NULL;

-- Down Migration
DELETE FROM channel_posts WHERE status_until IS NOT NULL;
DELETE FROM channels WHERE official IS NOT NULL;
DROP INDEX channel_posts_status_idx;
ALTER TABLE channel_posts DROP COLUMN status_until, DROP COLUMN status_style;
ALTER TABLE channels
  DROP CONSTRAINT channels_owner_check,
  DROP COLUMN official,
  ALTER COLUMN owner_id SET NOT NULL;
