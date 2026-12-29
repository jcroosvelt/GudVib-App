-- Up Migration
-- Asked by the owner: everyone sees prices in US dollars. The provider is still
-- paid in gourdes, at the rate set in the administration. The gourde columns
-- stay, empty for new prices.
ALTER TABLE premium_plans ADD COLUMN amount_usd_cents integer
  CHECK (amount_usd_cents BETWEEN 1 AND 1000000);
ALTER TABLE premium_plans ALTER COLUMN amount_htg DROP NOT NULL;
ALTER TABLE premium_orders ADD COLUMN amount_usd_cents integer;
ALTER TABLE platform_settings ADD COLUMN htg_per_usd numeric(8, 2)
  CHECK (htg_per_usd BETWEEN 1 AND 100000);

-- Down Migration
ALTER TABLE platform_settings DROP COLUMN htg_per_usd;
ALTER TABLE premium_orders DROP COLUMN amount_usd_cents;
DELETE FROM premium_plans WHERE amount_htg IS NULL;
ALTER TABLE premium_plans ALTER COLUMN amount_htg SET NOT NULL;
ALTER TABLE premium_plans DROP COLUMN amount_usd_cents;
