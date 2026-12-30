-- Up Migration

-- A sound picked among the files of the phone is numbered after that file:
-- far beyond the dozen sounds of the application.
ALTER TABLE push_tokens
  DROP CONSTRAINT push_tokens_tone_direct_check,
  DROP CONSTRAINT push_tokens_tone_groups_check,
  DROP CONSTRAINT push_tokens_ringtone_check,
  ALTER COLUMN tone_direct TYPE integer,
  ALTER COLUMN tone_groups TYPE integer,
  ALTER COLUMN ringtone TYPE integer,
  ADD CONSTRAINT push_tokens_tone_direct_check CHECK (tone_direct >= 0),
  ADD CONSTRAINT push_tokens_tone_groups_check CHECK (tone_groups >= 0),
  ADD CONSTRAINT push_tokens_ringtone_check CHECK (ringtone >= 0);

-- Down Migration

UPDATE push_tokens SET tone_direct = 1 WHERE tone_direct > 20;
UPDATE push_tokens SET tone_groups = 1 WHERE tone_groups > 20;
UPDATE push_tokens SET ringtone = 1 WHERE ringtone > 20;
ALTER TABLE push_tokens
  DROP CONSTRAINT push_tokens_tone_direct_check,
  DROP CONSTRAINT push_tokens_tone_groups_check,
  DROP CONSTRAINT push_tokens_ringtone_check,
  ALTER COLUMN tone_direct TYPE smallint,
  ALTER COLUMN tone_groups TYPE smallint,
  ALTER COLUMN ringtone TYPE smallint,
  ADD CONSTRAINT push_tokens_tone_direct_check CHECK (tone_direct BETWEEN 0 AND 20),
  ADD CONSTRAINT push_tokens_tone_groups_check CHECK (tone_groups BETWEEN 0 AND 20),
  ADD CONSTRAINT push_tokens_ringtone_check CHECK (ringtone BETWEEN 0 AND 20);
