-- Up Migration
-- Lot 1 — chats, messages, attachments, groups (tables 13-26).
-- The server only ever stores opaque ciphertext. There is no plaintext body column.

CREATE TABLE chats (
  id                  uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  kind                text NOT NULL CHECK (kind IN ('direct', 'group')),
  -- Hash of the sorted pair of user ids: at most one direct chat per pair.
  direct_key          bytea UNIQUE CHECK (octet_length(direct_key) = 32),
  disappearing_seconds integer CHECK (disappearing_seconds > 0),
  created_at          timestamptz NOT NULL DEFAULT now(),
  updated_at          timestamptz NOT NULL DEFAULT now(),
  CHECK ((kind = 'direct') = (direct_key IS NOT NULL))
);

CREATE TABLE chat_members (
  id         uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  chat_id    uuid NOT NULL REFERENCES chats(id) ON DELETE CASCADE,
  user_id    uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  role       text NOT NULL DEFAULT 'member' CHECK (role IN ('owner', 'admin', 'member')),
  joined_at  timestamptz NOT NULL DEFAULT now(),
  left_at    timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (chat_id, user_id)
);
CREATE INDEX chat_members_active_user_idx ON chat_members (user_id) WHERE left_at IS NULL;

CREATE TABLE chat_invitations (
  id         uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  chat_id    uuid NOT NULL REFERENCES chats(id) ON DELETE CASCADE,
  inviter_id uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  invitee_id uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  status     text NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'accepted', 'declined', 'revoked')),
  expires_at timestamptz NOT NULL DEFAULT now() + interval '7 days',
  created_at timestamptz NOT NULL DEFAULT now(),
  CHECK (inviter_id <> invitee_id)
);
CREATE UNIQUE INDEX chat_invitations_pending_idx ON chat_invitations (chat_id, invitee_id) WHERE status = 'pending';
CREATE INDEX chat_invitations_invitee_idx ON chat_invitations (invitee_id);
CREATE INDEX chat_invitations_expiry_idx ON chat_invitations (expires_at);

CREATE TABLE message_envelopes (
  id                  uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  chat_id             uuid NOT NULL REFERENCES chats(id) ON DELETE CASCADE,
  sender_device_id    uuid REFERENCES user_devices(id) ON DELETE SET NULL,
  -- NULL for a single group ciphertext (MLS); set for per-device ciphertexts.
  recipient_device_id uuid REFERENCES user_devices(id) ON DELETE CASCADE,
  client_message_id   uuid NOT NULL,
  protocol_version    smallint NOT NULL CHECK (protocol_version > 0),
  ciphertext          bytea NOT NULL CHECK (octet_length(ciphertext) BETWEEN 1 AND 65536),
  expires_at          timestamptz NOT NULL DEFAULT now() + interval '30 days',
  created_at          timestamptz NOT NULL DEFAULT now(),
  -- Idempotent sends: the same device cannot store a message twice.
  UNIQUE NULLS NOT DISTINCT (sender_device_id, client_message_id, recipient_device_id)
);
CREATE INDEX message_envelopes_chat_idx ON message_envelopes (chat_id, created_at, id);
CREATE INDEX message_envelopes_recipient_idx ON message_envelopes (recipient_device_id, created_at);
CREATE INDEX message_envelopes_expiry_idx ON message_envelopes (expires_at);

CREATE TABLE message_delivery_receipts (
  id           uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  envelope_id  uuid NOT NULL REFERENCES message_envelopes(id) ON DELETE CASCADE,
  device_id    uuid NOT NULL REFERENCES user_devices(id) ON DELETE CASCADE,
  delivered_at timestamptz NOT NULL DEFAULT now(),
  expires_at   timestamptz NOT NULL DEFAULT now() + interval '30 days',
  created_at   timestamptz NOT NULL DEFAULT now(),
  UNIQUE (envelope_id, device_id)
);
CREATE INDEX message_delivery_receipts_expiry_idx ON message_delivery_receipts (expires_at);

CREATE TABLE message_read_receipts (
  id          uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  envelope_id uuid NOT NULL REFERENCES message_envelopes(id) ON DELETE CASCADE,
  user_id     uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  read_at     timestamptz NOT NULL DEFAULT now(),
  expires_at  timestamptz NOT NULL DEFAULT now() + interval '7 days',
  created_at  timestamptz NOT NULL DEFAULT now(),
  UNIQUE (envelope_id, user_id)
);
CREATE INDEX message_read_receipts_expiry_idx ON message_read_receipts (expires_at);

CREATE TABLE message_reactions (
  id                 uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  envelope_id        uuid NOT NULL REFERENCES message_envelopes(id) ON DELETE CASCADE,
  user_id            uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  encrypted_reaction bytea NOT NULL CHECK (octet_length(encrypted_reaction) BETWEEN 1 AND 1024),
  removed_at         timestamptz,
  created_at         timestamptz NOT NULL DEFAULT now(),
  UNIQUE (envelope_id, user_id)
);

CREATE TABLE message_edits_deletes (
  id                uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  chat_id           uuid NOT NULL REFERENCES chats(id) ON DELETE CASCADE,
  target_message_id uuid NOT NULL,
  actor_device_id   uuid REFERENCES user_devices(id) ON DELETE SET NULL,
  action            text NOT NULL CHECK (action IN ('edit', 'delete')),
  version           integer NOT NULL CHECK (version > 0),
  ciphertext        bytea CHECK (octet_length(ciphertext) <= 65536),
  expires_at        timestamptz NOT NULL DEFAULT now() + interval '30 days',
  created_at        timestamptz NOT NULL DEFAULT now(),
  UNIQUE (chat_id, target_message_id, version),
  CHECK ((action = 'edit') = (ciphertext IS NOT NULL))
);
CREATE INDEX message_edits_deletes_expiry_idx ON message_edits_deletes (expires_at);

CREATE TABLE attachment_uploads (
  id           uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id      uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  object_key   text NOT NULL UNIQUE CHECK (length(object_key) <= 512),
  byte_size    bigint NOT NULL CHECK (byte_size BETWEEN 1 AND 104857600),
  status       text NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'completed', 'aborted')),
  expires_at   timestamptz NOT NULL DEFAULT now() + interval '1 hour',
  created_at   timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX attachment_uploads_user_idx ON attachment_uploads (user_id);
CREATE INDEX attachment_uploads_expiry_idx ON attachment_uploads (expires_at);

-- The media key travels inside the E2EE message, never here.
CREATE TABLE message_attachments (
  id            uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  chat_id       uuid NOT NULL REFERENCES chats(id) ON DELETE CASCADE,
  uploader_id   uuid REFERENCES users(id) ON DELETE SET NULL,
  object_key    text NOT NULL UNIQUE CHECK (length(object_key) <= 512),
  byte_size     bigint NOT NULL CHECK (byte_size > 0),
  digest_sha256 bytea NOT NULL CHECK (octet_length(digest_sha256) = 32),
  expires_at    timestamptz NOT NULL DEFAULT now() + interval '30 days',
  created_at    timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX message_attachments_chat_idx ON message_attachments (chat_id);
CREATE INDEX message_attachments_expiry_idx ON message_attachments (expires_at);

CREATE TABLE group_metadata (
  id                 uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  chat_id            uuid NOT NULL UNIQUE REFERENCES chats(id) ON DELETE CASCADE,
  -- Name, avatar reference and settings are encrypted for the members.
  encrypted_metadata bytea NOT NULL CHECK (octet_length(encrypted_metadata) BETWEEN 1 AND 65536),
  version            integer NOT NULL DEFAULT 1 CHECK (version > 0),
  created_at         timestamptz NOT NULL DEFAULT now(),
  updated_at         timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE group_roles_permissions (
  id         uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  chat_id    uuid NOT NULL REFERENCES chats(id) ON DELETE CASCADE,
  role       text NOT NULL CHECK (role IN ('owner', 'admin', 'member')),
  permission text NOT NULL CHECK (permission IN ('invite', 'remove_member', 'edit_metadata', 'send_messages', 'manage_roles')),
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (chat_id, role, permission)
);

CREATE TABLE group_key_epochs (
  id         uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  chat_id    uuid NOT NULL REFERENCES chats(id) ON DELETE CASCADE,
  epoch      bigint NOT NULL CHECK (epoch >= 0),
  state      text NOT NULL DEFAULT 'active' CHECK (state IN ('active', 'superseded')),
  commit_message bytea CHECK (octet_length(commit_message) <= 1048576),
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (chat_id, epoch)
);
CREATE UNIQUE INDEX group_key_epochs_one_active_idx ON group_key_epochs (chat_id) WHERE state = 'active';

CREATE TABLE group_change_events (
  id             uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  chat_id        uuid NOT NULL REFERENCES chats(id) ON DELETE CASCADE,
  actor_id       uuid REFERENCES users(id) ON DELETE SET NULL,
  target_user_id uuid REFERENCES users(id) ON DELETE SET NULL,
  change_type    text NOT NULL CHECK (change_type IN ('member_added', 'member_removed', 'member_left', 'role_changed', 'metadata_changed')),
  expires_at     timestamptz NOT NULL DEFAULT now() + interval '90 days',
  created_at     timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX group_change_events_chat_idx ON group_change_events (chat_id, created_at);
CREATE INDEX group_change_events_expiry_idx ON group_change_events (expires_at);

CREATE TRIGGER chats_touch BEFORE UPDATE ON chats FOR EACH ROW EXECUTE FUNCTION gudvib_touch_updated_at();
CREATE TRIGGER group_metadata_touch BEFORE UPDATE ON group_metadata FOR EACH ROW EXECUTE FUNCTION gudvib_touch_updated_at();

-- Down Migration
DROP TABLE group_change_events, group_key_epochs, group_roles_permissions, group_metadata,
  message_attachments, attachment_uploads, message_edits_deletes, message_reactions,
  message_read_receipts, message_delivery_receipts, message_envelopes, chat_invitations,
  chat_members, chats;
