-- Up Migration
-- A file of a conversation is erased as soon as every device it was meant for
-- has it: these are the devices still waited for.
CREATE TABLE attachment_deliveries (
  id         uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  object_key text NOT NULL REFERENCES attachment_uploads(object_key) ON DELETE CASCADE,
  device_id  uuid NOT NULL REFERENCES user_devices(id) ON DELETE CASCADE,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (object_key, device_id)
);
CREATE INDEX attachment_deliveries_device_idx ON attachment_deliveries (device_id);

ALTER TABLE attachment_uploads
  -- Set once devices are waited for: none left means the file has done its job.
  ADD COLUMN awaiting_devices boolean NOT NULL DEFAULT false;

-- A file of a publication now lasts 45 days.
UPDATE attachment_uploads SET keep_seconds = 3888000, expires_at = now() + interval '45 days'
 WHERE expires_at = 'infinity';

-- Down Migration
DROP TABLE attachment_deliveries;
ALTER TABLE attachment_uploads DROP COLUMN awaiting_devices;
