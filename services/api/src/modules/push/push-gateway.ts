import { importPKCS8, SignJWT } from 'jose';
import type { Env } from '../../config/env.js';

export const PUSH_GATEWAY = Symbol('PUSH_GATEWAY');

/** What one phone is asked to show. No name and no content ever goes in it. */
export interface PushMessage {
  token: string;
  body: string;
  /** The Android channel, followed by the sound when the phone chose one. */
  channel: string;
  /** A newer notification with the same tag replaces the older one. */
  tag: string;
  /** How many messages wait behind it, for the icon of the application. */
  count?: number;
  data: Record<string, string>;
  /** After this long, not worth showing. */
  seconds: number;
  /** The application writes the notification: the system shows nothing itself. */
  silent?: boolean;
}

export interface PushGateway {
  /** `gone`: the token no longer reaches any phone. */
  send(message: PushMessage): Promise<'sent' | 'gone' | 'failed'>;
  /** `ok`, or what is wrong with the key. */
  check(): Promise<string>;
}

const TOKEN_URL = 'https://oauth2.googleapis.com/token';
const SCOPE = 'https://www.googleapis.com/auth/firebase.messaging';

/** Firebase Cloud Messaging, signed in with the service account key. */
export class FcmGateway implements PushGateway {
  private access?: { until: number; token: Promise<string> };

  constructor(
    private readonly account: NonNullable<Env['FIREBASE']>,
    private readonly http: typeof fetch = fetch,
  ) {}

  private accessToken(): Promise<string> {
    if (this.access && Date.now() < this.access.until) return this.access.token;
    const token = this.signIn();
    this.access = { until: Date.now() + 50 * 60_000, token };
    token.catch(() => (this.access = undefined));
    return token;
  }

  private async signIn() {
    const key = await importPKCS8(this.account.privateKey, 'RS256');
    const assertion = await new SignJWT({ scope: SCOPE })
      .setProtectedHeader({ alg: 'RS256', typ: 'JWT' })
      .setIssuer(this.account.clientEmail)
      .setAudience(TOKEN_URL)
      .setIssuedAt()
      .setExpirationTime('1h')
      .sign(key);
    const response = await this.http(TOKEN_URL, {
      method: 'POST',
      body: new URLSearchParams({
        grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer',
        assertion,
      }),
      signal: AbortSignal.timeout(8_000),
    });
    if (!response.ok) throw new Error('keys refused');
    return ((await response.json()) as { access_token: string }).access_token;
  }

  private async post(body: unknown) {
    return this.http(
      `https://fcm.googleapis.com/v1/projects/${this.account.projectId}/messages:send`,
      {
        method: 'POST',
        headers: {
          authorization: `Bearer ${await this.accessToken()}`,
          'content-type': 'application/json',
        },
        body: JSON.stringify(body),
        signal: AbortSignal.timeout(8_000),
      },
    );
  }

  async send(message: PushMessage) {
    const response = await this.post({
      message: {
        // The installation identifier; `token` is its retired form.
        fid: message.token,
        ...(!message.silent && { notification: { title: 'GudVib', body: message.body } }),
        // The neutral words go along: shown if the phone can read nothing more.
        data: message.silent
          ? { ...message.data, body: message.body, channel: message.channel, tag: message.tag }
          : message.data,
        android: {
          priority: 'HIGH',
          ttl: `${message.seconds}s`,
          ...(!message.silent && {
            notification: {
              channel_id: message.channel,
              tag: message.tag,
              ...(message.count && { notification_count: message.count }),
            },
          }),
        },
      },
    });
    if (response.ok) return 'sent';
    return response.status === 404 ? 'gone' : 'failed';
  }

  async check() {
    try {
      // Checked by the service, delivered to nobody.
      const response = await this.post({ validate_only: true, message: { topic: 'health' } });
      if (response.ok) return 'ok';
      if (response.status === 403) return 'the service account may not send messages';
      return `service answered ${response.status}`;
    } catch (error) {
      const reason = (error as Error).message;
      if (reason === 'keys refused') return reason;
      // A key that cannot even be read was pasted damaged.
      return /pkcs8|key|asn/i.test(reason) ? 'private_key malformed' : 'service unreachable';
    }
  }
}
