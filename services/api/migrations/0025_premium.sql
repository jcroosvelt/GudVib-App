-- Up Migration
-- Premium, paid through PlopPlop. The plans are rows, so that a price changes
-- without a new release; with none, nothing is offered. No card or wallet number
-- ever comes here: the person types it on the payment provider's page.
CREATE TABLE premium_plans (
  id         uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  code       text NOT NULL UNIQUE CHECK (code ~ '^[a-z0-9_]{1,20}$'),
  months     integer NOT NULL CHECK (months BETWEEN 1 AND 24),
  amount_htg integer NOT NULL CHECK (amount_htg >= 20),
  active     boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE premium_orders (
  id         uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id    uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  reference  text NOT NULL UNIQUE,
  months     integer NOT NULL,
  amount_htg integer NOT NULL,
  method     text NOT NULL,
  status     text NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'paid')),
  checked_at timestamptz,
  paid_at    timestamptz,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX premium_orders_user_idx ON premium_orders (user_id, created_at);

ALTER TABLE users ADD COLUMN premium_until timestamptz;

-- Down Migration
ALTER TABLE users DROP COLUMN premium_until;
DROP TABLE premium_orders;
DROP TABLE premium_plans;
