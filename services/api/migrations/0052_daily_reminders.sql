-- Up Migration

-- The version running on the phone, and the last day it was reminded.
ALTER TABLE push_tokens ADD COLUMN app_build integer;
ALTER TABLE push_tokens ADD COLUMN reminded_on date;

-- Down Migration

ALTER TABLE push_tokens DROP COLUMN reminded_on;
ALTER TABLE push_tokens DROP COLUMN app_build;
