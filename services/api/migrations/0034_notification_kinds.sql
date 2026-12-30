-- Up Migration

-- What a phone also wants to be told of. Off until the application says so:
-- an older one never chose these. A request for connection followed the
-- private conversations before: empty keeps it so.
ALTER TABLE push_tokens
  ADD COLUMN notify_channels boolean NOT NULL DEFAULT false,
  ADD COLUMN notify_statuses boolean NOT NULL DEFAULT false,
  ADD COLUMN notify_reactions boolean NOT NULL DEFAULT false,
  ADD COLUMN notify_joined boolean NOT NULL DEFAULT false,
  ADD COLUMN notify_requests boolean;

-- Down Migration

ALTER TABLE push_tokens
  DROP COLUMN notify_channels,
  DROP COLUMN notify_statuses,
  DROP COLUMN notify_reactions,
  DROP COLUMN notify_joined,
  DROP COLUMN notify_requests;
