-- Up Migration
-- Live broadcasts to one's connections. Only who may watch and until when: the
-- title and the key travel in encrypted messages, and nothing is recorded.
CREATE TABLE lives (
  id         uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  host_id    uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  device_id  uuid NOT NULL REFERENCES user_devices(id) ON DELETE CASCADE,
  video      boolean NOT NULL,
  -- The accounts that were told: the only ones let in.
  audience   uuid[] NOT NULL DEFAULT '{}',
  -- Last news from the device that broadcasts.
  seen_at    timestamptz NOT NULL DEFAULT now(),
  expires_at timestamptz NOT NULL DEFAULT now() + interval '6 hours',
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX lives_host_idx ON lives (host_id);
CREATE INDEX lives_audience_idx ON lives USING gin (audience);
CREATE INDEX lives_expiry_idx ON lives (expires_at);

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
    'abuse_limits', 'user_reports', 'support_requests', 'meetings', 'envelope_payloads', 'lives'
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
    'abuse_limits', 'user_reports', 'support_requests', 'meetings', 'envelope_payloads'
  ] LOOP
    EXECUTE format('DELETE FROM %I WHERE expires_at <= now()', t);
    GET DIAGNOSTICS deleted = ROW_COUNT;
    total := total + deleted;
  END LOOP;
  DELETE FROM username_history WHERE reserved_until <= now();
  GET DIAGNOSTICS deleted = ROW_COUNT;
  RETURN total + deleted;
END $$;
DROP TABLE lives;
