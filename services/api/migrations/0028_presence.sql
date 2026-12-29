-- Up Migration
-- Asked by the owner: « en ligne » and the last connection.
-- A device is online while its application says so and until this moment.
ALTER TABLE user_devices ADD COLUMN online_until timestamptz;
ALTER TABLE users ADD COLUMN last_seen_at timestamptz;
-- Shown to accepted connections unless a person hides it. The setting had no
-- effect before this, so no earlier « nobody » was a choice about anything.
ALTER TABLE user_privacy_settings ALTER COLUMN presence_visibility SET DEFAULT 'contacts';
UPDATE user_privacy_settings SET presence_visibility = 'contacts' WHERE presence_visibility = 'nobody';

-- Down Migration
ALTER TABLE user_privacy_settings ALTER COLUMN presence_visibility SET DEFAULT 'nobody';
ALTER TABLE users DROP COLUMN last_seen_at;
ALTER TABLE user_devices DROP COLUMN online_until;
