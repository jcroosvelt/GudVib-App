-- Up Migration
-- The file waits in the file store until the repository's robot has published
-- it; only then is it announced.
ALTER TABLE app_releases ADD COLUMN object_key uuid NOT NULL DEFAULT gen_random_uuid();
ALTER TABLE app_releases ALTER COLUMN url DROP NOT NULL;
ALTER TABLE app_releases DROP CONSTRAINT app_releases_status_check;
ALTER TABLE app_releases ALTER COLUMN status SET DEFAULT 'uploading';
ALTER TABLE app_releases ADD CONSTRAINT app_releases_status_check
  CHECK (status IN ('uploading', 'waiting', 'published', 'replaced', 'withdrawn'));

-- Down Migration
DELETE FROM app_releases WHERE status IN ('uploading', 'waiting') OR url IS NULL;
ALTER TABLE app_releases DROP CONSTRAINT app_releases_status_check;
ALTER TABLE app_releases ADD CONSTRAINT app_releases_status_check
  CHECK (status IN ('published', 'replaced', 'withdrawn'));
ALTER TABLE app_releases ALTER COLUMN status SET DEFAULT 'published';
ALTER TABLE app_releases ALTER COLUMN url SET NOT NULL;
ALTER TABLE app_releases DROP COLUMN object_key;
