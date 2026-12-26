-- Up Migration
-- Lot 1 — identity, profile, privacy, devices (tables 1-12 of the specification).
-- No e-mail address is stored: the Google "subject" is enough to find an account.

CREATE FUNCTION gudvib_touch_updated_at() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  NEW.updated_at := now();
  RETURN NEW;
END $$;

CREATE TABLE users (
  id               uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  status           text NOT NULL DEFAULT 'active'
                   CHECK (status IN ('active', 'suspended', 'pending_deletion', 'deleted')),
  security_version integer NOT NULL DEFAULT 1 CHECK (security_version > 0),
  created_at       timestamptz NOT NULL DEFAULT now(),
  updated_at       timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE auth_identities (
  id               uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id          uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  provider         text NOT NULL CHECK (provider IN ('google')),
  provider_subject text NOT NULL CHECK (length(provider_subject) BETWEEN 1 AND 255),
  created_at       timestamptz NOT NULL DEFAULT now(),
  UNIQUE (provider, provider_subject),
  UNIQUE (user_id, provider)
);

CREATE TABLE user_profiles (
  id                  uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id             uuid NOT NULL UNIQUE REFERENCES users(id) ON DELETE CASCADE,
  display_name        text NOT NULL CHECK (length(btrim(display_name)) BETWEEN 1 AND 50),
  username_normalized text NOT NULL UNIQUE
                      CHECK (username_normalized ~ '^[a-z][a-z0-9_.]{2,29}$'),
  avatar_object_key   text CHECK (length(avatar_object_key) <= 512),
  bio                 text CHECK (length(bio) <= 160),
  created_at          timestamptz NOT NULL DEFAULT now(),
  updated_at          timestamptz NOT NULL DEFAULT now()
);
-- Prefix search by username (LIKE 'abc%').
CREATE INDEX user_profiles_username_prefix_idx
  ON user_profiles (username_normalized text_pattern_ops);

CREATE TABLE username_history (
  id                  uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id             uuid REFERENCES users(id) ON DELETE SET NULL,
  username_normalized text NOT NULL,
  reserved_until      timestamptz NOT NULL,
  created_at          timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX username_history_username_idx ON username_history (username_normalized);
CREATE INDEX username_history_user_idx ON username_history (user_id);

CREATE TABLE user_privacy_settings (
  id                    uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id               uuid NOT NULL UNIQUE REFERENCES users(id) ON DELETE CASCADE,
  discoverable_by       text NOT NULL DEFAULT 'everyone' CHECK (discoverable_by IN ('everyone', 'contacts', 'nobody')),
  invitable_by          text NOT NULL DEFAULT 'everyone' CHECK (invitable_by IN ('everyone', 'contacts', 'nobody')),
  avatar_visibility     text NOT NULL DEFAULT 'everyone' CHECK (avatar_visibility IN ('everyone', 'contacts', 'nobody')),
  bio_visibility        text NOT NULL DEFAULT 'contacts' CHECK (bio_visibility IN ('everyone', 'contacts', 'nobody')),
  presence_visibility   text NOT NULL DEFAULT 'nobody' CHECK (presence_visibility IN ('everyone', 'contacts', 'nobody')),
  story_visibility      text NOT NULL DEFAULT 'contacts' CHECK (story_visibility IN ('everyone', 'contacts', 'nobody')),
  read_receipts_enabled boolean NOT NULL DEFAULT false,
  typing_enabled        boolean NOT NULL DEFAULT false,
  created_at            timestamptz NOT NULL DEFAULT now(),
  updated_at            timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE user_blocks (
  id         uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  blocker_id uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  blocked_id uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  scope      text NOT NULL DEFAULT 'all' CHECK (scope IN ('all', 'messages', 'calls', 'stories')),
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (blocker_id, blocked_id),
  CHECK (blocker_id <> blocked_id)
);
CREATE INDEX user_blocks_blocked_idx ON user_blocks (blocked_id);

CREATE TABLE user_reports (
  id          uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  reporter_id uuid REFERENCES users(id) ON DELETE SET NULL,
  reported_id uuid REFERENCES users(id) ON DELETE SET NULL,
  reason_code text NOT NULL CHECK (reason_code IN ('spam', 'harassment', 'impersonation', 'illegal_content', 'other')),
  details     text CHECK (length(details) <= 1000),
  status      text NOT NULL DEFAULT 'open' CHECK (status IN ('open', 'reviewing', 'actioned', 'dismissed')),
  expires_at  timestamptz NOT NULL DEFAULT now() + interval '365 days',
  created_at  timestamptz NOT NULL DEFAULT now(),
  updated_at  timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX user_reports_status_idx ON user_reports (status, created_at);
CREATE INDEX user_reports_reported_idx ON user_reports (reported_id);

CREATE TABLE user_devices (
  id                   uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id              uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  platform             text NOT NULL CHECK (platform IN ('android', 'ios', 'web')),
  display_name         text CHECK (length(display_name) <= 64),
  identity_public_key  bytea NOT NULL CHECK (octet_length(identity_public_key) BETWEEN 32 AND 2048),
  status               text NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'trusted', 'revoked')),
  last_active_on       date,
  revoked_at           timestamptz,
  created_at           timestamptz NOT NULL DEFAULT now(),
  updated_at           timestamptz NOT NULL DEFAULT now(),
  CHECK ((status = 'revoked') = (revoked_at IS NOT NULL))
);
CREATE INDEX user_devices_user_idx ON user_devices (user_id) WHERE status <> 'revoked';

CREATE TABLE device_sessions (
  id                 uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id            uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  device_id          uuid NOT NULL REFERENCES user_devices(id) ON DELETE CASCADE,
  family_id          uuid NOT NULL,
  refresh_token_hash bytea NOT NULL UNIQUE CHECK (octet_length(refresh_token_hash) = 32),
  rotated_at         timestamptz,
  revoked_at         timestamptz,
  expires_at         timestamptz NOT NULL,
  created_at         timestamptz NOT NULL DEFAULT now(),
  CHECK (expires_at > created_at)
);
CREATE INDEX device_sessions_user_idx ON device_sessions (user_id);
CREATE INDEX device_sessions_device_idx ON device_sessions (device_id);
CREATE INDEX device_sessions_family_idx ON device_sessions (family_id);
CREATE INDEX device_sessions_expiry_idx ON device_sessions (expires_at);

CREATE TABLE device_key_bundles (
  id          uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  device_id   uuid NOT NULL REFERENCES user_devices(id) ON DELETE CASCADE,
  kind        text NOT NULL CHECK (kind IN ('signed_prekey', 'one_time_prekey', 'last_resort_prekey', 'key_package')),
  key_id      bigint NOT NULL CHECK (key_id >= 0),
  public_data bytea NOT NULL CHECK (octet_length(public_data) BETWEEN 1 AND 65536),
  signature   bytea,
  consumed_at timestamptz,
  expires_at  timestamptz,
  created_at  timestamptz NOT NULL DEFAULT now(),
  UNIQUE (device_id, kind, key_id)
);
CREATE INDEX device_key_bundles_available_idx
  ON device_key_bundles (device_id, kind) WHERE consumed_at IS NULL;

CREATE TABLE key_transparency_records (
  id           uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id      uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  device_id    uuid REFERENCES user_devices(id) ON DELETE SET NULL,
  sequence     bigint NOT NULL CHECK (sequence > 0),
  change_type  text NOT NULL CHECK (change_type IN ('device_added', 'device_revoked', 'key_rotated')),
  key_hash     bytea NOT NULL CHECK (octet_length(key_hash) = 32),
  previous_hash bytea CHECK (octet_length(previous_hash) = 32),
  created_at   timestamptz NOT NULL DEFAULT now(),
  UNIQUE (user_id, sequence)
);

CREATE TABLE account_recovery_options (
  id                uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id           uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  method            text NOT NULL CHECK (method IN ('recovery_code', 'encrypted_backup')),
  verifier_hash     bytea,
  encrypted_payload bytea CHECK (octet_length(encrypted_payload) <= 1048576),
  created_at        timestamptz NOT NULL DEFAULT now(),
  updated_at        timestamptz NOT NULL DEFAULT now(),
  UNIQUE (user_id, method)
);

CREATE TRIGGER users_touch BEFORE UPDATE ON users FOR EACH ROW EXECUTE FUNCTION gudvib_touch_updated_at();
CREATE TRIGGER user_profiles_touch BEFORE UPDATE ON user_profiles FOR EACH ROW EXECUTE FUNCTION gudvib_touch_updated_at();
CREATE TRIGGER user_privacy_settings_touch BEFORE UPDATE ON user_privacy_settings FOR EACH ROW EXECUTE FUNCTION gudvib_touch_updated_at();
CREATE TRIGGER user_reports_touch BEFORE UPDATE ON user_reports FOR EACH ROW EXECUTE FUNCTION gudvib_touch_updated_at();
CREATE TRIGGER user_devices_touch BEFORE UPDATE ON user_devices FOR EACH ROW EXECUTE FUNCTION gudvib_touch_updated_at();
CREATE TRIGGER account_recovery_options_touch BEFORE UPDATE ON account_recovery_options FOR EACH ROW EXECUTE FUNCTION gudvib_touch_updated_at();

-- Down Migration
DROP TABLE account_recovery_options, key_transparency_records, device_key_bundles, device_sessions,
  user_devices, user_reports, user_blocks, user_privacy_settings, username_history, user_profiles,
  auth_identities, users;
DROP FUNCTION gudvib_touch_updated_at();
