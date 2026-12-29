-- Up Migration
-- A public group is run like a channel, except that every member writes. Like a
-- channel, and unlike a private group, it is not encrypted end to end.
ALTER TABLE channels ADD COLUMN kind text NOT NULL DEFAULT 'channel'
  CHECK (kind IN ('channel', 'group'));
-- Those put out of a group are remembered, so that they cannot walk back in.
ALTER TABLE channel_members DROP CONSTRAINT channel_members_role_check;
ALTER TABLE channel_members ADD CONSTRAINT channel_members_role_check
  CHECK (role IN ('owner', 'admin', 'subscriber', 'banned'));

-- Down Migration
DELETE FROM channel_members WHERE role = 'banned';
ALTER TABLE channel_members DROP CONSTRAINT channel_members_role_check;
ALTER TABLE channel_members ADD CONSTRAINT channel_members_role_check
  CHECK (role IN ('owner', 'admin', 'subscriber'));
ALTER TABLE channels DROP COLUMN kind;
