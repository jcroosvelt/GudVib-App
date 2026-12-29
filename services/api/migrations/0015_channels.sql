-- Up Migration
-- Channels are public broadcasts: unlike chats, groups and statuses, the server
-- can read what is published there, and the application says so. The columns
-- holding it are named public_text so that this stays an explicit exception.
CREATE TABLE channels (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_id uuid NOT NULL REFERENCES users (id) ON DELETE CASCADE,
  -- Public channels have a @handle; private ones are joined by a revocable code.
  handle text UNIQUE CHECK (handle ~ '^[a-z][a-z0-9_.]{2,29}$'),
  invite_code text NOT NULL UNIQUE,
  name text NOT NULL CHECK (char_length(name) BETWEEN 1 AND 60),
  description text NOT NULL DEFAULT '' CHECK (char_length(description) <= 500),
  comments_enabled boolean NOT NULL DEFAULT true,
  reactions_enabled boolean NOT NULL DEFAULT true,
  forwarding_allowed boolean NOT NULL DEFAULT true,
  -- Both set by the operator only.
  verified boolean NOT NULL DEFAULT false,
  suspended boolean NOT NULL DEFAULT false,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX channels_owner_idx ON channels (owner_id);

CREATE TABLE channel_members (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  channel_id uuid NOT NULL REFERENCES channels (id) ON DELETE CASCADE,
  user_id uuid NOT NULL REFERENCES users (id) ON DELETE CASCADE,
  role text NOT NULL DEFAULT 'subscriber' CHECK (role IN ('owner', 'admin', 'subscriber')),
  muted boolean NOT NULL DEFAULT false,
  read_at timestamptz NOT NULL DEFAULT now(),
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (channel_id, user_id)
);
CREATE INDEX channel_members_user_idx ON channel_members (user_id);

CREATE TABLE channel_posts (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  channel_id uuid NOT NULL REFERENCES channels (id) ON DELETE CASCADE,
  author_id uuid REFERENCES users (id) ON DELETE SET NULL,
  public_text text NOT NULL CHECK (char_length(public_text) BETWEEN 1 AND 4000),
  signed boolean NOT NULL DEFAULT false,
  comments_enabled boolean NOT NULL DEFAULT true,
  pinned boolean NOT NULL DEFAULT false,
  -- Later than now for a scheduled publication.
  publish_at timestamptz NOT NULL DEFAULT now(),
  edited_at timestamptz,
  view_count integer NOT NULL DEFAULT 0,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX channel_posts_channel_idx ON channel_posts (channel_id, publish_at DESC);
CREATE INDEX channel_posts_author_idx ON channel_posts (author_id);

-- One per account: it makes a view count once, and is never listed.
CREATE TABLE channel_post_views (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  post_id uuid NOT NULL REFERENCES channel_posts (id) ON DELETE CASCADE,
  user_id uuid NOT NULL REFERENCES users (id) ON DELETE CASCADE,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (post_id, user_id)
);
CREATE INDEX channel_post_views_user_idx ON channel_post_views (user_id);

CREATE TABLE channel_post_reactions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  post_id uuid NOT NULL REFERENCES channel_posts (id) ON DELETE CASCADE,
  user_id uuid NOT NULL REFERENCES users (id) ON DELETE CASCADE,
  emoji text NOT NULL CHECK (char_length(emoji) <= 8),
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (post_id, user_id)
);
CREATE INDEX channel_post_reactions_user_idx ON channel_post_reactions (user_id);

CREATE TABLE channel_comments (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  post_id uuid NOT NULL REFERENCES channel_posts (id) ON DELETE CASCADE,
  author_id uuid NOT NULL REFERENCES users (id) ON DELETE CASCADE,
  reply_to uuid REFERENCES channel_comments (id) ON DELETE SET NULL,
  public_text text NOT NULL CHECK (char_length(public_text) BETWEEN 1 AND 1000),
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX channel_comments_post_idx ON channel_comments (post_id, created_at);
CREATE INDEX channel_comments_author_idx ON channel_comments (author_id);
CREATE INDEX channel_comments_reply_idx ON channel_comments (reply_to);

CREATE TABLE channel_reports (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  channel_id uuid NOT NULL REFERENCES channels (id) ON DELETE CASCADE,
  post_id uuid REFERENCES channel_posts (id) ON DELETE SET NULL,
  reporter_id uuid NOT NULL REFERENCES users (id) ON DELETE CASCADE,
  reason_code text NOT NULL
    CHECK (reason_code IN ('spam', 'abuse', 'illegal', 'sexual', 'violence', 'other')),
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX channel_reports_channel_idx ON channel_reports (channel_id);
CREATE INDEX channel_reports_post_idx ON channel_reports (post_id);
CREATE INDEX channel_reports_reporter_idx ON channel_reports (reporter_id);

-- Down Migration
DROP TABLE channel_reports, channel_comments, channel_post_reactions, channel_post_views,
  channel_posts, channel_members, channels;
