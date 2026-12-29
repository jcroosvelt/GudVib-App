-- Up Migration
-- Asked by the owner: administrators change the picture of a channel or a
-- public group. A small square JPEG in base64, public like the channel.
ALTER TABLE channels ADD COLUMN photo text NOT NULL DEFAULT '';
ALTER TABLE channels ADD CONSTRAINT channels_photo_size CHECK (length(photo) <= 90000);

-- Down Migration
ALTER TABLE channels DROP COLUMN photo;
