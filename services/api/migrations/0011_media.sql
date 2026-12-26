-- Up Migration
-- Files are encrypted on the device before they reach the storage: the server
-- only knows their size, their digest and which conversations may fetch them.
ALTER TABLE attachment_uploads
  DROP CONSTRAINT attachment_uploads_byte_size_check,
  -- 250 MB and the authentication tags; the configured limit is lower.
  ADD CONSTRAINT attachment_uploads_byte_size_check CHECK (byte_size BETWEEN 1 AND 263000000),
  -- How long the file stays once complete.
  ADD COLUMN keep_seconds integer NOT NULL DEFAULT 2592000 CHECK (keep_seconds > 0);

-- One file may be shared with several conversations (a status, a forward).
ALTER TABLE message_attachments
  DROP CONSTRAINT message_attachments_object_key_key,
  ADD CONSTRAINT message_attachments_object_chat_key UNIQUE (object_key, chat_id);

-- Expired uploads are swept by the API, which must erase the stored file first.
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
DELETE FROM message_attachments a USING message_attachments b
  WHERE a.object_key = b.object_key AND a.id > b.id;
ALTER TABLE message_attachments
  DROP CONSTRAINT message_attachments_object_chat_key,
  ADD CONSTRAINT message_attachments_object_key_key UNIQUE (object_key);
DELETE FROM attachment_uploads WHERE byte_size > 104857600;
ALTER TABLE attachment_uploads
  DROP COLUMN keep_seconds,
  DROP CONSTRAINT attachment_uploads_byte_size_check,
  ADD CONSTRAINT attachment_uploads_byte_size_check CHECK (byte_size BETWEEN 1 AND 104857600);
