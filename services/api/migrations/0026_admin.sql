-- Up Migration
-- Administration from inside the application. The role lives in the database
-- alone: nothing in the code or the settings names a person. An administrator
-- sees counts, names and reports; never a message, which stays encrypted.
ALTER TABLE users ADD COLUMN is_admin boolean NOT NULL DEFAULT false;

-- An account signing in with one of these addresses becomes an administrator.
-- Only the digest of the address is kept, and it is written in the database
-- itself: no address is stored, in the code or here.
CREATE TABLE platform_admins (
  id         uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  digest     text NOT NULL UNIQUE CHECK (digest ~ '^[0-9a-f]{64}$'),
  created_at timestamptz NOT NULL DEFAULT now()
);

-- One row: what the operator may close without a new release.
CREATE TABLE platform_settings (
  id                 uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  registrations_open boolean NOT NULL DEFAULT true,
  lives_enabled      boolean NOT NULL DEFAULT true,
  meetings_enabled   boolean NOT NULL DEFAULT true,
  payments_open      boolean NOT NULL DEFAULT true,
  created_at         timestamptz NOT NULL DEFAULT now(),
  updated_at         timestamptz NOT NULL DEFAULT now()
);
CREATE UNIQUE INDEX platform_settings_single ON platform_settings ((true));
INSERT INTO platform_settings DEFAULT VALUES;

CREATE TABLE announcements (
  id         uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  title      text NOT NULL CHECK (char_length(title) BETWEEN 1 AND 80),
  notice     text NOT NULL CHECK (char_length(notice) BETWEEN 1 AND 500),
  ends_at    timestamptz NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);

-- Premium given away: a code, for a number of months, usable a number of times.
CREATE TABLE gift_codes (
  id         uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  code       text NOT NULL UNIQUE CHECK (code ~ '^[A-Z0-9]{8,16}$'),
  months     integer NOT NULL CHECK (months BETWEEN 1 AND 24),
  uses       integer NOT NULL CHECK (uses BETWEEN 1 AND 10000),
  used       integer NOT NULL DEFAULT 0 CHECK (used BETWEEN 0 AND uses),
  note       text NOT NULL DEFAULT '' CHECK (char_length(note) <= 80),
  active     boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE gift_redemptions (
  id         uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  gift_id    uuid NOT NULL REFERENCES gift_codes (id) ON DELETE CASCADE,
  user_id    uuid NOT NULL REFERENCES users (id) ON DELETE CASCADE,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (gift_id, user_id)
);

ALTER TABLE channel_reports ADD COLUMN status text NOT NULL DEFAULT 'open'
  CHECK (status IN ('open', 'actioned', 'dismissed'));

-- Down Migration
ALTER TABLE channel_reports DROP COLUMN status;
DROP TABLE gift_redemptions;
DROP TABLE gift_codes;
DROP TABLE announcements;
DROP TABLE platform_settings;
DROP TABLE platform_admins;
ALTER TABLE users DROP COLUMN is_admin;
