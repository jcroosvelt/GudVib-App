-- Up Migration
-- A phone that writes its own notifications (name, text, actions) is sent data
-- only; older applications keep the neutral notification shown by the system.
ALTER TABLE push_tokens ADD COLUMN rich boolean NOT NULL DEFAULT false;
-- The end of Premium is announced once for each date of end.
ALTER TABLE users ADD COLUMN premium_warned_for timestamptz;

-- Down Migration
ALTER TABLE users DROP COLUMN premium_warned_for;
ALTER TABLE push_tokens DROP COLUMN rich;
