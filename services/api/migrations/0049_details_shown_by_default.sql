-- Up Migration
-- The details of a profile are shown unless their owner hides them.
ALTER TABLE user_details ADD COLUMN hidden_fields text[] NOT NULL DEFAULT '{}';

-- Down Migration
ALTER TABLE user_details DROP COLUMN hidden_fields;
