-- Up Migration
-- The colour a person's name takes in groups, one of a short set; 0 is the
-- usual one.
ALTER TABLE user_profiles ADD COLUMN name_color smallint NOT NULL DEFAULT 0
  CHECK (name_color BETWEEN 0 AND 7);
-- A channel or public group its owners reserve to adults: not shown to those
-- who did not ask for such content, nor to a declared minor.
ALTER TABLE channels ADD COLUMN adult boolean NOT NULL DEFAULT false;

-- Down Migration
ALTER TABLE channels DROP COLUMN adult;
ALTER TABLE user_profiles DROP COLUMN name_color;
