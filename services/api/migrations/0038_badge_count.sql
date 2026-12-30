-- Up Migration

-- Which waiting envelopes warned the person: their number is shown on the
-- icon of the application. The server still reads none of them.
ALTER TABLE message_envelopes ADD COLUMN notifies boolean NOT NULL DEFAULT false;

-- Down Migration

ALTER TABLE message_envelopes DROP COLUMN notifies;
