-- Up Migration
-- Asked by the owner: read receipts and the typing indicator are on unless a
-- person turns them off.
ALTER TABLE user_privacy_settings ALTER COLUMN read_receipts_enabled SET DEFAULT true;
ALTER TABLE user_privacy_settings ALTER COLUMN typing_enabled SET DEFAULT true;
-- Only rows nobody ever changed: a choice already made is kept.
UPDATE user_privacy_settings SET read_receipts_enabled = true, typing_enabled = true WHERE updated_at = created_at;

-- Down Migration
ALTER TABLE user_privacy_settings ALTER COLUMN read_receipts_enabled SET DEFAULT false;
ALTER TABLE user_privacy_settings ALTER COLUMN typing_enabled SET DEFAULT false;
