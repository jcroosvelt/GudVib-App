-- Up Migration
-- The key of the copy each phone keeps in a folder of its own files, sealed
-- with the server's secret. The server never has that copy.
ALTER TABLE account_recovery_options
  DROP CONSTRAINT account_recovery_options_method_check,
  ADD CONSTRAINT account_recovery_options_method_check
    CHECK (method IN ('recovery_code', 'encrypted_backup', 'sign_in_pin', 'local_copy_key'));

-- Down Migration
DELETE FROM account_recovery_options WHERE method = 'local_copy_key';
ALTER TABLE account_recovery_options
  DROP CONSTRAINT account_recovery_options_method_check,
  ADD CONSTRAINT account_recovery_options_method_check
    CHECK (method IN ('recovery_code', 'encrypted_backup', 'sign_in_pin'));
