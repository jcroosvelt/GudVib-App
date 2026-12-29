-- Up Migration
-- The profile photo is small (a few tens of kB), so it lives here rather than in
-- file storage. Unlike messages it is not end-to-end encrypted: it is shown to
-- whoever the owner's privacy setting allows.
CREATE TABLE user_avatars (
  id         uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id    uuid NOT NULL UNIQUE REFERENCES users(id) ON DELETE CASCADE,
  image      bytea NOT NULL CHECK (octet_length(image) BETWEEN 1 AND 102400),
  version    integer NOT NULL DEFAULT 1 CHECK (version > 0),
  created_at timestamptz NOT NULL DEFAULT now()
);

-- Only ever given back to their owner.
CREATE TABLE user_details (
  id            uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id       uuid NOT NULL UNIQUE REFERENCES users(id) ON DELETE CASCADE,
  first_name    text CHECK (length(first_name) <= 60),
  last_name     text CHECK (length(last_name) <= 60),
  birth_date    date CHECK (birth_date > '1900-01-01'),
  contact_email text CHECK (length(contact_email) <= 254),
  city          text CHECK (length(city) <= 80),
  situation     text CHECK (situation IN ('single', 'relationship', 'married', 'other')),
  created_at    timestamptz NOT NULL DEFAULT now()
);

-- People an account chose to keep, found by username: there are no phone numbers.
CREATE TABLE user_contacts (
  id         uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_id   uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  contact_id uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (owner_id, contact_id),
  CHECK (owner_id <> contact_id)
);
CREATE INDEX user_contacts_contact_idx ON user_contacts (contact_id);

CREATE TABLE support_requests (
  id         uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id    uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  category   text NOT NULL CHECK (category IN ('help', 'bug', 'idea', 'other')),
  details    text NOT NULL CHECK (length(btrim(details)) BETWEEN 1 AND 2000),
  expires_at timestamptz NOT NULL DEFAULT now() + interval '180 days',
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX support_requests_expiry_idx ON support_requests (expires_at);

CREATE OR REPLACE FUNCTION gudvib_purge_expired() RETURNS bigint LANGUAGE plpgsql AS $$
DECLARE
  t       text;
  deleted bigint;
  total   bigint := 0;
BEGIN
  FOREACH t IN ARRAY ARRAY[
    'device_sessions', 'device_key_bundles', 'chat_invitations', 'message_envelopes',
    'message_delivery_receipts', 'message_read_receipts', 'message_edits_deletes',
    'message_attachments', 'group_change_events', 'story_media',
    'story_views', 'stories', 'call_signaling_events', 'call_sessions', 'push_tokens',
    'user_presence', 'typing_indicators', 'rate_limit_counters', 'security_events',
    'admin_audit_logs', 'data_deletion_jobs', 'user_export_jobs', 'service_health_events',
    'abuse_limits', 'user_reports', 'support_requests', 'meetings'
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
CREATE OR REPLACE FUNCTION gudvib_purge_expired() RETURNS bigint LANGUAGE plpgsql AS $$
DECLARE
  t       text;
  deleted bigint;
  total   bigint := 0;
BEGIN
  FOREACH t IN ARRAY ARRAY[
    'device_sessions', 'device_key_bundles', 'chat_invitations', 'message_envelopes',
    'message_delivery_receipts', 'message_read_receipts', 'message_edits_deletes',
    'message_attachments', 'group_change_events', 'story_media',
    'story_views', 'stories', 'call_signaling_events', 'call_sessions', 'push_tokens',
    'user_presence', 'typing_indicators', 'rate_limit_counters', 'security_events',
    'admin_audit_logs', 'data_deletion_jobs', 'user_export_jobs', 'service_health_events',
    'abuse_limits', 'user_reports', 'meetings'
  ] LOOP
    EXECUTE format('DELETE FROM %I WHERE expires_at <= now()', t);
    GET DIAGNOSTICS deleted = ROW_COUNT;
    total := total + deleted;
  END LOOP;
  DELETE FROM username_history WHERE reserved_until <= now();
  GET DIAGNOSTICS deleted = ROW_COUNT;
  RETURN total + deleted;
END $$;
DROP TABLE support_requests, user_contacts, user_details, user_avatars;
