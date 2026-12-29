-- Up Migration

-- Two people communicate once one has asked and the other has accepted. A row
-- is the request (owner asks contact); accepted_at makes it mutual.
ALTER TABLE user_contacts ADD COLUMN accepted_at timestamptz;
-- Two people who had already kept one another are connected: one row remains.
UPDATE user_contacts a SET accepted_at = now()
  FROM user_contacts b
 WHERE b.owner_id = a.contact_id AND b.contact_id = a.owner_id AND a.owner_id < a.contact_id;
DELETE FROM user_contacts a
 USING user_contacts b
 WHERE b.owner_id = a.contact_id AND b.contact_id = a.owner_id AND a.owner_id > a.contact_id;
CREATE UNIQUE INDEX user_contacts_pair_idx
  ON user_contacts (least(owner_id, contact_id), greatest(owner_id, contact_id));

-- Down Migration

DROP INDEX user_contacts_pair_idx;
ALTER TABLE user_contacts DROP COLUMN accepted_at;
