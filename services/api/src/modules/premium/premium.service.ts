import { randomBytes } from 'node:crypto';
import {
  ConflictException,
  Inject,
  Injectable,
  NotFoundException,
  ServiceUnavailableException,
} from '@nestjs/common';
import type pg from 'pg';
import { PG_POOL } from '../../database/pg-pool.token.js';
import type { PremiumOrder, PremiumOrderBody, PremiumPlan, PremiumState } from './dto.js';
import {
  CLOSED_METHODS,
  PAYMENT_GATEWAY,
  PAYMENT_METHODS,
  type PaymentGateway,
} from './payment-gateway.js';
import { platformSettings } from '../admin/platform.js';
import { inGourdes, LEAST_GOURDES } from './price.js';

/** After this long, an unpaid order is no longer shown as awaited. */
const WAIT = "interval '2 days'";
/** It is still asked about, less often: money may have left without us hearing. */
const GIVEN_UP = "interval '30 days'";

interface Order {
  id: string;
  reference: string;
  months: number;
  amount: number;
  method: string;
}

/** How GudVib's payments are told apart on the shared merchant account. */
const REFERENCE_PREFIX = 'GUDVIB-';

const ORDER = 'id, reference, months, amount_htg AS amount, method';

@Injectable()
export class PremiumService {
  constructor(
    @Inject(PG_POOL) private readonly pool: pg.Pool,
    @Inject(PAYMENT_GATEWAY) private readonly gateway: PaymentGateway | null,
  ) {}

  async state(userId: string): Promise<PremiumState> {
    await this.settlePending(userId);
    const { paymentsOpen, htgPerUsd } = await platformSettings(this.pool);
    const { rows: priced } = await this.pool.query<Omit<PremiumPlan, 'amountHtg'>>(
      `SELECT code, months, amount_usd_cents AS "amountUsdCents" FROM premium_plans
        WHERE active AND amount_usd_cents IS NOT NULL ORDER BY months, amount_usd_cents`,
    );
    // The gourdes are for versions of the application that still show them.
    const plans = htgPerUsd
      ? priced.map((plan) => ({
          ...plan,
          amountHtg: inGourdes(plan.amountUsdCents, htgPerUsd),
        }))
      : [];
    const { rows } = await this.pool.query<{ until: Date | null; pending: boolean }>(
      `SELECT CASE WHEN premium_until > now() THEN premium_until END AS until,
              EXISTS (SELECT 1 FROM premium_orders o
                       WHERE o.user_id = u.id AND o.status = 'pending'
                         AND o.created_at > now() - ${WAIT}) AS pending
         FROM users u WHERE u.id = $1`,
      [userId],
    );
    const { rows: contacts } = await this.pool.query<{ username: string }>(
      `SELECT p.username_normalized AS username
         FROM user_contacts c
         JOIN users u ON u.id = CASE WHEN c.owner_id = $1 THEN c.contact_id ELSE c.owner_id END
         JOIN user_profiles p ON p.user_id = u.id
        WHERE $1 IN (c.owner_id, c.contact_id) AND c.accepted_at IS NOT NULL
          AND u.premium_until > now()`,
      [userId],
    );
    return {
      available: paymentsOpen && Boolean(this.gateway) && plans.length > 0,
      methods: PAYMENT_METHODS.filter((method) => !CLOSED_METHODS.includes(method)),
      unavailable: [...CLOSED_METHODS],
      plans,
      until: rows[0]?.until?.toISOString() ?? null,
      pending: rows[0]?.pending ?? false,
      contacts: contacts.map((row) => row.username),
    };
  }

  /** The price is the server's: the application only names a plan and a means. */
  async order(userId: string, body: PremiumOrderBody): Promise<PremiumOrder> {
    const gateway = this.gateway;
    const { paymentsOpen, htgPerUsd } = await platformSettings(this.pool);
    if (!gateway || !paymentsOpen || !htgPerUsd) {
      throw new ServiceUnavailableException({ reason: 'payments_off' });
    }
    if (CLOSED_METHODS.includes(body.method)) {
      throw new ServiceUnavailableException({ reason: 'method_off' });
    }
    const { rows: plans } = await this.pool.query<{ months: number; cents: number }>(
      `SELECT months, amount_usd_cents AS cents FROM premium_plans
        WHERE code = $1 AND active AND amount_usd_cents IS NOT NULL`,
      [body.plan],
    );
    const plan = plans[0];
    if (!plan) throw new NotFoundException();
    const amount = inGourdes(plan.cents, htgPerUsd);
    if (amount < LEAST_GOURDES) {
      throw new ServiceUnavailableException({ reason: 'payments_off' });
    }
    // The merchant account serves other sites too: ours say they are GudVib's.
    const reference = `${REFERENCE_PREFIX}${randomBytes(8).toString('hex')}`;
    const { rows } = await this.pool.query<{ id: string }>(
      `INSERT INTO premium_orders
         (user_id, reference, months, amount_htg, method, amount_usd_cents)
       VALUES ($1, $2, $3, $4, $5, $6) RETURNING id`,
      [userId, reference, plan.months, amount, body.method, plan.cents],
    );
    const id = rows[0]!.id;
    try {
      return { id, url: await gateway.create(reference, amount, body.method) };
    } catch (error) {
      await this.pool.query('DELETE FROM premium_orders WHERE id = $1', [id]);
      throw error;
    }
  }

  /** A code the operator gave away: its months, once per account. */
  async redeem(userId: string, code: string): Promise<PremiumState> {
    const client = await this.pool.connect();
    try {
      await client.query('BEGIN');
      // The row is held, so that the last use is not given twice.
      const { rows } = await client.query<{ id: string; months: number }>(
        `SELECT id, months FROM gift_codes
          WHERE code = $1 AND active AND used < uses FOR UPDATE`,
        [code],
      );
      const gift = rows[0];
      if (!gift) throw new NotFoundException();
      const taken = await client.query(
        `INSERT INTO gift_redemptions (gift_id, user_id) VALUES ($1, $2)
         ON CONFLICT DO NOTHING`,
        [gift.id, userId],
      );
      if (!taken.rowCount) throw new ConflictException({ reason: 'already_used' });
      await client.query('UPDATE gift_codes SET used = used + 1 WHERE id = $1', [gift.id]);
      await client.query(
        `UPDATE users SET premium_until =
           greatest(coalesce(premium_until, now()), now()) + make_interval(months => $2)
          WHERE id = $1`,
        [userId, gift.months],
      );
      await client.query('COMMIT');
    } catch (error) {
      await client.query('ROLLBACK');
      throw error;
    } finally {
      client.release();
    }
    return this.state(userId);
  }

  /** Asks the provider about one order of mine, whenever it was made. */
  async check(userId: string, id: string): Promise<PremiumState> {
    const { rows } = await this.pool.query<Order>(
      `SELECT ${ORDER} FROM premium_orders WHERE id = $1 AND user_id = $2`,
      [id, userId],
    );
    if (!rows[0]) throw new NotFoundException();
    await this.settle(userId, rows[0]);
    return this.state(userId);
  }

  /** Catches a payment made after the application was closed. */
  private async settlePending(userId: string): Promise<void> {
    if (!this.gateway) return;
    // At most once in ten seconds per order, however often the screen asks.
    const { rows } = await this.pool.query<Order>(
      `UPDATE premium_orders SET checked_at = now()
        WHERE id IN (SELECT id FROM premium_orders
                      WHERE user_id = $1 AND status = 'pending'
                        AND created_at > now() - ${GIVEN_UP}
                        AND (checked_at IS NULL OR checked_at < now() -
                             CASE WHEN created_at > now() - ${WAIT}
                                  THEN interval '10 seconds' ELSE interval '6 hours' END)
                      ORDER BY checked_at NULLS FIRST, created_at DESC LIMIT 3)
        RETURNING ${ORDER}`,
      [userId],
    );
    for (const order of rows) await this.settle(userId, order);
  }

  /** Premium is given on the provider's word alone, and once per order. */
  private async settle(userId: string, order: Order): Promise<void> {
    const state = await this.gateway?.verify(order.reference);
    if (!state?.paid) return;
    // Kept even when too little, to be looked into.
    await this.pool.query('UPDATE premium_orders SET provider_amount = $2 WHERE id = $1', [
      order.id,
      Number.isFinite(state.amount) ? state.amount : null,
    ]);
    // A card is charged in US dollars: only the other means report gourdes.
    if (order.method !== 'carte' && !(state.amount >= order.amount)) return;
    await this.pool.query(
      `WITH paid AS (
         UPDATE premium_orders SET status = 'paid', paid_at = now()
          WHERE id = $1 AND status = 'pending' RETURNING months)
       UPDATE users u
          SET premium_until = greatest(coalesce(u.premium_until, now()), now())
                              + make_interval(months => paid.months)
         FROM paid WHERE u.id = $2`,
      [order.id, userId],
    );
  }
}
