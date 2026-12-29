import { ServiceUnavailableException, UnauthorizedException } from '@nestjs/common';
import { createRemoteJWKSet, errors, jwtVerify, type JWTVerifyGetKey } from 'jose';

export const GOOGLE_VERIFIER = Symbol('GOOGLE_VERIFIER');

export interface GoogleIdentity {
  subject: string;
  /** Only used to prefill the display name; never stored from here. */
  name: string | null;
  /** Verified by Google; only its fingerprint is ever stored. */
  email: string | null;
}

const ISSUERS = ['https://accounts.google.com', 'accounts.google.com'];
const CERTS = new URL('https://www.googleapis.com/oauth2/v3/certs');

/** Checks signature, issuer, audience and expiry of a Google ID token. */
export class GoogleVerifier {
  constructor(
    private readonly clientIds: string[],
    private readonly keys: JWTVerifyGetKey = createRemoteJWKSet(CERTS),
  ) {}

  async verify(idToken: string): Promise<GoogleIdentity> {
    if (this.clientIds.length === 0) throw new ServiceUnavailableException();
    try {
      const { payload } = await jwtVerify(idToken, this.keys, {
        issuer: ISSUERS,
        audience: this.clientIds,
        algorithms: ['RS256'],
        requiredClaims: ['sub', 'exp'],
      });
      const name = typeof payload['name'] === 'string' ? payload['name'].slice(0, 50) : null;
      const email =
        payload['email_verified'] === true && typeof payload['email'] === 'string'
          ? payload['email']
          : null;
      return { subject: payload.sub!, name, email };
    } catch (error) {
      // Google's keys unreachable is our failure, not a bad token.
      if (error instanceof errors.JOSEError && !(error instanceof errors.JWKSTimeout)) {
        throw new UnauthorizedException();
      }
      throw new ServiceUnavailableException();
    }
  }
}
