-- Up Migration

-- The owner of a group may be shown to everyone else as "Admin" alone.
ALTER TABLE chats ADD COLUMN owner_anonymous boolean NOT NULL DEFAULT false;
ALTER TABLE channels ADD COLUMN owner_anonymous boolean NOT NULL DEFAULT false;

-- Down Migration

ALTER TABLE channels DROP COLUMN owner_anonymous;
ALTER TABLE chats DROP COLUMN owner_anonymous;
