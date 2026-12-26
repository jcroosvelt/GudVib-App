-- Up Migration

-- A device exists from sign-in; its identity key is published later, with the
-- end-to-end encryption work. A device without a key can never be trusted.
ALTER TABLE user_devices ALTER COLUMN identity_public_key DROP NOT NULL;
ALTER TABLE user_devices ADD CONSTRAINT user_devices_trusted_has_key
  CHECK (status <> 'trusted' OR identity_public_key IS NOT NULL);

-- Down Migration

ALTER TABLE user_devices DROP CONSTRAINT user_devices_trusted_has_key;
DELETE FROM user_devices WHERE identity_public_key IS NULL;
ALTER TABLE user_devices ALTER COLUMN identity_public_key SET NOT NULL;
