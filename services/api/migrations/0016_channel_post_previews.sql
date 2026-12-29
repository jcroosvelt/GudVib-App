-- Up Migration

-- The preview of a link, made by the publisher's device: subscribers ask nothing
-- of the linked site, which therefore never learns who reads the channel.
ALTER TABLE channel_posts ADD COLUMN link_preview jsonb;

-- Down Migration

ALTER TABLE channel_posts DROP COLUMN link_preview;
