-- Up Migration

-- A large file is sent in parts, so that a cut connection does not start it over.
ALTER TABLE attachment_uploads ADD COLUMN multipart_id text;

-- Down Migration

ALTER TABLE attachment_uploads DROP COLUMN multipart_id;
