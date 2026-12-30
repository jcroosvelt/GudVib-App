// The application's own updates. The administrator sends the file, the
// repository's robot publishes it, then the team announces it. Android accepts
// it on a phone only if it is signed with the same key as the application there.

import {
  BadRequestException,
  ConflictException,
  Inject,
  Injectable,
  NotFoundException,
  ServiceUnavailableException,
} from '@nestjs/common';
import type pg from 'pg';
import { PG_POOL } from '../../database/pg-pool.token.js';
import { ChannelsService } from '../channels/channels.service.js';
import { MEDIA_STORE, type MediaStore } from '../media/media-store.js';
import type { AdminRelease, Release, ReleaseBody, ReleaseUpload, WaitingRelease } from './dto.js';
import { RELEASE_SOURCE, type ReleaseSource } from './release-source.js';

interface Waiting {
  id: string;
  version: string;
  build: number;
  size: number;
  sha256: string;
  notes: string;
  key: string;
  author: string;
}

const tagOf = (release: { version: string; build: number }) =>
  `v${release.version}-${release.build}`;

@Injectable()
export class ReleasesService {
  constructor(
    @Inject(PG_POOL) private readonly pool: pg.Pool,
    @Inject(MEDIA_STORE) private readonly store: MediaStore | null,
    @Inject(RELEASE_SOURCE) private readonly source: ReleaseSource,
    @Inject(ChannelsService) private readonly channels: ChannelsService,
  ) {}

  async latest(): Promise<Release | null> {
    const { rows } = await this.pool.query<Release>(
      `SELECT version, build, byte_size::int AS size, sha256, notes,
              post_id AS "postId", url
         FROM app_releases WHERE status = 'published'
        ORDER BY build DESC LIMIT 1`,
    );
    return rows[0] ?? null;
  }

  async list(): Promise<AdminRelease[]> {
    const { rows } = await this.pool.query<Omit<AdminRelease, 'at'> & { at: Date }>(
      `SELECT id, version, build, byte_size::int AS size, status, created_at AS at
         FROM app_releases WHERE status <> 'uploading'
        ORDER BY build DESC LIMIT 20`,
    );
    return rows.map((row) => ({ ...row, at: row.at.toISOString() }));
  }

  /** Announces the file to come, and says where to send it. */
  async prepare(adminId: string, body: ReleaseBody): Promise<ReleaseUpload> {
    const store = this.files();
    const { rowCount } = await this.pool.query(
      `SELECT 1 FROM app_releases
        WHERE status IN ('published', 'replaced', 'withdrawn') AND build >= $1 LIMIT 1`,
      [body.build],
    );
    if (rowCount) throw new ConflictException({ reason: 'not_newer' });
    // A file sent but not yet published gives way to this one.
    const { rows: left } = await this.pool.query<{ key: string }>(
      `DELETE FROM app_releases WHERE status IN ('uploading', 'waiting')
        RETURNING object_key AS key`,
    );
    for (const { key } of left) await store.remove(key);
    const { rows } = await this.pool.query<{ id: string; key: string }>(
      `INSERT INTO app_releases (version, build, byte_size, sha256, notes, created_by)
       VALUES ($1, $2, $3, $4, $5, $6) RETURNING id, object_key AS key`,
      [body.version, body.build, body.size, body.sha256, body.notes.trim(), adminId],
    );
    const { id, key } = rows[0]!;
    return { id, uploadUrl: await store.uploadUrl(key, body.size) };
  }

  /** The file has arrived: it now waits for the robot. */
  async submit(adminId: string, id: string): Promise<void> {
    const store = this.files();
    const { rows } = await this.pool.query<{ size: number; key: string }>(
      `SELECT byte_size::int AS size, object_key AS key
         FROM app_releases WHERE id = $1 AND status = 'uploading'`,
      [id],
    );
    if (!rows[0]) throw new NotFoundException();
    if ((await store.size(rows[0].key)) !== rows[0].size) {
      throw new BadRequestException('file_missing');
    }
    await this.pool.query(`UPDATE app_releases SET status = 'waiting' WHERE id = $1`, [id]);
    await this.log(adminId, 'release.publish', id);
  }

  /** For the robot: the file to publish, if any. Public, as the file will be. */
  async next(): Promise<WaitingRelease | null> {
    const waiting = await this.waiting();
    if (!waiting || !this.store) return null;
    return {
      tag: tagOf(waiting),
      version: waiting.version,
      size: waiting.size,
      sha256: waiting.sha256,
      url: await this.store.downloadUrl(waiting.key),
    };
  }

  /**
   * Announces the waiting version, once the repository holds exactly that file.
   * Anyone may ask: nothing but what GitHub shows makes it happen.
   */
  async confirm(): Promise<boolean> {
    const waiting = await this.waiting();
    if (!waiting) return true;
    const file = await this.published(waiting);
    if (!file) return false;
    // Taken first: asked twice at once, it is announced once.
    const { rowCount } = await this.pool.query(
      `UPDATE app_releases SET status = 'published', url = $2
        WHERE id = $1 AND status = 'waiting'`,
      [waiting.id, file],
    );
    if (!rowCount) return true;
    const { rows: team } = await this.pool.query<{ id: string }>(
      `SELECT id FROM channels WHERE official = 'team'`,
    );
    try {
      const post = await this.channels.publish(waiting.author, team[0]!.id, {
        text: [`GudVib ${waiting.version} est disponible.`, waiting.notes].join('\n\n').trim(),
      });
      await this.pool.query('UPDATE app_releases SET post_id = $2 WHERE id = $1', [
        waiting.id,
        post.id,
      ]);
    } catch (error) {
      await this.pool.query(`UPDATE app_releases SET status = 'waiting' WHERE id = $1`, [
        waiting.id,
      ]);
      throw error;
    }
    await this.pool.query(
      `UPDATE app_releases SET status = 'replaced' WHERE status = 'published' AND id <> $1`,
      [waiting.id],
    );
    await this.store?.remove(waiting.key);
    return true;
  }

  /** Cancels a waiting version, or stops offering a published one. */
  async withdraw(adminId: string, id: string): Promise<void> {
    const { rows } = await this.pool.query<{ post: string | null; key: string }>(
      `UPDATE app_releases SET status = 'withdrawn'
        WHERE id = $1 AND status IN ('waiting', 'published')
        RETURNING post_id AS post, object_key AS key`,
      [id],
    );
    if (!rows[0]) throw new NotFoundException();
    if (rows[0].post) {
      await this.pool.query('DELETE FROM channel_posts WHERE id = $1', [rows[0].post]);
    }
    await this.store?.remove(rows[0].key);
    await this.log(adminId, 'release.withdraw', id);
  }

  private async waiting(): Promise<Waiting | null> {
    const { rows } = await this.pool.query<Waiting>(
      `SELECT id, version, build, byte_size::int AS size, sha256, notes,
              object_key AS key, created_by AS author
         FROM app_releases WHERE status = 'waiting' AND created_by IS NOT NULL
        ORDER BY build DESC LIMIT 1`,
    );
    return rows[0] ?? null;
  }

  /** The address of the file in the repository, if it is the one sent. */
  private async published(waiting: Waiting): Promise<string | null> {
    try {
      const files = await this.source.files(tagOf(waiting));
      return (
        files.find(
          (file) => file.size === waiting.size && file.digest === `sha256:${waiting.sha256}`,
        )?.url ?? null
      );
    } catch {
      throw new ServiceUnavailableException({ reason: 'releases_unreachable' });
    }
  }

  private files(): MediaStore {
    if (!this.store) throw new ServiceUnavailableException({ reason: 'media_off' });
    return this.store;
  }

  private async log(adminId: string, action: string, target: string): Promise<void> {
    await this.pool.query(
      'INSERT INTO admin_audit_logs (admin_ref, action_code, target_id) VALUES ($1, $2, $3)',
      [adminId, action, target],
    );
  }
}
