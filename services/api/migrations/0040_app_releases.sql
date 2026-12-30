-- Up Migration
-- The versions of the application announced to everyone. The file itself is in
-- the releases of the public repository; the team's message carries the button.
CREATE TABLE app_releases (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  version text NOT NULL,
  build integer NOT NULL CHECK (build > 0),
  byte_size bigint NOT NULL CHECK (byte_size > 0),
  sha256 text NOT NULL CHECK (sha256 ~ '^[0-9a-f]{64}$'),
  notes text NOT NULL DEFAULT '',
  url text NOT NULL,
  status text NOT NULL DEFAULT 'published'
    CHECK (status IN ('published', 'replaced', 'withdrawn')),
  post_id uuid REFERENCES channel_posts (id) ON DELETE SET NULL,
  created_by uuid REFERENCES users (id) ON DELETE SET NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE UNIQUE INDEX app_releases_build_idx ON app_releases (build);
CREATE INDEX app_releases_post_idx ON app_releases (post_id);
CREATE INDEX app_releases_author_idx ON app_releases (created_by);

-- Down Migration
DROP TABLE app_releases;
