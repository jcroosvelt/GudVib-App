-- Up Migration
-- A publication of a channel or of a public group may carry a file. The file is
-- stored sealed like any other, but what opens it is part of the publication:
-- whoever may read the publication may read the file.
ALTER TABLE channel_posts
  ADD COLUMN media jsonb,
  ADD COLUMN media_id uuid,
  DROP CONSTRAINT channel_posts_public_text_check,
  ADD CONSTRAINT channel_posts_public_text_check
    CHECK (char_length(public_text) <= 4000 AND (public_text <> '' OR media IS NOT NULL));
CREATE INDEX channel_posts_media_idx ON channel_posts (media_id);

-- Down Migration
DELETE FROM channel_posts WHERE public_text = '';
-- The constraint names the column: it goes first, in a statement of its own.
ALTER TABLE channel_posts DROP CONSTRAINT channel_posts_public_text_check;
ALTER TABLE channel_posts
  DROP COLUMN media,
  DROP COLUMN media_id,
  ADD CONSTRAINT channel_posts_public_text_check
    CHECK (char_length(public_text) BETWEEN 1 AND 4000);
