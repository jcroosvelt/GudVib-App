// The application's own updates. The server only says which file is the latest:
// Android accepts it on a phone only if it is signed with the same key as the
// application already there.

import {
  ConflictException,
  Inject,
  Injectable,
  NotFoundException,
  ServiceUnavailableException,
} from '@nestjs/common';
import type pg from 'pg';
import { PG_POOL } from '../../database/pg-pool.token.js';
import { ChannelsService } from '../channels/channels.service.js';
import type { AdminRelease, Release } from './dto.js';
import { RELEASE_SOURCE, type ReleaseFile, type ReleaseSource } from './release-source.js';

/** `GudVib-1.1.1-5.apk`: the version, then Android's version code. */
const APK_NAME = /^gudvib-(\d{1,3}(?:\.\d{1,3}){1,3})-(\d{1,9})\.apk$/i;

@Injectable()
export class ReleasesService {
  constructor(
    @Inject(PG_POOL) private readonly pool: pg.Pool,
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
         FROM app_releases ORDER BY build DESC LIMIT 20`,
    );
    return rows.map((row) => ({ ...row, at: row.at.toISOString() }));
  }

  /** The file just added: the team tells everyone, with the button. */
  async publish(adminId: string, tag: string, notes: string): Promise<void> {
    const file = await this.apk(tag);
    const [, version, code] = APK_NAME.exec(file.name)!;
    const build = Number(code);
    const sha256 = /^sha256:([0-9a-f]{64})$/.exec(file.digest ?? '')?.[1];
    if (!sha256) throw new ConflictException({ reason: 'no_digest' });
    const { rowCount } = await this.pool.query(
      'SELECT 1 FROM app_releases WHERE build >= $1 LIMIT 1',
      [build],
    );
    if (rowCount) throw new ConflictException({ reason: 'not_newer' });
    const { rows: team } = await this.pool.query<{ id: string }>(
      `SELECT id FROM channels WHERE official = 'team'`,
    );
    const post = await this.channels.publish(adminId, team[0]!.id, {
      text: [`GudVib ${version} est disponible.`, notes.trim()].join('\n\n').trim(),
    });
    await this.pool.query(`UPDATE app_releases SET status = 'replaced' WHERE status = 'published'`);
    const { rows } = await this.pool.query<{ id: string }>(
      `INSERT INTO app_releases
         (version, build, byte_size, sha256, notes, url, post_id, created_by)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8) RETURNING id`,
      [version, build, file.size, sha256, notes.trim(), file.url, post.id, adminId],
    );
    await this.log(adminId, 'release.publish', rows[0]!.id);
  }

  /** Stops offering a version. Phones that installed it keep it. */
  async withdraw(adminId: string, id: string): Promise<void> {
    const { rows } = await this.pool.query<{ post: string | null }>(
      `UPDATE app_releases SET status = 'withdrawn' WHERE id = $1 AND status = 'published'
        RETURNING post_id AS post`,
      [id],
    );
    if (!rows[0]) throw new NotFoundException();
    if (rows[0].post) {
      await this.pool.query('DELETE FROM channel_posts WHERE id = $1', [rows[0].post]);
    }
    await this.log(adminId, 'release.withdraw', id);
  }

  private async apk(tag: string): Promise<ReleaseFile> {
    let files: ReleaseFile[];
    try {
      files = await this.source.files(tag);
    } catch {
      throw new ServiceUnavailableException({ reason: 'releases_unreachable' });
    }
    const file = files.find((candidate) => APK_NAME.test(candidate.name));
    if (!file) throw new ConflictException({ reason: 'no_apk' });
    return file;
  }

  private async log(adminId: string, action: string, target: string): Promise<void> {
    await this.pool.query(
      'INSERT INTO admin_audit_logs (admin_ref, action_code, target_id) VALUES ($1, $2, $3)',
      [adminId, action, target],
    );
  }
}
