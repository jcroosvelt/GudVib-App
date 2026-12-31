-- Up Migration
-- A group's shared follow-up of contributions and expenses. GudVib holds no
-- money: these are records, confirmed by people. Amounts are whole numbers of
-- the currency's smallest unit. Nothing is erased: rows change state and every
-- change is written in the journal.

CREATE TABLE group_wallets (
  id          uuid PRIMARY KEY,
  chat_id     uuid NOT NULL REFERENCES chats(id) ON DELETE CASCADE,
  creator_id  uuid REFERENCES users(id) ON DELETE SET NULL,
  title       text NOT NULL CHECK (length(title) BETWEEN 1 AND 80),
  description text NOT NULL DEFAULT '' CHECK (length(description) <= 500),
  currency    text NOT NULL CHECK (currency ~ '^[A-Z]{3}$'),
  goal_minor  bigint CHECK (goal_minor > 0),
  deadline    date,
  closed_at   timestamptz,
  created_at  timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX group_wallets_chat_idx ON group_wallets (chat_id);

CREATE TABLE wallet_contributions (
  id           uuid PRIMARY KEY,
  wallet_id    uuid NOT NULL REFERENCES group_wallets(id) ON DELETE CASCADE,
  user_id      uuid REFERENCES users(id) ON DELETE SET NULL,
  amount_minor bigint NOT NULL CHECK (amount_minor > 0),
  note         text NOT NULL DEFAULT '' CHECK (length(note) <= 200),
  status       text NOT NULL DEFAULT 'pending'
               CHECK (status IN ('pending', 'confirmed', 'rejected', 'withdrawn')),
  decided_by   uuid REFERENCES users(id) ON DELETE SET NULL,
  decided_at   timestamptz,
  created_at   timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX wallet_contributions_wallet_idx ON wallet_contributions (wallet_id, created_at);
CREATE INDEX wallet_contributions_user_idx ON wallet_contributions (user_id);

CREATE TABLE wallet_expenses (
  id              uuid PRIMARY KEY,
  wallet_id       uuid NOT NULL REFERENCES group_wallets(id) ON DELETE CASCADE,
  user_id         uuid REFERENCES users(id) ON DELETE SET NULL,
  amount_minor    bigint NOT NULL CHECK (amount_minor > 0),
  label           text NOT NULL CHECK (length(label) BETWEEN 1 AND 120),
  -- The receipt stays an encrypted photo of the conversation; only the
  -- message is named here.
  receipt_message text CHECK (length(receipt_message) <= 64),
  voided_at       timestamptz,
  created_at      timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX wallet_expenses_wallet_idx ON wallet_expenses (wallet_id, created_at);

CREATE TABLE wallet_events (
  id           uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  -- The order of writing.
  seq          bigserial,
  wallet_id    uuid NOT NULL REFERENCES group_wallets(id) ON DELETE CASCADE,
  actor_id     uuid REFERENCES users(id) ON DELETE SET NULL,
  action       text NOT NULL,
  amount_minor bigint,
  created_at   timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX wallet_events_wallet_idx ON wallet_events (wallet_id, seq);

-- Down Migration
DROP TABLE wallet_events, wallet_expenses, wallet_contributions, group_wallets;
