-- Up Migration

-- A meeting is a short-lived code. Audio and video go through the media server,
-- encrypted on the devices with a key this database never sees.
CREATE TABLE meetings (
  id         uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  code       text NOT NULL UNIQUE CHECK (code ~ '^[a-z]{3}-[a-z]{4}-[a-z]{3}$'),
  host_id    uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  -- People the host put out: they get no new access.
  removed    uuid[] NOT NULL DEFAULT '{}',
  expires_at timestamptz NOT NULL DEFAULT now() + interval '24 hours',
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX meetings_expiry_idx ON meetings (expires_at);

CREATE OR REPLACE FUNCTION gudvib_purge_expired() RETURNS bigint LANGUAGE plpgsql AS $$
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
DROP TABLE meetings;
