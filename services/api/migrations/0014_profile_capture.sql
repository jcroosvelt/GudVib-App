-- Up Migration
-- Whether the app of someone looking at this profile may capture the screen.
ALTER TABLE user_privacy_settings ADD COLUMN profile_capture_enabled boolean NOT NULL DEFAULT true;

-- Down Migration
ALTER TABLE user_privacy_settings DROP COLUMN profile_capture_enabled;
