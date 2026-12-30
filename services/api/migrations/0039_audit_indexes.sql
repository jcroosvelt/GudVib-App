-- Up Migration
-- What the provider said it received, as it said it: the currency of a card
-- payment is not documented, and this is how it will be known.
ALTER TABLE premium_orders ADD COLUMN provider_amount numeric;

-- Foreign keys that are searched by, or walked when an account is deleted.
CREATE INDEX message_attachments_uploader_idx ON message_attachments (uploader_id);
CREATE INDEX chat_invitations_inviter_idx ON chat_invitations (inviter_id);
CREATE INDEX user_reports_reporter_idx ON user_reports (reporter_id);
CREATE INDEX support_requests_user_idx ON support_requests (user_id);
CREATE INDEX call_sessions_initiator_idx ON call_sessions (initiator_id);
CREATE INDEX meetings_host_idx ON meetings (host_id);
CREATE INDEX gift_redemptions_user_idx ON gift_redemptions (user_id);

-- Down Migration
DROP INDEX gift_redemptions_user_idx, meetings_host_idx, call_sessions_initiator_idx,
  support_requests_user_idx, user_reports_reporter_idx, chat_invitations_inviter_idx,
  message_attachments_uploader_idx;
ALTER TABLE premium_orders DROP COLUMN provider_amount;
