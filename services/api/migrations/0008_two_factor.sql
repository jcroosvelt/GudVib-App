-- Up Migration

-- Second factor: a 4 digit code asked when the account is opened on a new
-- installation. It is one more recovery option; verifier_hash holds its slow,
-- peppered hash.
ALTER TABLE account_recovery_options
  DROP CONSTRAINT account_recovery_options_method_check,
  ADD CONSTRAINT account_recovery_options_method_check
    CHECK (method IN ('recovery_code', 'encrypted_backup', 'sign_in_pin')),
  ADD COLUMN salt         bytea,
  ADD COLUMN failures     integer NOT NULL DEFAULT 0 CHECK (failures >= 0),
  ADD COLUMN lockouts     integer NOT NULL DEFAULT 0 CHECK (lockouts >= 0),
  ADD COLUMN locked_until timestamptz,
  -- Forgotten code: removed after this date unless a signed-in device shows up.
  ADD COLUMN reset_after  timestamptz;

-- Proves that a sign-in comes from the installation that already had this
-- device id (device ids themselves are visible to correspondents).
ALTER TABLE user_devices ADD COLUMN secret_hash bytea;

-- Down Migration

ALTER TABLE user_devices DROP COLUMN secret_hash;
DELETE FROM account_recovery_options WHERE method = 'sign_in_pin';
ALTER TABLE account_recovery_options
  DROP COLUMN reset_after,
  DROP COLUMN locked_until,
  DROP COLUMN lockouts,
  DROP COLUMN failures,
  DROP COLUMN salt,
  DROP CONSTRAINT account_recovery_options_method_check,
  ADD CONSTRAINT account_recovery_options_method_check
    CHECK (method IN ('recovery_code', 'encrypted_backup'));
