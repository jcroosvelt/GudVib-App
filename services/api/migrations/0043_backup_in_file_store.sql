-- Up Migration
-- The sealed backup now lives in the file store (Cloudflare R2): the database
-- only keeps where it is.
ALTER TABLE account_recovery_options ADD COLUMN object_key uuid;

-- Down Migration
DELETE FROM account_recovery_options
  WHERE method = 'encrypted_backup' AND encrypted_payload IS NULL;
ALTER TABLE account_recovery_options DROP COLUMN object_key;
