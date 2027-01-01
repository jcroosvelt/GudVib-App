-- Up Migration

-- A publication sent again after a lost answer is stored once.
ALTER TABLE channel_posts ADD COLUMN client_id uuid;
CREATE UNIQUE INDEX channel_posts_client_idx ON channel_posts (channel_id, author_id, client_id)
  WHERE client_id IS NOT NULL;

CREATE TABLE profile_likes (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES users (id) ON DELETE CASCADE,
  liked_id uuid NOT NULL REFERENCES users (id) ON DELETE CASCADE,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (user_id, liked_id),
  CHECK (user_id <> liked_id)
);
CREATE INDEX profile_likes_liked_idx ON profile_likes (liked_id);

-- Down Migration

DROP TABLE profile_likes;
DROP INDEX channel_posts_client_idx;
ALTER TABLE channel_posts DROP COLUMN client_id;
