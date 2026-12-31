// The follow-up of a group's money. Every change locks its wallet, so two at
// once are written one after the other, and every change is journalled.
import {
  ConflictException,
  ForbiddenException,
  Inject,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import type pg from 'pg';
import { PG_POOL } from '../../database/pg-pool.token.js';
import type {
  Contribution,
  Expense,
  NewContributionBody,
  NewExpenseBody,
  NewWalletBody,
  Wallet,
  WalletEvent,
  WalletList,
  WalletSummary,
} from './dto.js';

/** Open wallets of one group, and lines of one wallet. */
export const MAX_OPEN = 20;
const MAX_LINES = 2000;

type Db = pg.Pool | pg.PoolClient;
interface Access {
  chat: string;
  closed: boolean;
  manage: boolean;
}

const SUMS = `
  coalesce((SELECT sum(amount_minor) FROM wallet_contributions c
             WHERE c.wallet_id = w.id AND c.status = 'confirmed'), 0)::bigint AS confirmed,
  coalesce((SELECT sum(amount_minor) FROM wallet_expenses e
             WHERE e.wallet_id = w.id AND e.voided_at IS NULL), 0)::bigint AS spent`;

/** The name shown for [user] to [viewer]: an anonymous owner stays "Admin". */
const NAME = (user: string, chat: string, viewer: string) => `coalesce(
  (SELECT 'Admin' FROM chats a JOIN chat_members o ON o.chat_id = a.id
    WHERE a.id = ${chat} AND a.owner_anonymous AND o.user_id = ${user}
      AND o.role = 'owner' AND o.user_id <> ${viewer}),
  (SELECT display_name FROM user_profiles p WHERE p.user_id = ${user}),
  '')`;

interface SummaryRow {
  id: string;
  title: string;
  currency: string;
  goal: string | null;
  confirmed: string;
  spent: string;
  closed: boolean;
}

const summary = (row: SummaryRow): WalletSummary => ({
  id: row.id,
  title: row.title,
  currency: row.currency,
  goal: row.goal === null ? null : Number(row.goal),
  confirmed: Number(row.confirmed),
  spent: Number(row.spent),
  balance: Number(row.confirmed) - Number(row.spent),
  closed: row.closed,
});

@Injectable()
export class WalletsService {
  constructor(@Inject(PG_POOL) private readonly pool: pg.Pool) {}

  async list(userId: string, chatId: string): Promise<WalletList> {
    await this.role(this.pool, userId, chatId);
    const { rows } = await this.pool.query<SummaryRow>(
      `SELECT w.id, w.title, w.currency, w.goal_minor AS goal,
              w.closed_at IS NOT NULL AS closed, ${SUMS}
         FROM group_wallets w WHERE w.chat_id = $1
        ORDER BY (w.closed_at IS NOT NULL), w.created_at DESC LIMIT 100`,
      [chatId],
    );
    return { wallets: rows.map(summary) };
  }

  /** Any member may open one, and manages it with the group's admins. */
  async create(userId: string, chatId: string, body: NewWalletBody): Promise<Wallet> {
    await this.transaction(async (db) => {
      await this.role(db, userId, chatId);
      await db.query('SELECT 1 FROM chats WHERE id = $1 FOR UPDATE', [chatId]);
      const { rows } = await db.query<{ open: number; known: boolean }>(
        `SELECT count(*) FILTER (WHERE closed_at IS NULL)::int AS open,
                EXISTS (SELECT 1 FROM group_wallets WHERE id = $2) AS known
           FROM group_wallets WHERE chat_id = $1`,
        [chatId, body.id],
      );
      // Sent again: already made. The read below refuses another group's.
      if (rows[0]!.known) return;
      if (rows[0]!.open >= MAX_OPEN) throw new ConflictException('too many open wallets');
      await db.query(
        `INSERT INTO group_wallets
           (id, chat_id, creator_id, title, description, currency, goal_minor, deadline)
         VALUES ($1, $2, $3, $4, $5, $6, $7, $8)`,
        [
          body.id,
          chatId,
          userId,
          body.title.trim(),
          body.description?.trim() ?? '',
          body.currency,
          body.goal ?? null,
          body.deadline ?? null,
        ],
      );
      await this.journal(db, body.id, userId, 'opened', body.goal);
    });
    return this.read(userId, body.id);
  }

  async read(userId: string, walletId: string): Promise<Wallet> {
    const access = await this.access(this.pool, userId, walletId);
    const { rows } = await this.pool.query<
      SummaryRow & { description: string; deadline: string | null; pending: string }
    >(
      `SELECT w.id, w.title, w.description, w.currency, w.goal_minor AS goal,
              to_char(w.deadline, 'YYYY-MM-DD') AS deadline,
              w.closed_at IS NOT NULL AS closed, ${SUMS},
              coalesce((SELECT sum(amount_minor) FROM wallet_contributions c
                         WHERE c.wallet_id = w.id AND c.status = 'pending'), 0)::bigint AS pending
         FROM group_wallets w WHERE w.id = $1`,
      [walletId],
    );
    const wallet = rows[0]!;
    const args = [walletId, access.chat, userId];
    const contributions = await this.pool.query<
      Omit<Contribution, 'amount' | 'at'> & { amount: string; at: Date }
    >(
      `SELECT c.id, ${NAME('c.user_id', '$2', '$3')} AS name,
              coalesce(c.user_id = $3, false) AS mine, c.amount_minor AS amount,
              c.note, c.status, c.created_at AS at
         FROM wallet_contributions c WHERE c.wallet_id = $1
        ORDER BY c.created_at DESC, c.id LIMIT ${MAX_LINES}`,
      args,
    );
    const expenses = await this.pool.query<
      Omit<Expense, 'amount' | 'at'> & { amount: string; at: Date }
    >(
      `SELECT e.id, ${NAME('e.user_id', '$2', '$3')} AS name, e.amount_minor AS amount,
              e.label, e.receipt_message AS "receiptMessageId",
              e.voided_at IS NOT NULL AS voided, e.created_at AS at
         FROM wallet_expenses e WHERE e.wallet_id = $1
        ORDER BY e.created_at DESC, e.id LIMIT ${MAX_LINES}`,
      args,
    );
    const journal = await this.pool.query<
      Omit<WalletEvent, 'amount' | 'at'> & { amount: string | null; at: Date }
    >(
      `SELECT ${NAME('v.actor_id', '$2', '$3')} AS name, v.action,
              v.amount_minor AS amount, v.created_at AS at
         FROM wallet_events v WHERE v.wallet_id = $1 ORDER BY v.seq DESC LIMIT 200`,
      args,
    );
    const line = <T extends { amount: string; at: Date }>(row: T) => ({
      ...row,
      amount: Number(row.amount),
      at: row.at.toISOString(),
    });
    return {
      ...summary(wallet),
      description: wallet.description,
      deadline: wallet.deadline,
      pending: Number(wallet.pending),
      manage: access.manage,
      contributions: contributions.rows.map(line),
      expenses: expenses.rows.map(line),
      journal: journal.rows.map((row) => ({
        ...row,
        amount: row.amount === null ? null : Number(row.amount),
        at: row.at.toISOString(),
      })),
    };
  }

  /** A member says what they gave. It counts only once confirmed. */
  contribute(userId: string, walletId: string, body: NewContributionBody): Promise<Wallet> {
    return this.change(userId, walletId, async (db) => {
      await this.room(db, 'wallet_contributions', walletId);
      const { rowCount } = await db.query(
        `INSERT INTO wallet_contributions (id, wallet_id, user_id, amount_minor, note)
         VALUES ($1, $2, $3, $4, $5) ON CONFLICT (id) DO NOTHING`,
        [body.id, walletId, userId, body.amount, body.note?.trim() ?? ''],
      );
      if (rowCount) await this.journal(db, walletId, userId, 'declared', body.amount);
    });
  }

  decide(userId: string, walletId: string, id: string, confirmed: boolean): Promise<Wallet> {
    const status = confirmed ? 'confirmed' : 'rejected';
    return this.change(userId, walletId, async (db, access) => {
      if (!access.manage) throw new ForbiddenException();
      await this.move(db, userId, walletId, id, status, '$5::boolean', [access.manage]);
    });
  }

  withdraw(userId: string, walletId: string, id: string): Promise<Wallet> {
    return this.change(userId, walletId, async (db) => {
      await this.move(db, userId, walletId, id, 'withdrawn', 'user_id = $5', [userId]);
    });
  }

  /** From pending only; the same answer twice changes nothing. */
  private async move(
    db: pg.PoolClient,
    userId: string,
    walletId: string,
    id: string,
    status: string,
    may: string,
    args: unknown[],
  ): Promise<void> {
    const { rows } = await db.query<{ amount: string }>(
      `UPDATE wallet_contributions SET status = $3, decided_by = $4, decided_at = now()
        WHERE id = $1 AND wallet_id = $2 AND status = 'pending' AND ${may}
        RETURNING amount_minor AS amount`,
      [id, walletId, status, userId, ...args],
    );
    if (rows[0]) return this.journal(db, walletId, userId, status, Number(rows[0].amount));
    const { rowCount } = await db.query(
      'SELECT 1 FROM wallet_contributions WHERE id = $1 AND wallet_id = $2 AND status = $3',
      [id, walletId, status],
    );
    if (!rowCount) throw new NotFoundException();
  }

  spend(userId: string, walletId: string, body: NewExpenseBody): Promise<Wallet> {
    return this.change(userId, walletId, async (db, access) => {
      if (!access.manage) throw new ForbiddenException();
      await this.room(db, 'wallet_expenses', walletId);
      const { rowCount } = await db.query(
        `INSERT INTO wallet_expenses (id, wallet_id, user_id, amount_minor, label, receipt_message)
         VALUES ($1, $2, $3, $4, $5, $6) ON CONFLICT (id) DO NOTHING`,
        [body.id, walletId, userId, body.amount, body.label.trim(), body.receiptMessageId ?? null],
      );
      if (rowCount) await this.journal(db, walletId, userId, 'spent', body.amount);
    });
  }

  /** A mistaken expense stays written, struck out. */
  voidExpense(userId: string, walletId: string, id: string): Promise<Wallet> {
    return this.change(userId, walletId, async (db, access) => {
      if (!access.manage) throw new ForbiddenException();
      const { rows } = await db.query<{ amount: string }>(
        `UPDATE wallet_expenses SET voided_at = now()
          WHERE id = $1 AND wallet_id = $2 AND voided_at IS NULL
          RETURNING amount_minor AS amount`,
        [id, walletId],
      );
      if (rows[0]) await this.journal(db, walletId, userId, 'voided', Number(rows[0].amount));
    });
  }

  async close(userId: string, walletId: string): Promise<Wallet> {
    await this.transaction(async (db) => {
      const access = await this.access(db, userId, walletId, true);
      if (!access.manage) throw new ForbiddenException();
      if (access.closed) return;
      await db.query('UPDATE group_wallets SET closed_at = now() WHERE id = $1', [walletId]);
      await this.journal(db, walletId, userId, 'closed');
    });
    return this.read(userId, walletId);
  }

  /** A change to an open wallet, then the wallet as it now stands. */
  private async change(
    userId: string,
    walletId: string,
    work: (db: pg.PoolClient, access: Access) => Promise<void>,
  ): Promise<Wallet> {
    await this.transaction(async (db) => {
      const access = await this.access(db, userId, walletId, true);
      if (access.closed) throw new ConflictException('the wallet is closed');
      await work(db, access);
    });
    return this.read(userId, walletId);
  }

  private async role(db: Db, userId: string, chatId: string): Promise<string> {
    const { rows } = await db.query<{ role: string }>(
      `SELECT m.role FROM chat_members m JOIN chats c ON c.id = m.chat_id
        WHERE m.chat_id = $1 AND m.user_id = $2 AND m.left_at IS NULL AND c.kind = 'group'`,
      [chatId, userId],
    );
    if (!rows[0]) throw new NotFoundException();
    return rows[0].role;
  }

  private async access(db: Db, userId: string, walletId: string, lock = false): Promise<Access> {
    const { rows } = await db.query<{ chat: string; closed: boolean; creator: boolean }>(
      `SELECT chat_id AS chat, closed_at IS NOT NULL AS closed,
              coalesce(creator_id = $2, false) AS creator
         FROM group_wallets WHERE id = $1 ${lock ? 'FOR UPDATE' : ''}`,
      [walletId, userId],
    );
    const found = rows[0];
    if (!found) throw new NotFoundException();
    const role = await this.role(db, userId, found.chat);
    return { chat: found.chat, closed: found.closed, manage: found.creator || role !== 'member' };
  }

  private async room(db: pg.PoolClient, table: string, walletId: string): Promise<void> {
    const { rows } = await db.query<{ n: number }>(
      `SELECT count(*)::int AS n FROM ${table} WHERE wallet_id = $1`,
      [walletId],
    );
    if (rows[0]!.n >= MAX_LINES) throw new ConflictException('the wallet is full');
  }

  private async journal(
    db: pg.PoolClient,
    walletId: string,
    actorId: string,
    action: string,
    amount?: number,
  ): Promise<void> {
    await db.query(
      `INSERT INTO wallet_events (wallet_id, actor_id, action, amount_minor)
       VALUES ($1, $2, $3, $4)`,
      [walletId, actorId, action, amount ?? null],
    );
  }

  private async transaction(work: (db: pg.PoolClient) => Promise<void>): Promise<void> {
    const db = await this.pool.connect();
    try {
      await db.query('BEGIN');
      await work(db);
      await db.query('COMMIT');
    } catch (error) {
      await db.query('ROLLBACK');
      throw error;
    } finally {
      db.release();
    }
  }
}
