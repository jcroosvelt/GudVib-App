-- Up Migration
-- A third official account, "@admin", writes to one person at a time. What it
-- says is addressed: nobody else is served it. Like every official account it
-- is not encrypted end to end.
ALTER TABLE channels
  DROP CONSTRAINT channels_official_check,
  ADD CONSTRAINT channels_official_check CHECK (official IN ('team', 'ads', 'admin'));
INSERT INTO channels (official, invite_code, name, verified, comments_enabled, kind)
VALUES ('admin', gen_random_uuid()::text, '@admin', true, false, 'channel');

ALTER TABLE channel_posts
  ADD COLUMN recipient_id uuid REFERENCES users(id) ON DELETE CASCADE;
CREATE INDEX channel_posts_recipient_idx ON channel_posts (recipient_id)
  WHERE recipient_id IS NOT NULL;

-- Down Migration
DELETE FROM channels WHERE official = 'admin';
DROP INDEX channel_posts_recipient_idx;
ALTER TABLE channel_posts DROP COLUMN recipient_id;
ALTER TABLE channels
  DROP CONSTRAINT channels_official_check,
  ADD CONSTRAINT channels_official_check CHECK (official IN ('team', 'ads'));
