-- Up Migration
-- Lot 1 — stories and calls (tables 27-34).

CREATE TABLE stories (
  id                 uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_id           uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  encrypted_manifest bytea NOT NULL CHECK (octet_length(encrypted_manifest) BETWEEN 1 AND 65536),
  expires_at         timestamptz NOT NULL DEFAULT now() + interval '24 hours',
  created_at         timestamptz NOT NULL DEFAULT now(),
  CHECK (expires_at > created_at AND expires_at <= created_at + interval '7 days')
);
CREATE INDEX stories_owner_idx ON stories (owner_id, created_at);
CREATE INDEX stories_expiry_idx ON stories (expires_at);

CREATE TABLE story_media (
  id            uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  story_id      uuid NOT NULL REFERENCES stories(id) ON DELETE CASCADE,
  object_key    text NOT NULL UNIQUE CHECK (length(object_key) <= 512),
  byte_size     bigint NOT NULL CHECK (byte_size BETWEEN 1 AND 104857600),
  digest_sha256 bytea NOT NULL CHECK (octet_length(digest_sha256) = 32),
  duration_ms   integer CHECK (duration_ms BETWEEN 0 AND 60000),
  expires_at    timestamptz NOT NULL,
  created_at    timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX story_media_story_idx ON story_media (story_id);
CREATE INDEX story_media_expiry_idx ON story_media (expires_at);

CREATE TABLE story_audience (
  id         uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  story_id   uuid NOT NULL REFERENCES stories(id) ON DELETE CASCADE,
  user_id    uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  rule       text NOT NULL CHECK (rule IN ('include', 'exclude')),
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (story_id, user_id)
);
CREATE INDEX story_audience_user_idx ON story_audience (user_id);

CREATE TABLE story_views (
  id         uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  story_id   uuid NOT NULL REFERENCES stories(id) ON DELETE CASCADE,
  viewer_id  uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  expires_at timestamptz NOT NULL DEFAULT now() + interval '48 hours',
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (story_id, viewer_id)
);
CREATE INDEX story_views_expiry_idx ON story_views (expires_at);

CREATE TABLE story_reactions (
  id                 uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  story_id           uuid NOT NULL REFERENCES stories(id) ON DELETE CASCADE,
  user_id            uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  encrypted_reaction bytea NOT NULL CHECK (octet_length(encrypted_reaction) BETWEEN 1 AND 1024),
  created_at         timestamptz NOT NULL DEFAULT now(),
  UNIQUE (story_id, user_id)
);

CREATE TABLE call_sessions (
  id           uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  chat_id      uuid NOT NULL REFERENCES chats(id) ON DELETE CASCADE,
  initiator_id uuid REFERENCES users(id) ON DELETE SET NULL,
  media        text NOT NULL CHECK (media IN ('audio', 'video')),
  state        text NOT NULL DEFAULT 'ringing' CHECK (state IN ('ringing', 'ongoing', 'ended', 'missed', 'declined', 'failed')),
  answered_at  timestamptz,
  ended_at     timestamptz,
  expires_at   timestamptz NOT NULL DEFAULT now() + interval '30 days',
  created_at   timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX call_sessions_chat_idx ON call_sessions (chat_id, created_at);
CREATE INDEX call_sessions_expiry_idx ON call_sessions (expires_at);

CREATE TABLE call_participants (
  id         uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  call_id    uuid NOT NULL REFERENCES call_sessions(id) ON DELETE CASCADE,
  user_id    uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  device_id  uuid REFERENCES user_devices(id) ON DELETE SET NULL,
  role       text NOT NULL CHECK (role IN ('caller', 'callee')),
  state      text NOT NULL DEFAULT 'invited' CHECK (state IN ('invited', 'joined', 'left', 'declined', 'missed')),
  joined_at  timestamptz,
  left_at    timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (call_id, user_id)
);
CREATE INDEX call_participants_user_idx ON call_participants (user_id);

CREATE TABLE call_signaling_events (
  id                  uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  call_id             uuid NOT NULL REFERENCES call_sessions(id) ON DELETE CASCADE,
  sender_device_id    uuid REFERENCES user_devices(id) ON DELETE CASCADE,
  recipient_device_id uuid REFERENCES user_devices(id) ON DELETE CASCADE,
  encrypted_payload   bytea NOT NULL CHECK (octet_length(encrypted_payload) BETWEEN 1 AND 65536),
  expires_at          timestamptz NOT NULL DEFAULT now() + interval '2 minutes',
  created_at          timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX call_signaling_events_recipient_idx ON call_signaling_events (recipient_device_id, created_at);
CREATE INDEX call_signaling_events_expiry_idx ON call_signaling_events (expires_at);

-- Down Migration
DROP TABLE call_signaling_events, call_participants, call_sessions, story_reactions, story_views,
  story_audience, story_media, stories;
