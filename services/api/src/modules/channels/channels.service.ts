import {
  BadRequestException,
  ConflictException,
  ForbiddenException,
  Inject,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { randomBytes } from 'node:crypto';
import type pg from 'pg';
import { PG_POOL } from '../../database/pg-pool.token.js';
import { normalizeUsername } from '../auth/username.js';
import { withinLimit } from '../chats/limits.js';
import type {
  Channel,
  ChannelComment,
  ChannelPost,
  ChannelReportBody,
  CommentBody,
  CreateChannelBody,
  ChannelAdmin,
  EditPostBody,
  OfficialStatus,
  PostBody,
  UpdateChannelBody,
} from './dto.js';
import { PUBLISHED_SECONDS } from '../media/media.service.js';
import { PushService } from '../push/push.service.js';

export const MAX_GROUP_MEMBERS = 5000;
const PAGE = 30;

type Role = 'owner' | 'admin' | 'subscriber' | null;

/**
 * Said to be an adult: a date of birth, given by the person, of 18 years ago or
 * more. Without one, what is reserved to adults stays closed. $1 is the reader.
 */
const ADULT = `EXISTS (SELECT 1 FROM user_details d
  WHERE d.user_id = $1 AND d.birth_date <= current_date - interval '18 years')`;

/** What stands for the name of an owner who stays anonymous. */
const ANONYMOUS = 'Admin';

/** $1 is the reader. */
const CHANNEL = `
  SELECT c.id, c.kind, c.handle, c.name, c.description, c.verified,
         c.owner_anonymous AS "ownerAnonymous",
         -- Neither the picture nor the words of an adult place for others.
         CASE WHEN NOT c.adult OR ${ADULT} THEN c.photo END AS photo,
         -- Nobody answers an official account.
         c.comments_enabled AND c.official IS NULL AS "commentsEnabled",
         c.reactions_enabled AND c.official IS NULL AS "reactionsEnabled",
         c.forwarding_allowed AS "forwardingAllowed", c.adult,
         (SELECT count(*)::int FROM channel_members s
           WHERE s.channel_id = c.id AND s.role <> 'banned') AS subscribers,
         c.official,
         CASE WHEN c.official IS NULL THEN nullif(m.role, 'banned')
              -- Nobody publishes to all there: it is written from the admin pages.
              WHEN c.official = 'admin' THEN 'subscriber'
              WHEN (SELECT u.is_admin FROM users u WHERE u.id = $1) THEN 'admin'
              ELSE 'subscriber' END AS role,
         coalesce(m.muted, false) AS muted,
         (SELECT coalesce(nullif(p.public_text, ''),
                   CASE WHEN p.media->>'name' LIKE 'vocal-%' THEN '🎤'
                        WHEN p.media->>'name' IS NOT NULL THEN '📄 ' || (p.media->>'name')
                        WHEN p.media->>'seconds' IS NOT NULL THEN '🎬'
                        ELSE '📷' END)
            FROM channel_posts p
           WHERE p.channel_id = c.id AND p.publish_at <= now() AND p.status_until IS NULL
             AND (p.recipient_id IS NULL OR p.recipient_id = $1)
             AND (NOT c.adult OR ${ADULT})
           ORDER BY p.publish_at DESC LIMIT 1) AS "lastText",
         (SELECT max(p.publish_at) FROM channel_posts p
           WHERE p.channel_id = c.id AND p.publish_at <= now()
             AND (p.recipient_id IS NULL OR p.recipient_id = $1)
             AND p.status_until IS NULL) AS "lastAt",
         CASE WHEN m.id IS NULL OR m.role = 'banned' THEN 0 ELSE
           (SELECT count(*)::int FROM channel_posts p
             WHERE p.channel_id = c.id AND p.publish_at > m.read_at AND p.publish_at <= now()
               AND (p.recipient_id IS NULL OR p.recipient_id = $1)
               AND p.status_until IS NULL AND p.author_id IS DISTINCT FROM $1) END AS unread
    FROM channels c
    LEFT JOIN channel_members m ON m.channel_id = c.id AND m.user_id = $1`;

/**
 * Channels: published once, read by any number of subscribers. Nothing here is
 * encrypted end to end, and subscribers are never listed to each other.
 */
/** $1 said they are under eighteen. */

/** Who runs a channel: the only ones told the names of those who do. */
const staff = (channel: Channel): boolean => channel.role === 'owner' || channel.role === 'admin';

@Injectable()
export class ChannelsService {
  constructor(
    @Inject(PG_POOL) private readonly pool: pg.Pool,
    @Inject(PushService) private readonly push: PushService,
  ) {}

  /**
   * What one follows. The official ones are followed by everyone: they appear
   * once something was published there, and always for those who run them.
   */
  async mine(userId: string): Promise<Channel[]> {
    await this.followOfficial(userId);
    const { rows } = await this.pool.query<Channel>(
      `${CHANNEL} WHERE m.role <> 'banned' AND NOT c.suspended
          AND (c.official IS NULL
               OR (c.official <> 'admin' AND (SELECT u.is_admin FROM users u WHERE u.id = $1))
               OR EXISTS (SELECT 1 FROM channel_posts p
                           WHERE p.channel_id = c.id AND p.publish_at <= now()
                             AND (p.recipient_id IS NULL OR p.recipient_id = $1)
                             AND p.status_until IS NULL))
        ORDER BY (SELECT max(p.publish_at) FROM channel_posts p
                   WHERE p.channel_id = c.id AND p.publish_at <= now()
                     AND (p.recipient_id IS NULL OR p.recipient_id = $1)
                     AND p.status_until IS NULL) DESC NULLS LAST,
                 c.created_at DESC`,
      [userId],
    );
    return rows;
  }

  /** Unread counts from the day the account was opened. */
  private async followOfficial(userId: string): Promise<void> {
    await this.pool.query(
      `INSERT INTO channel_members (channel_id, user_id, read_at)
       SELECT c.id, u.id, u.created_at FROM channels c, users u
        WHERE c.official IS NOT NULL AND u.id = $1
          AND NOT EXISTS (SELECT 1 FROM channel_members m
                           WHERE m.channel_id = c.id AND m.user_id = u.id)
       ON CONFLICT (channel_id, user_id) DO NOTHING`,
      [userId],
    );
  }

  /**
   * "@admin" is not among the conversations of those who run it: they ask for
   * it by name, to post its statuses.
   */
  async adminAccount(userId: string): Promise<Channel> {
    if (!(await this.administers(userId))) throw new ForbiddenException();
    await this.followOfficial(userId);
    const { rows } = await this.pool.query<Channel>(`${CHANNEL} WHERE c.official = 'admin'`, [
      userId,
    ]);
    return rows[0]!;
  }

  /** The statuses of the official accounts and of the places followed. */
  /** [places] adds those of channels and groups, which older applications cannot read. */
  async statuses(userId: string, places = false): Promise<OfficialStatus[]> {
    const { rows } = await this.pool.query<OfficialStatus>(
      `SELECT p.id, c.id AS "channelId", c.official, c.name, c.kind = 'group' AS "group",
              c.photo, p.public_text AS text,
              p.media, p.status_style AS style, p.publish_at AS "publishAt",
              p.status_until AS until,
              CASE WHEN (SELECT u.is_admin FROM users u WHERE u.id = $1)
                     OR m.role IN ('owner', 'admin')
                   THEN p.view_count END AS views
         FROM channel_posts p JOIN channels c ON c.id = p.channel_id
         LEFT JOIN channel_members m ON m.channel_id = c.id AND m.user_id = $1
        WHERE p.status_until > now() AND p.publish_at <= now()
          AND (c.official IS NOT NULL
               OR ($2 AND m.role IS DISTINCT FROM 'banned' AND m.id IS NOT NULL AND NOT c.suspended
                   AND (NOT c.adult OR ${ADULT})))
        ORDER BY c.official DESC NULLS LAST, c.id, p.publish_at`,
      [userId, places],
    );
    return rows;
  }

  /** Counted once per account. */
  async seeStatus(userId: string, postId: string): Promise<void> {
    await this.pool.query(
      `WITH seen AS (
         INSERT INTO channel_post_views (post_id, user_id)
         SELECT p.id, $2 FROM channel_posts p JOIN channels c ON c.id = p.channel_id
          WHERE p.id = $1 AND p.status_until > now()
            AND (c.official IS NOT NULL OR EXISTS (
                  SELECT 1 FROM channel_members m WHERE m.channel_id = c.id AND m.user_id = $2
                     AND m.role <> 'banned'))
            AND p.author_id IS DISTINCT FROM $2
         ON CONFLICT DO NOTHING RETURNING post_id),
       -- Always locked in the same order: readers arriving together would
       -- otherwise block one another for good.
       locked AS (
         SELECT id FROM channel_posts WHERE id IN (SELECT post_id FROM seen)
          ORDER BY id FOR NO KEY UPDATE)
       UPDATE channel_posts SET view_count = view_count + 1
        WHERE id IN (SELECT id FROM locked)`,
      [postId, userId],
    );
  }

  /** Channels and public groups whose name or handle starts like [query]. */
  async discover(userId: string, query: string, kind?: string, adult = false): Promise<Channel[]> {
    const like = `${query
      .trim()
      .replace(/^@/, '')
      .slice(0, 60)
      .replace(/[\\%_]/g, '\\$&')}%`;
    const { rows } = await this.pool.query<Channel>(
      `${CHANNEL} WHERE c.handle IS NOT NULL AND NOT c.suspended
          AND (c.handle LIKE lower($2) OR c.name ILIKE $2)
          AND ($3::text IS NULL OR c.kind = $3)
          AND (NOT c.adult OR ($4 AND ${ADULT}))
        ORDER BY c.verified DESC, subscribers DESC, c.name LIMIT 30`,
      [userId, like, kind === 'channel' || kind === 'group' ? kind : null, adult],
    );
    return rows;
  }

  /** A private channel does not exist for those outside it. */
  async read(userId: string, channelId: string): Promise<Channel> {
    const { rows } = await this.pool.query<Channel>(
      `${CHANNEL} WHERE c.id = $2 AND NOT c.suspended
          AND (c.handle IS NOT NULL OR c.official IS NOT NULL OR m.id IS NOT NULL)`,
      [userId, channelId],
    );
    if (!rows[0]) throw new NotFoundException();
    return rows[0];
  }

  private async adultsOnly(userId: string): Promise<void> {
    const adult = await this.pool.query(`SELECT 1 WHERE ${ADULT}`, [userId]);
    if (!adult.rowCount) throw new ForbiddenException('adult');
  }

  /** The channel, for one who may see what it publishes. */
  private async administers(userId: string): Promise<boolean> {
    const { rowCount } = await this.pool.query('SELECT 1 FROM users WHERE id = $1 AND is_admin', [
      userId,
    ]);
    return !!rowCount;
  }

  private async content(userId: string, channelId: string): Promise<Channel> {
    const channel = await this.read(userId, channelId);
    if (channel.adult) await this.adultsOnly(userId);
    return channel;
  }

  async create(userId: string, body: CreateChannelBody): Promise<Channel> {
    const name = body.name.trim();
    if (!name) throw new BadRequestException();
    await withinLimit(this.pool, userId, body.kind ?? 'channel');
    if (body.adult) await this.adultsOnly(userId);
    const client = await this.pool.connect();
    let id: string;
    try {
      await client.query('BEGIN');
      const { rows } = await client.query<{ id: string }>(
        `INSERT INTO channels
           (owner_id, handle, invite_code, name, description, kind, adult, owner_anonymous)
         VALUES ($1, $2, $3, $4, $5, $6, $7, $8) ON CONFLICT (handle) DO NOTHING RETURNING id`,
        [
          userId,
          body.handle,
          code(),
          name,
          body.description?.trim() ?? '',
          body.kind ?? 'channel',
          body.adult ?? false,
          body.kind === 'group' && (body.ownerAnonymous ?? false),
        ],
      );
      if (!rows[0]) throw new ConflictException('handle_taken');
      id = rows[0].id;
      await client.query(
        `INSERT INTO channel_members (channel_id, user_id, role) VALUES ($1, $2, 'owner')`,
        [id, userId],
      );
      await client.query('COMMIT');
    } catch (error) {
      await client.query('ROLLBACK');
      throw error;
    } finally {
      client.release();
    }
    return this.read(userId, id);
  }

  /** Those who run it change its picture, name, description and options. */
  async update(userId: string, channelId: string, body: UpdateChannelBody): Promise<Channel> {
    await this.require(userId, channelId, ['owner', 'admin']);
    // Only the owner decides to be named or not.
    if (body.ownerAnonymous !== undefined) await this.require(userId, channelId, ['owner']);
    if (body.adult) await this.adultsOnly(userId);
    await this.pool.query(
      `UPDATE channels SET
         owner_anonymous = coalesce($9, owner_anonymous) AND kind = 'group',
         name = coalesce($2, name), description = coalesce($3, description),
         comments_enabled = coalesce($4, comments_enabled),
         reactions_enabled = coalesce($5, reactions_enabled),
         forwarding_allowed = coalesce($6, forwarding_allowed),
         photo = coalesce($7, photo),
         adult = coalesce($8, adult)
       WHERE id = $1`,
      [
        channelId,
        body.name?.trim() || null,
        body.description?.trim() ?? null,
        body.commentsEnabled ?? null,
        body.reactionsEnabled ?? null,
        body.forwardingAllowed ?? null,
        body.photo ?? null,
        body.adult ?? null,
        body.ownerAnonymous ?? null,
      ],
    );
    return this.read(userId, channelId);
  }

  async remove(userId: string, channelId: string): Promise<void> {
    await this.require(userId, channelId, ['owner']);
    await this.pool.query('DELETE FROM channels WHERE id = $1', [channelId]);
  }

  /** Anyone may follow any channel, and join any public group with room left. */
  async subscribe(userId: string, channelId: string): Promise<Channel> {
    await this.content(userId, channelId);
    const client = await this.pool.connect();
    try {
      await client.query('BEGIN');
      // Those joining at once wait here, so the limit cannot be passed.
      const { rows } = await client.query<{ kind: string }>(
        'SELECT kind FROM channels WHERE id = $1 FOR UPDATE',
        [channelId],
      );
      const mine = await client.query<{ role: string }>(
        'SELECT role FROM channel_members WHERE channel_id = $1 AND user_id = $2',
        [channelId, userId],
      );
      if (mine.rows[0]?.role === 'banned') throw new ForbiddenException('removed');
      if (!mine.rows[0]) {
        if (rows[0]?.kind === 'group') {
          const count = await client.query<{ n: number }>(
            `SELECT count(*)::int AS n FROM channel_members
              WHERE channel_id = $1 AND role <> 'banned'`,
            [channelId],
          );
          if (count.rows[0]!.n >= MAX_GROUP_MEMBERS) throw new ConflictException('group_full');
        }
        await client.query(
          `INSERT INTO channel_members (channel_id, user_id) VALUES ($1, $2)
           ON CONFLICT (channel_id, user_id) DO NOTHING`,
          [channelId, userId],
        );
      }
      await client.query('COMMIT');
    } catch (error) {
      await client.query('ROLLBACK');
      throw error;
    } finally {
      client.release();
    }
    return this.read(userId, channelId);
  }

  /** Those who run a public group put a member out of it for good. */
  async expel(userId: string, channelId: string, username: string): Promise<void> {
    await this.require(userId, channelId, ['owner', 'admin']);
    const { rowCount } = await this.pool.query(
      `UPDATE channel_members m SET role = 'banned' FROM user_profiles p, channels c
        WHERE m.channel_id = $1 AND c.id = m.channel_id AND c.kind = 'group'
          AND p.user_id = m.user_id AND p.username_normalized = $2
          AND m.role = 'subscriber'`,
      [channelId, normalizeUsername(username)],
    );
    if (!rowCount) throw new NotFoundException();
  }

  async unsubscribe(userId: string, channelId: string): Promise<void> {
    // The owner deletes the channel instead of leaving it to nobody, and the
    // official ones cannot be left, only silenced.
    const { rowCount } = await this.pool.query(
      `DELETE FROM channel_members m USING channels c
        WHERE m.channel_id = $1 AND m.user_id = $2 AND m.role NOT IN ('owner', 'banned')
          AND c.id = m.channel_id AND c.official IS NULL`,
      [channelId, userId],
    );
    if (!rowCount) throw new ForbiddenException();
  }

  async mute(userId: string, channelId: string, muted: boolean): Promise<void> {
    await this.followOfficial(userId);
    await this.pool.query(
      'UPDATE channel_members SET muted = $3 WHERE channel_id = $1 AND user_id = $2',
      [channelId, userId, muted],
    );
  }

  /** The owner names administrators among those who subscribed. */
  async setRole(
    userId: string,
    channelId: string,
    username: string,
    role: 'admin' | 'subscriber',
  ): Promise<void> {
    await this.require(userId, channelId, ['owner']);
    const { rowCount } = await this.pool.query(
      `UPDATE channel_members m SET role = $3 FROM user_profiles p
        WHERE m.channel_id = $1 AND p.user_id = m.user_id AND p.username_normalized = $2
          AND m.role NOT IN ('owner', 'banned')`,
      [channelId, normalizeUsername(username), role],
    );
    if (!rowCount) throw new NotFoundException();
  }

  /** Reading counts a view, once per account, and marks as read. */
  async posts(
    userId: string,
    channelId: string,
    before?: string,
  ): Promise<{ posts: ChannelPost[]; more: boolean }> {
    const channel = await this.content(userId, channelId);
    const staff = channel.role === 'owner' || channel.role === 'admin';
    const start = before && !Number.isNaN(Date.parse(before)) ? new Date(before) : null;
    const { rows } = await this.pool.query<{ id: string }>(
      `SELECT id FROM channel_posts
        WHERE channel_id = $1 AND ($2 OR publish_at <= now()) AND status_until IS NULL
          AND ($3::timestamptz IS NULL OR publish_at < $3)
          AND (recipient_id IS NULL OR recipient_id = $5)
        ORDER BY publish_at DESC LIMIT $4`,
      [channelId, staff, start, PAGE + 1, userId],
    );
    const ids = rows.slice(0, PAGE).map((row) => row.id);
    await this.pool.query(
      `WITH seen AS (
         INSERT INTO channel_post_views (post_id, user_id)
         SELECT id, $2 FROM channel_posts
          WHERE id = ANY($1) AND publish_at <= now() AND author_id IS DISTINCT FROM $2
         ON CONFLICT DO NOTHING RETURNING post_id),
       -- Always locked in the same order: readers arriving together would
       -- otherwise block one another for good.
       locked AS (
         SELECT id FROM channel_posts WHERE id IN (SELECT post_id FROM seen)
          ORDER BY id FOR NO KEY UPDATE)
       UPDATE channel_posts SET view_count = view_count + 1
        WHERE id IN (SELECT id FROM locked)`,
      [ids, userId],
    );
    if (!start) {
      if (channel.official) await this.followOfficial(userId);
      await this.pool.query(
        'UPDATE channel_members SET read_at = now() WHERE channel_id = $1 AND user_id = $2',
        [channelId, userId],
      );
    }
    return { posts: await this.list(userId, ids, channel), more: rows.length > PAGE };
  }

  /** Whether this account writes there; refuses otherwise. */
  async mayPublish(userId: string, channelId: string): Promise<void> {
    const channel = await this.content(userId, channelId);
    if (!(channel.kind === 'group' ? channel.role : staff(channel))) {
      throw new ForbiddenException();
    }
  }

  /** [again]: a repeated publication, whose file was already published. */
  async publish(
    userId: string,
    channelId: string,
    body: PostBody,
    { again = false, release = false } = {},
  ): Promise<ChannelPost> {
    const channel = await this.content(userId, channelId);
    const group = channel.kind === 'group';
    // In a group every member writes, under their own name and at once.
    // "@admin" says nothing to all in a conversation, but its statuses are
    // for everyone: the administrators post them.
    const status =
      channel.official === 'admin' && !!body.statusDays && (await this.administers(userId));
    if (!(group ? channel.role : staff(channel) || status)) throw new ForbiddenException();
    const text = body.text.trim();
    if (!text && !body.media) throw new BadRequestException();
    // Channels and public groups publish statuses too, through those who run
    // them. Only an official one goes without a word: its colours say something.
    if (body.statusDays && !(channel.official || staff(channel))) throw new ForbiddenException();
    const days = body.statusDays ?? null;
    if (body.clientId) {
      const { rows: sent } = await this.pool.query<{ id: string }>(
        'SELECT id FROM channel_posts WHERE channel_id = $1 AND author_id = $2 AND client_id = $3',
        [channelId, userId, body.clientId],
      );
      if (sent[0]) return this.post(userId, channelId, sent[0].id);
    }
    const publishAt = group && !staff(channel) ? null : (body.publishAt ?? null);
    if (body.media && !again) await this.keep(userId, body.media.id, publishAt);
    const { rows } = await this.pool.query<{ id: string }>(
      `INSERT INTO channel_posts
         (channel_id, author_id, public_text, signed, comments_enabled, publish_at, link_preview,
          media, media_id, status_until, status_style, client_id)
       VALUES ($1, $2, $3, $4, $5, greatest(coalesce($6::timestamptz, now()), now()), $7, $8, $9,
               greatest(coalesce($6::timestamptz, now()), now()) + make_interval(days => $10), $11,
               $12)
       ON CONFLICT (channel_id, author_id, client_id) WHERE client_id IS NOT NULL
         DO UPDATE SET client_id = excluded.client_id
       RETURNING id`,
      [
        channelId,
        userId,
        text,
        group || (!channel.official && (body.signed ?? false)),
        !group && !channel.official && (body.commentsEnabled ?? true),
        publishAt,
        body.preview ? JSON.stringify(body.preview) : null,
        body.media ? JSON.stringify(body.media) : null,
        body.media?.id ?? null,
        days,
        days && body.statusStyle ? JSON.stringify(body.statusStyle) : null,
        body.clientId ?? null,
      ],
    );
    if (channel.official) {
      await this.journal(userId, 'official.publish', channelId);
      // Advertising never rings a phone.
      if (channel.official === 'team' && !days && !publishAt) {
        this.push.announce(channelId, userId, release);
      }
    } else if (!publishAt && !days) {
      // A scheduled publication rings no phone: nothing runs at that time.
      const named = await this.named(channelId, userId, text);
      this.push.posted(channelId, userId, named);
      this.push.addressedIn('mention', channelId, named);
    }
    return this.post(userId, channelId, rows[0]!.id);
  }

  private async journal(userId: string, action: string, target: string): Promise<void> {
    await this.pool.query(
      'INSERT INTO admin_audit_logs (admin_ref, action_code, target_id) VALUES ($1, $2, $3)',
      [userId, action, target],
    );
  }

  /** The file, one's own and not yet published, now lasts 45 days from the post. */
  private async keep(userId: string, uploadId: string, publishAt: string | null): Promise<void> {
    const { rowCount } = await this.pool.query(
      `UPDATE attachment_uploads
          SET keep_seconds = $3,
              expires_at = greatest(coalesce($4::timestamptz, now()), now())
                + make_interval(secs => $3)
        WHERE id = $1 AND user_id = $2 AND status = 'completed'
          AND expires_at > now() AND keep_seconds <> $3`,
      [uploadId, userId, PUBLISHED_SECONDS, publishAt],
    );
    if (!rowCount) throw new BadRequestException('no_such_file');
  }

  async edit(
    userId: string,
    channelId: string,
    postId: string,
    body: EditPostBody,
  ): Promise<ChannelPost> {
    const channel = await this.content(userId, channelId);
    const settings = body.pinned !== undefined || body.commentsEnabled !== undefined;
    if (settings && !staff(channel)) throw new ForbiddenException();
    await this.allowedOn(userId, channel, postId, body.text !== undefined);
    const { rowCount } = await this.pool.query(
      `UPDATE channel_posts SET
         public_text = coalesce($3, public_text),
         edited_at = CASE WHEN $3::text IS NULL THEN edited_at ELSE now() END,
         pinned = coalesce($4, pinned),
         comments_enabled = coalesce($5, comments_enabled),
         link_preview = CASE WHEN $3::text IS NULL THEN link_preview END
       WHERE id = $2 AND channel_id = $1`,
      [
        channelId,
        postId,
        body.text?.trim() || null,
        body.pinned ?? null,
        channel.kind === 'group' ? null : (body.commentsEnabled ?? null),
      ],
    );
    if (!rowCount) throw new NotFoundException();
    return this.post(userId, channelId, postId);
  }

  async deletePost(userId: string, channelId: string, postId: string): Promise<void> {
    const channel = await this.read(userId, channelId);
    const status =
      channel.official === 'admin' &&
      (await this.administers(userId)) &&
      !!(
        await this.pool.query(
          `SELECT 1 FROM channel_posts
            WHERE id = $2 AND channel_id = $1 AND status_until IS NOT NULL`,
          [channelId, postId],
        )
      ).rowCount;
    if (!status) await this.allowedOn(userId, channel, postId, false);
    await this.pool.query('DELETE FROM channel_posts WHERE id = $2 AND channel_id = $1', [
      channelId,
      postId,
    ]);
    if (channel.official) await this.journal(userId, 'official.delete', channelId);
  }

  async react(
    userId: string,
    channelId: string,
    postId: string,
    emoji: string,
  ): Promise<ChannelPost> {
    const channel = await this.content(userId, channelId);
    if (!channel.reactionsEnabled) throw new ForbiddenException();
    // Reading a public place is open to all; taking part is not, once put out.
    const banned = await this.pool.query(
      `SELECT 1 FROM channel_members
        WHERE channel_id = $1 AND user_id = $2 AND role = 'banned'`,
      [channelId, userId],
    );
    if (banned.rowCount) throw new ForbiddenException('removed');
    await this.visible(channelId, postId);
    if (emoji) {
      await this.pool.query(
        `INSERT INTO channel_post_reactions (post_id, user_id, emoji) VALUES ($1, $2, $3)
         ON CONFLICT (post_id, user_id) DO UPDATE SET emoji = excluded.emoji`,
        [postId, userId, emoji],
      );
    } else {
      await this.pool.query(
        'DELETE FROM channel_post_reactions WHERE post_id = $1 AND user_id = $2',
        [postId, userId],
      );
    }
    return this.post(userId, channelId, postId);
  }

  /** Comments carry no name: readers never learn who else follows a channel. */
  async comments(userId: string, channelId: string, postId: string): Promise<ChannelComment[]> {
    await this.content(userId, channelId);
    await this.visible(channelId, postId);
    const { rows } = await this.pool.query<ChannelComment>(
      `SELECT k.id, k.public_text AS text, k.reply_to AS "replyTo", k.created_at AS "createdAt",
              k.author_id = $1 AS mine,
              EXISTS (SELECT 1 FROM channel_members m
                       WHERE m.channel_id = $3 AND m.user_id = k.author_id
                         AND m.role IN ('owner', 'admin')) AS staff
         FROM channel_comments k
        WHERE k.post_id = $2
          AND NOT EXISTS (SELECT 1 FROM user_blocks b
                           WHERE b.blocker_id = $1 AND b.blocked_id = k.author_id)
        ORDER BY k.created_at LIMIT 500`,
      [userId, postId, channelId],
    );
    return rows;
  }

  /** The only people of a channel who are ever named. */
  async admins(userId: string, channelId: string): Promise<ChannelAdmin[]> {
    await this.require(userId, channelId, ['owner', 'admin']);
    await this.read(userId, channelId);
    const { rows } = await this.pool.query<ChannelAdmin>(
      `SELECT CASE WHEN hidden THEN $3 ELSE p.display_name END AS "displayName",
              CASE WHEN hidden THEN '' ELSE p.username_normalized END AS username, m.role
         FROM channel_members m JOIN user_profiles p ON p.user_id = m.user_id
         JOIN channels c ON c.id = m.channel_id
        CROSS JOIN LATERAL (SELECT c.owner_anonymous AND m.role = 'owner'
                                   AND m.user_id <> $2 AS hidden) AS h
        WHERE m.channel_id = $1 AND m.role IN ('owner', 'admin')
        ORDER BY m.role = 'owner' DESC, p.display_name`,
      [channelId, userId, ANONYMOUS],
    );
    return rows;
  }

  /** Followers written as "@pseudo" in [text], other than its author. */
  private async named(channelId: string, userId: string, text: string): Promise<string[]> {
    const names = [...text.matchAll(/@([a-z][a-z0-9_.]{2,29})/gi)]
      .map((match) => match[1]!.toLowerCase().replace(/[._]+$/, ''))
      .slice(0, 20);
    if (!names.length) return [];
    const { rows } = await this.pool.query<{ id: string }>(
      `SELECT m.user_id AS id FROM channel_members m
         JOIN user_profiles p ON p.user_id = m.user_id
        WHERE m.channel_id = $1 AND p.username_normalized = ANY($2::text[])
          AND m.role <> 'banned' AND m.user_id <> $3`,
      [channelId, names, userId],
    );
    return rows.map((row) => row.id);
  }

  async comment(
    userId: string,
    channelId: string,
    postId: string,
    body: CommentBody,
  ): Promise<ChannelComment[]> {
    const channel = await this.content(userId, channelId);
    const post = await this.visible(channelId, postId);
    if (!channel.role || !channel.commentsEnabled || !post.commentsEnabled) {
      throw new ForbiddenException();
    }
    const text = body.text.trim();
    if (!text) throw new BadRequestException();
    const { rows } = await this.pool.query<{ answered: string | null }>(
      `INSERT INTO channel_comments (post_id, author_id, reply_to, public_text)
       VALUES ($1, $2,
               (SELECT id FROM channel_comments WHERE id = $3 AND post_id = $1), $4)
       RETURNING (SELECT author_id FROM channel_comments k
                   WHERE k.id = $3 AND k.post_id = $1) AS answered`,
      [postId, userId, body.replyTo ?? null, text],
    );
    const answered = rows[0]?.answered;
    const reply = answered && answered !== userId ? [answered] : [];
    this.push.addressedIn('reply', channelId, reply);
    const named = await this.named(channelId, userId, text);
    this.push.addressedIn(
      'mention',
      channelId,
      named.filter((id) => !reply.includes(id)),
    );
    return this.comments(userId, channelId, postId);
  }

  /** One's own comment, or any for those who run the channel. */
  async deleteComment(userId: string, channelId: string, commentId: string): Promise<void> {
    const channel = await this.read(userId, channelId);
    const staff = channel.role === 'owner' || channel.role === 'admin';
    const { rowCount } = await this.pool.query(
      `DELETE FROM channel_comments k USING channel_posts p
        WHERE k.id = $1 AND p.id = k.post_id AND p.channel_id = $2
          AND ($3 OR k.author_id = $4)`,
      [commentId, channelId, staff, userId],
    );
    if (!rowCount) throw new NotFoundException();
  }

  async report(userId: string, channelId: string, body: ChannelReportBody): Promise<void> {
    await this.read(userId, channelId);
    if (body.postId) await this.visible(channelId, body.postId);
    await this.pool.query(
      `INSERT INTO channel_reports (channel_id, post_id, reporter_id, reason_code)
       VALUES ($1, $2, $3, $4)`,
      [channelId, body.postId ?? null, userId, body.reason],
    );
  }

  private async post(userId: string, channelId: string, postId: string): Promise<ChannelPost> {
    const channel = await this.read(userId, channelId);
    const [post] = await this.list(userId, [postId], channel);
    if (!post) throw new NotFoundException();
    return post;
  }

  private async list(userId: string, ids: string[], channel: Channel): Promise<ChannelPost[]> {
    const { rows } = await this.pool.query<ChannelPost>(
      `SELECT p.id, p.public_text AS text,
              CASE WHEN p.signed AND ($4 OR $5)
                   THEN CASE WHEN h.hidden THEN $6 ELSE a.display_name END END AS author,
              CASE WHEN $5 AND NOT h.hidden THEN a.username_normalized END AS "authorUsername",
              CASE WHEN p.signed AND ($4 OR $5) AND NOT h.hidden
                   THEN a.name_color END AS "authorColor",
              p.author_id IS NOT DISTINCT FROM $2 AS mine,
              p.publish_at AS "publishAt", p.publish_at > now() AS scheduled,
              p.edited_at IS NOT NULL AS edited, p.pinned, p.link_preview AS preview, p.media, p.view_count AS views,
              (SELECT count(*)::int FROM channel_comments k WHERE k.post_id = p.id) AS comments,
              p.comments_enabled AND $3 AS "commentsEnabled",
              coalesce((SELECT json_agg(json_build_object('emoji', r.emoji, 'count', r.n)
                                        ORDER BY r.n DESC, r.emoji)
                          FROM (SELECT emoji, count(*)::int AS n FROM channel_post_reactions
                                 WHERE post_id = p.id GROUP BY emoji) r), '[]') AS reactions,
              coalesce((SELECT emoji FROM channel_post_reactions
                         WHERE post_id = p.id AND user_id = $2), '') AS "myReaction"
         FROM channel_posts p
         LEFT JOIN user_profiles a ON a.user_id = p.author_id
         JOIN channels c ON c.id = p.channel_id
        CROSS JOIN LATERAL (SELECT coalesce(c.owner_anonymous AND p.author_id = c.owner_id
                                            AND p.author_id <> $2, false) AS hidden) AS h
        WHERE p.id = ANY($1)
          AND NOT EXISTS (SELECT 1 FROM user_blocks b
                           WHERE b.blocker_id = $2 AND b.blocked_id = p.author_id)
        ORDER BY p.publish_at DESC`,
      [ids, userId, channel.commentsEnabled, staff(channel), channel.kind === 'group', ANONYMOUS],
    );
    return rows;
  }

  /**
   * A channel is run by its staff. In a group each also deletes or rewrites what
   * they wrote themselves, and nobody rewrites the words of another.
   */
  private async allowedOn(
    userId: string,
    channel: Channel,
    postId: string,
    rewriting: boolean,
  ): Promise<void> {
    if (channel.kind !== 'group') {
      if (!staff(channel)) throw new ForbiddenException();
      return;
    }
    const { rows } = await this.pool.query<{ author_id: string | null }>(
      'SELECT author_id FROM channel_posts WHERE id = $1 AND channel_id = $2',
      [postId, channel.id],
    );
    if (!rows[0]) throw new NotFoundException();
    const mine = rows[0].author_id === userId && channel.role !== null;
    if (!mine && (rewriting || !staff(channel))) throw new ForbiddenException();
  }

  /** A publication of this channel that subscribers can already see. */
  private async visible(channelId: string, postId: string): Promise<{ commentsEnabled: boolean }> {
    const { rows } = await this.pool.query<{ commentsEnabled: boolean }>(
      `SELECT comments_enabled AS "commentsEnabled" FROM channel_posts
        WHERE id = $2 AND channel_id = $1 AND publish_at <= now()`,
      [channelId, postId],
    );
    if (!rows[0]) throw new NotFoundException();
    return rows[0];
  }

  private async require(userId: string, channelId: string, roles: Role[]): Promise<void> {
    const channel = await this.read(userId, channelId);
    if (!roles.includes(channel.role)) throw new ForbiddenException();
  }
}

/** Impossible to guess. */
const code = (): string => randomBytes(12).toString('base64url');
