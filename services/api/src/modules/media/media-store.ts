import { createHmac, timingSafeEqual } from 'node:crypto';
import { createReadStream, createWriteStream } from 'node:fs';
import { mkdir, readFile, rename, rm, stat, writeFile } from 'node:fs/promises';
import { join, resolve } from 'node:path';
import { Transform, type Readable } from 'node:stream';
import { pipeline } from 'node:stream/promises';
import { AwsClient } from 'aws4fetch';
import type { Env } from '../../config/env.js';

export const MEDIA_STORE = Symbol('MEDIA_STORE');

/** Minutes a link to a file stays usable. */
const LINK_SECONDS = 600;

/**
 * Where the encrypted files live. Clients always send and fetch them with the
 * links given here, so changing of storage changes nothing for them.
 */
export interface MediaStore {
  uploadUrl(key: string, size: number): Promise<string>;
  /** With [filename], the file is saved under that name. */
  downloadUrl(key: string, filename?: string): Promise<string>;
  /** Size of the stored file, null when there is none. */
  size(key: string): Promise<number | null>;
  remove(key: string): Promise<void>;
  /** For what the API itself stores and reads: small and sealed. */
  put(key: string, bytes: Buffer): Promise<void>;
  /** Null when there is no such file. */
  get(key: string): Promise<Buffer | null>;
}

/** Cloudflare R2, through links signed for one file and a short time. */
export class R2Store implements MediaStore {
  private readonly client: AwsClient;
  private readonly base: string;

  constructor(account: string, keyId: string, secret: string, bucket: string) {
    this.client = new AwsClient({
      accessKeyId: keyId,
      secretAccessKey: secret,
      service: 's3',
      region: 'auto',
    });
    this.base = `https://${account}.r2.cloudflarestorage.com/${bucket}`;
  }

  private async sign(
    method: string,
    key: string,
    headers?: Record<string, string>,
    query?: Record<string, string>,
  ) {
    const url = new URL(`${this.base}/${key}`);
    for (const [name, value] of Object.entries(query ?? {})) url.searchParams.set(name, value);
    url.searchParams.set('X-Amz-Expires', String(LINK_SECONDS));
    const signed = await this.client.sign(new Request(url, { method, headers }), {
      // The announced size is part of the signature: no larger file gets in.
      aws: { signQuery: true, allHeaders: true },
    });
    return signed.url;
  }

  /**
   * Lists one object, then erases one that never exists: tells whether the keys
   * and the bucket are right, and whether the keys may write.
   */
  async check(): Promise<string> {
    const url = new URL(this.base);
    url.searchParams.set('list-type', '2');
    url.searchParams.set('max-keys', '1');
    try {
      const response = await this.client.fetch(url.toString(), {
        signal: AbortSignal.timeout(8_000),
      });
      if (response.ok) {
        const erased = await this.client.fetch(`${this.base}/health-check`, {
          method: 'DELETE',
          signal: AbortSignal.timeout(8_000),
        });
        if (erased.status === 401 || erased.status === 403) return 'keys cannot write';
        return erased.ok ? 'ok' : `storage answered ${erased.status}`;
      }
      if (response.status === 401 || response.status === 403) return 'keys refused';
      if (response.status === 404) return 'bucket not found';
      return `storage answered ${response.status}`;
    } catch {
      return 'storage unreachable';
    }
  }

  uploadUrl(key: string, size: number): Promise<string> {
    return this.sign('PUT', key, { 'content-length': String(size) });
  }

  downloadUrl(key: string, filename?: string): Promise<string> {
    return this.sign(
      'GET',
      key,
      undefined,
      filename
        ? {
            'response-content-disposition': `attachment; filename="${filename}"`,
            'response-content-type': 'application/vnd.android.package-archive',
          }
        : undefined,
    );
  }

  async size(key: string): Promise<number | null> {
    const response = await fetch(await this.sign('HEAD', key), { method: 'HEAD' });
    if (response.status === 404) return null;
    if (!response.ok) throw new Error(`Storage answered ${response.status}`);
    return Number(response.headers.get('content-length'));
  }

  async remove(key: string): Promise<void> {
    const response = await fetch(await this.sign('DELETE', key), { method: 'DELETE' });
    if (!response.ok && response.status !== 404) {
      throw new Error(`Storage answered ${response.status}`);
    }
  }

  async put(key: string, bytes: Buffer): Promise<void> {
    const url = await this.sign('PUT', key, { 'content-length': String(bytes.length) });
    const response = await fetch(url, { method: 'PUT', body: new Uint8Array(bytes) });
    if (!response.ok) throw new Error(`Storage answered ${response.status}`);
  }

  async get(key: string): Promise<Buffer | null> {
    const response = await fetch(await this.sign('GET', key));
    if (response.status === 404) return null;
    if (!response.ok) throw new Error(`Storage answered ${response.status}`);
    return Buffer.from(await response.arrayBuffer());
  }
}

/**
 * A folder of the API server, for development and tests. The API itself then
 * serves the links, signed the same way.
 */
export class LocalStore implements MediaStore {
  private readonly root: string;

  constructor(
    directory: string,
    private readonly secret: string,
  ) {
    this.root = resolve(directory);
  }

  private signature(method: string, key: string, size: number, until: number): string {
    return createHmac('sha256', this.secret)
      .update(`${method}\n${key}\n${size}\n${until}`)
      .digest('base64url');
  }

  private link(method: string, key: string, size: number): string {
    const until = Math.floor(Date.now() / 1000) + LINK_SECONDS;
    const query = new URLSearchParams({
      size: String(size),
      until: String(until),
      sig: this.signature(method, key, size, until),
    });
    // Relative: the client resolves it against the API it already talks to.
    return `media/content/${key}?${query.toString()}`;
  }

  allows(method: string, key: string, size: number, until: number, sig: string): boolean {
    const expected = Buffer.from(this.signature(method, key, size, until));
    const given = Buffer.from(sig);
    return (
      until > Date.now() / 1000 &&
      expected.length === given.length &&
      timingSafeEqual(expected, given)
    );
  }

  private path(key: string): string {
    // Keys are made by the server from a UUID; nothing else reaches the disk.
    if (!/^[0-9a-f-]{36}$/.test(key)) throw new Error('Unexpected key');
    return join(this.root, key);
  }

  uploadUrl(key: string, size: number): Promise<string> {
    return Promise.resolve(this.link('PUT', key, size));
  }

  downloadUrl(key: string): Promise<string> {
    return Promise.resolve(this.link('GET', key, 0));
  }

  /** Stores [body], which must be exactly [size] bytes. */
  async write(key: string, body: Readable, size: number): Promise<boolean> {
    await mkdir(this.root, { recursive: true });
    const partial = `${this.path(key)}.partial`;
    let received = 0;
    const count = new Transform({
      transform(chunk: Buffer, _encoding, done) {
        received += chunk.length;
        done(received > size ? new Error('Too large') : null, chunk);
      },
    });
    try {
      await pipeline(body, count, createWriteStream(partial));
      if (received !== size) return false;
      await rename(partial, this.path(key));
      return true;
    } catch {
      return false;
    } finally {
      await rm(partial, { force: true });
    }
  }

  read(key: string): Readable {
    return createReadStream(this.path(key));
  }

  async size(key: string): Promise<number | null> {
    try {
      return (await stat(this.path(key))).size;
    } catch {
      return null;
    }
  }

  async remove(key: string): Promise<void> {
    await rm(this.path(key), { force: true });
  }

  async put(key: string, bytes: Buffer): Promise<void> {
    await mkdir(this.root, { recursive: true });
    await writeFile(this.path(key), bytes);
  }

  async get(key: string): Promise<Buffer | null> {
    try {
      return await readFile(this.path(key));
    } catch {
      return null;
    }
  }
}

/** Null when media are off. */
export function mediaStore(env: Env): MediaStore | null {
  if (env.MEDIA_STORE === 'r2') {
    return new R2Store(
      env.R2_ACCOUNT_ID!,
      env.R2_ACCESS_KEY_ID!,
      env.R2_SECRET_ACCESS_KEY!,
      env.R2_BUCKET!,
    );
  }
  if (env.MEDIA_STORE === 'local') {
    return new LocalStore(env.MEDIA_DIR, env.AUTH_TOKEN_SECRET!);
  }
  return null;
}
