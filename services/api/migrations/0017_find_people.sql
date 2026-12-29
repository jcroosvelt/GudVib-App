-- Up Migration

-- Finding someone by their Google address or their phone number. The address
-- itself is not kept: only a keyed fingerprint of the one Google verified.
ALTER TABLE auth_identities ADD COLUMN email_hash text;
CREATE INDEX auth_identities_email_hash_idx ON auth_identities (email_hash);

-- Optional, typed by its owner and not verified by SMS. The number is never
-- kept: a keyed fingerprint to be found by, and two digits to recognise it.
ALTER TABLE user_details ADD COLUMN phone_hash text;
ALTER TABLE user_details ADD COLUMN phone_end text CHECK (phone_end ~ '^[0-9]{2}$');
CREATE INDEX user_details_phone_hash_idx ON user_details (phone_hash);

-- Down Migration

ALTER TABLE user_details DROP COLUMN phone_end;
ALTER TABLE user_details DROP COLUMN phone_hash;
ALTER TABLE auth_identities DROP COLUMN email_hash;
