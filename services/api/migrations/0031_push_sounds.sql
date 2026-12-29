-- Up Migration
-- The sounds a phone chose, so that a notification received while the
-- application is closed rings with them. Null: a version that has none.
ALTER TABLE push_tokens
  ADD COLUMN tone_direct smallint CHECK (tone_direct BETWEEN 0 AND 20),
  ADD COLUMN tone_groups smallint CHECK (tone_groups BETWEEN 0 AND 20),
  ADD COLUMN ringtone smallint CHECK (ringtone BETWEEN 0 AND 20);

-- Down Migration
ALTER TABLE push_tokens
  DROP COLUMN tone_direct,
  DROP COLUMN tone_groups,
  DROP COLUMN ringtone;
