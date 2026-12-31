-- Up Migration

-- The details a person chose to show on their profile, to their accepted
-- connections only. Empty for everyone until they say otherwise.
ALTER TABLE user_details
  ADD COLUMN shown_fields text[] NOT NULL DEFAULT '{}'
  CHECK (shown_fields <@ ARRAY['firstName', 'lastName', 'birthDate',
                               'contactEmail', 'city', 'situation']);

-- Down Migration

ALTER TABLE user_details DROP COLUMN shown_fields;
