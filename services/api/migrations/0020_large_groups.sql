-- Up Migration
-- In a large group the same ciphertext goes to thousands of devices: it is kept
-- once, and each envelope points to it.
CREATE TABLE envelope_payloads (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  ciphertext bytea NOT NULL CHECK (octet_length(ciphertext) BETWEEN 1 AND 3145728),
  expires_at timestamptz NOT NULL DEFAULT now() + interval '30 days',
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX envelope_payloads_expiry_idx ON envelope_payloads (expires_at);

ALTER TABLE message_envelopes
  ADD COLUMN payload_id uuid REFERENCES envelope_payloads (id) ON DELETE CASCADE,
  ALTER COLUMN ciphertext DROP NOT NULL,
  ADD CONSTRAINT message_envelopes_one_content
    CHECK ((ciphertext IS NULL) <> (payload_id IS NULL));
CREATE INDEX message_envelopes_payload_idx ON message_envelopes (payload_id);

-- A change to a large group is larger than the first version allowed.
ALTER TABLE group_key_epochs
  DROP CONSTRAINT group_key_epochs_commit_message_check,
  ADD CONSTRAINT group_key_epochs_commit_message_check
    CHECK (octet_length(commit_message) <= 3145728);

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
DELETE FROM message_envelopes WHERE payload_id IS NOT NULL;
ALTER TABLE message_envelopes
  DROP CONSTRAINT message_envelopes_one_content,
  DROP COLUMN payload_id,
  ALTER COLUMN ciphertext SET NOT NULL;
DROP TABLE envelope_payloads;
UPDATE group_key_epochs SET commit_message = NULL WHERE octet_length(commit_message) > 1048576;
ALTER TABLE group_key_epochs
  DROP CONSTRAINT group_key_epochs_commit_message_check,
  ADD CONSTRAINT group_key_epochs_commit_message_check
    CHECK (octet_length(commit_message) <= 1048576);
