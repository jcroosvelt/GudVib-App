-- Up Migration
-- Lot 1 — push, ephemeral state, operations (tables 35-48) and the retention job.

CREATE TABLE push_tokens (
  id         uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  device_id  uuid NOT NULL REFERENCES user_devices(id) ON DELETE CASCADE,
  provider   text NOT NULL CHECK (provider IN ('fcm', 'apns')),
  token      text NOT NULL CHECK (length(token) BETWEEN 1 AND 4096),
  revoked_at timestamptz,
  expires_at timestamptz NOT NULL DEFAULT now() + interval '90 days',
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (provider, token)
);
CREATE INDEX push_tokens_device_idx ON push_tokens (device_id);
CREATE INDEX push_tokens_expiry_idx ON push_tokens (expires_at);

CREATE TABLE notification_preferences (
  id              uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id         uuid NOT NULL UNIQUE REFERENCES users(id) ON DELETE CASCADE,
  show_preview    boolean NOT NULL DEFAULT false,
  messages        boolean NOT NULL DEFAULT true,
  groups          boolean NOT NULL DEFAULT true,
  stories         boolean NOT NULL DEFAULT false,
  calls           boolean NOT NULL DEFAULT true,
  muted_until     timestamptz,
  created_at      timestamptz NOT NULL DEFAULT now(),
  updated_at      timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE user_presence (
  id         uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  device_id  uuid NOT NULL UNIQUE REFERENCES user_devices(id) ON DELETE CASCADE,
  expires_at timestamptz NOT NULL DEFAULT now() + interval '60 seconds',
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX user_presence_expiry_idx ON user_presence (expires_at);

CREATE TABLE typing_indicators (
  id         uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  chat_id    uuid NOT NULL REFERENCES chats(id) ON DELETE CASCADE,
  device_id  uuid NOT NULL REFERENCES user_devices(id) ON DELETE CASCADE,
  expires_at timestamptz NOT NULL DEFAULT now() + interval '10 seconds',
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (chat_id, device_id)
);
CREATE INDEX typing_indicators_expiry_idx ON typing_indicators (expires_at);

CREATE TABLE sync_cursors (
  id               uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  device_id        uuid NOT NULL REFERENCES user_devices(id) ON DELETE CASCADE,
  chat_id          uuid NOT NULL REFERENCES chats(id) ON DELETE CASCADE,
  last_envelope_id uuid,
  created_at       timestamptz NOT NULL DEFAULT now(),
  updated_at       timestamptz NOT NULL DEFAULT now(),
  UNIQUE (device_id, chat_id)
);

CREATE TABLE rate_limit_counters (
  id           uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  -- Keyed hash of (account | device | IP, action): no raw identifier.
  key_hash     bytea NOT NULL CHECK (octet_length(key_hash) = 32),
  window_start timestamptz NOT NULL,
  hits         integer NOT NULL DEFAULT 1 CHECK (hits > 0),
  expires_at   timestamptz NOT NULL,
  created_at   timestamptz NOT NULL DEFAULT now(),
  UNIQUE (key_hash, window_start)
);
CREATE INDEX rate_limit_counters_expiry_idx ON rate_limit_counters (expires_at);

CREATE TABLE security_events (
  id         uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id    uuid REFERENCES users(id) ON DELETE CASCADE,
  event_code text NOT NULL CHECK (event_code ~ '^[a-z_.]{3,64}$'),
  expires_at timestamptz NOT NULL DEFAULT now() + interval '90 days',
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX security_events_user_idx ON security_events (user_id, created_at);
CREATE INDEX security_events_expiry_idx ON security_events (expires_at);

CREATE TABLE admin_audit_logs (
  id          uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  admin_ref   text NOT NULL CHECK (length(admin_ref) BETWEEN 1 AND 128),
  action_code text NOT NULL CHECK (action_code ~ '^[a-z_.]{3,64}$'),
  target_id   uuid,
  expires_at  timestamptz NOT NULL DEFAULT now() + interval '365 days',
  created_at  timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX admin_audit_logs_expiry_idx ON admin_audit_logs (expires_at);

CREATE TABLE data_deletion_jobs (
  id           uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  -- Deliberately no foreign key: the job outlives the account it deletes.
  user_id      uuid NOT NULL,
  status       text NOT NULL DEFAULT 'scheduled' CHECK (status IN ('scheduled', 'running', 'completed', 'failed', 'cancelled')),
  scheduled_at timestamptz NOT NULL,
  completed_at timestamptz,
  expires_at   timestamptz NOT NULL DEFAULT now() + interval '90 days',
  created_at   timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX data_deletion_jobs_status_idx ON data_deletion_jobs (status, scheduled_at);

CREATE TABLE user_export_jobs (
  id         uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id    uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  status     text NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'running', 'ready', 'failed')),
  object_key text CHECK (length(object_key) <= 512),
  expires_at timestamptz NOT NULL DEFAULT now() + interval '7 days',
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX user_export_jobs_user_idx ON user_export_jobs (user_id);
CREATE INDEX user_export_jobs_expiry_idx ON user_export_jobs (expires_at);

CREATE TABLE feature_flags (
  id              uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  key             text NOT NULL UNIQUE CHECK (key ~ '^[a-z0-9_.]{2,64}$'),
  enabled         boolean NOT NULL DEFAULT false,
  rollout_percent smallint NOT NULL DEFAULT 0 CHECK (rollout_percent BETWEEN 0 AND 100),
  created_at      timestamptz NOT NULL DEFAULT now(),
  updated_at      timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE app_versions (
  id                uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  platform          text NOT NULL UNIQUE CHECK (platform IN ('android', 'ios', 'web')),
  minimum_version   text NOT NULL CHECK (minimum_version ~ '^\d{1,5}\.\d{1,5}\.\d{1,5}$'),
  latest_version    text NOT NULL CHECK (latest_version ~ '^\d{1,5}\.\d{1,5}\.\d{1,5}$'),
  created_at        timestamptz NOT NULL DEFAULT now(),
  updated_at        timestamptz NOT NULL DEFAULT now()
);
-- Reference data required by GET /v1/meta/compatibility.
INSERT INTO app_versions (platform, minimum_version, latest_version) VALUES
  ('android', '0.1.0', '0.1.0'),
  ('ios', '0.1.0', '0.1.0'),
  ('web', '0.1.0', '0.1.0');

CREATE TABLE service_health_events (
  id         uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  component  text NOT NULL CHECK (length(component) BETWEEN 1 AND 64),
  event_code text NOT NULL CHECK (event_code ~ '^[a-z_.]{3,64}$'),
  expires_at timestamptz NOT NULL DEFAULT now() + interval '14 days',
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX service_health_events_expiry_idx ON service_health_events (expires_at);

CREATE TABLE abuse_limits (
  id          uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id     uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  restriction text NOT NULL CHECK (restriction IN ('search', 'invite', 'message', 'call', 'upload')),
  reason_code text NOT NULL CHECK (reason_code ~ '^[a-z_.]{3,64}$'),
  expires_at  timestamptz NOT NULL,
  created_at  timestamptz NOT NULL DEFAULT now(),
  UNIQUE (user_id, restriction)
);
CREATE INDEX abuse_limits_expiry_idx ON abuse_limits (expires_at);

CREATE TRIGGER notification_preferences_touch BEFORE UPDATE ON notification_preferences FOR EACH ROW EXECUTE FUNCTION gudvib_touch_updated_at();
CREATE TRIGGER sync_cursors_touch BEFORE UPDATE ON sync_cursors FOR EACH ROW EXECUTE FUNCTION gudvib_touch_updated_at();
CREATE TRIGGER feature_flags_touch BEFORE UPDATE ON feature_flags FOR EACH ROW EXECUTE FUNCTION gudvib_touch_updated_at();
CREATE TRIGGER app_versions_touch BEFORE UPDATE ON app_versions FOR EACH ROW EXECUTE FUNCTION gudvib_touch_updated_at();

-- Retention: deletes every expired row. Object storage cleanup is a separate
-- job, added with media uploads (Lot 5): it must remove objects before rows.
CREATE FUNCTION gudvib_purge_expired() RETURNS bigint LANGUAGE plpgsql AS $$
DECLARE
  t       text;
  deleted bigint;
  total   bigint := 0;
BEGIN
  FOREACH t IN ARRAY ARRAY[
    'device_sessions', 'device_key_bundles', 'chat_invitations', 'message_envelopes',
    'message_delivery_receipts', 'message_read_receipts', 'message_edits_deletes',
    'attachment_uploads', 'message_attachments', 'group_change_events', 'story_media',
    'story_views', 'stories', 'call_signaling_events', 'call_sessions', 'push_tokens',
    'user_presence', 'typing_indicators', 'rate_limit_counters', 'security_events',
    'admin_audit_logs', 'data_deletion_jobs', 'user_export_jobs', 'service_health_events',
    'abuse_limits', 'user_reports'
  ] LOOP
    EXECUTE format('DELETE FROM %I WHERE expires_at <= now()', t);
    GET DIAGNOSTICS deleted = ROW_COUNT;
    total := total + deleted;
  END LOOP;
  DELETE FROM username_history WHERE reserved_until <= now();
  GET DIAGNOSTICS deleted = ROW_COUNT;
  RETURN total + deleted;
END $$;

-- Down Migration
DROP FUNCTION gudvib_purge_expired();
DROP TABLE abuse_limits, service_health_events, app_versions, feature_flags, user_export_jobs,
  data_deletion_jobs, admin_audit_logs, security_events, rate_limit_counters, sync_cursors,
  typing_indicators, user_presence, notification_preferences, push_tokens;
