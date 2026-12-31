// The application's own updates. The administrator sends the file, it is
// checked, kept in the file store and announced by the team. The download link
// is the website's own. Android accepts an update only if it is signed with the
// same key as the application on the phone.

import { createHash } from 'node:crypto';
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
import type { AdminRelease, Release, ReleaseBody, ReleaseUpload } from './dto.js';

const SITE = 'https://gudvib-app.vercel.app';

/** The one address of the application, on the website. */
export const DOWNLOAD_LINK = `${SITE}/GudVib.apk`;

/** The copy the website keeps of the version put in its own files. */
export const SITE_COPY = `${SITE}/apk/GudVib.apk`;

@Injectable()
export class ReleasesService {
  constructor(
    @Inject(PG_POOL) private readonly pool: pg.Pool,
    @Inject(MEDIA_STORE) private readonly store: MediaStore | null,
    @Inject(ChannelsService) private readonly channels: ChannelsService,
  ) {}

  async latest(): Promise<Release | null> {
    const { rows } = await this.pool.query<Release>(
      `SELECT version, build, byte_size::int AS size, sha256, notes,
              post_id AS "postId", $1::text AS url
         FROM app_releases WHERE status = 'published'
        ORDER BY build DESC LIMIT 1`,
      [DOWNLOAD_LINK],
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

  /** Where the website's link leads: the file of the last version. */
  async file(): Promise<string> {
    const { rows } = await this.pool.query<{
      url: string | null;
      key: string;
      version: string;
      build: number;
    }>(
      `SELECT url, object_key AS key, version, build FROM app_releases
        WHERE status = 'published' ORDER BY build DESC LIMIT 1`,
    );
    const last = rows[0];
    // A version from before the file store kept them: the website has its copy.
    if (!last || last.url !== DOWNLOAD_LINK || !this.store) return SITE_COPY;
    const link = await this.store.downloadUrl(last.key, `GudVib-${last.version}-${last.build}.apk`);
    // The local store of development answers with a path of the API.
    return link.startsWith('https:') ? link : `/v1/${link}`;
  }

  /** The file has arrived: checked, then offered and announced to everyone. */
  async submit(adminId: string, id: string): Promise<void> {
    const store = this.files();
    const { rows } = await this.pool.query<{
      version: string;
      size: number;
      sha256: string;
      notes: string;
      key: string;
    }>(
      `SELECT version, byte_size::int AS size, sha256, notes, object_key AS key
         FROM app_releases WHERE id = $1 AND status = 'uploading'`,
      [id],
    );
    const sent = rows[0];
    if (!sent) throw new NotFoundException();
    if ((await store.size(sent.key)) !== sent.size) {
      throw new BadRequestException('file_missing');
    }
    const bytes = await store.get(sent.key);
    if (!bytes || createHash('sha256').update(bytes).digest('hex') !== sent.sha256) {
      throw new BadRequestException('file_damaged');
    }
    // Taken first: asked twice at once, it is announced once.
    const { rowCount } = await this.pool.query(
      `UPDATE app_releases SET status = 'published', url = $2
        WHERE id = $1 AND status = 'uploading'`,
      [id, DOWNLOAD_LINK],
    );
    if (!rowCount) return;
    const { rows: team } = await this.pool.query<{ id: string }>(
      `SELECT id FROM channels WHERE official = 'team'`,
    );
    try {
      const post = await this.channels.publish(
        adminId,
        team[0]!.id,
        { text: [`GudVib ${sent.version} est disponible.`, sent.notes].join('\n\n').trim() },
        { release: true },
      );
      await this.pool.query('UPDATE app_releases SET post_id = $2 WHERE id = $1', [id, post.id]);
    } catch (error) {
      await this.pool.query(`UPDATE app_releases SET status = 'uploading' WHERE id = $1`, [id]);
      throw error;
    }
    // Only the last version's file is kept.
    const { rows: old } = await this.pool.query<{ key: string }>(
      `UPDATE app_releases SET status = 'replaced' WHERE status = 'published' AND id <> $1
        RETURNING object_key AS key`,
      [id],
    );
    for (const { key } of old) await store.remove(key);
    await this.log(adminId, 'release.publish', id);
  }

  /** Stops offering a version. */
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
