-- Up Migration

-- Tells the devices of someone taken out of a group that they are out.
ALTER TABLE message_envelopes
  DROP CONSTRAINT message_envelopes_kind_check,
  ADD CONSTRAINT message_envelopes_kind_check
    CHECK (kind IN ('message', 'commit', 'welcome', 'removed'));

-- Down Migration

DELETE FROM message_envelopes WHERE kind = 'removed';

ALTER TABLE message_envelopes
  DROP CONSTRAINT message_envelopes_kind_check,
  ADD CONSTRAINT message_envelopes_kind_check
    CHECK (kind IN ('message', 'commit', 'welcome'));
