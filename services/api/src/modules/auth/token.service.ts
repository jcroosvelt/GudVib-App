import {
  Inject,
  Injectable,
  ServiceUnavailableException,
  UnauthorizedException,
} from '@nestjs/common';
import { jwtVerify, SignJWT } from 'jose';
import { createHash, createHmac, randomBytes } from 'node:crypto';
import { ENV, type Env } from '../../config/env.js';

export const ACCESS_TOKEN_SECONDS = 15 * 60;

export interface AccessClaims {
  userId: string;
  /** Session family: revoking it ends every token of this sign-in. */
  sessionId: string;
  deviceId: string;
  securityVersion: number;
}

const ISSUER = 'gudvib-api';
const AUDIENCE = 'gudvib-app';

@Injectable()
export class TokenService {
  constructor(@Inject(ENV) private readonly env: Env) {}

  /**
   * How an address or a number is kept: recognisable when asked for, unreadable
   * otherwise.
   */
  fingerprint(kind: 'email' | 'phone', value: string): string {
    this.assertConfigured();
    return createHmac('sha256', this.env.AUTH_TOKEN_SECRET!)
      .update(`${kind}:${value.trim().toLowerCase()}`)
      .digest('hex');
  }

  private key(): Uint8Array {
    if (!this.env.AUTH_TOKEN_SECRET) throw new ServiceUnavailableException();
    return new TextEncoder().encode(this.env.AUTH_TOKEN_SECRET);
  }

  assertConfigured(): void {
    this.key();
  }

  signAccess(claims: AccessClaims): Promise<string> {
    return new SignJWT({
      sid: claims.sessionId,
      did: claims.deviceId,
      ver: claims.securityVersion,
    })
      .setProtectedHeader({ alg: 'HS256' })
      .setSubject(claims.userId)
      .setIssuer(ISSUER)
      .setAudience(AUDIENCE)
      .setIssuedAt()
      .setExpirationTime(`${ACCESS_TOKEN_SECONDS}s`)
      .sign(this.key());
  }

  async verifyAccess(token: string): Promise<AccessClaims> {
    const key = this.key();
    try {
      const { payload } = await jwtVerify(token, key, {
        issuer: ISSUER,
        audience: AUDIENCE,
        algorithms: ['HS256'],
      });
      return {
        userId: payload.sub!,
        sessionId: String(payload['sid']),
        deviceId: String(payload['did']),
        securityVersion: Number(payload['ver']),
      };
    } catch {
      throw new UnauthorizedException();
    }
  }

  /** Who an `Authorization` header speaks for, if its token is genuine. */
  async accountOf(authorization: string): Promise<string | undefined> {
    const [scheme, token] = authorization.split(' ');
    if (scheme !== 'Bearer' || !token) return undefined;
    try {
      return (await this.verifyAccess(token)).userId;
    } catch {
      return undefined;
    }
  }

  /** Opaque refresh token; only its hash is stored. */
  newRefresh(): { token: string; hash: Buffer } {
    const token = randomBytes(32).toString('base64url');
    return { token, hash: this.hashRefresh(token) };
  }

  hashRefresh(token: string): Buffer {
    return createHash('sha256').update(token).digest();
  }
}
