import { exportPKCS8, generateKeyPair } from 'jose';
import { beforeAll, describe, expect, it } from 'vitest';
import { FcmGateway } from '../../src/modules/push/push-gateway.js';

describe('the Firebase gateway', () => {
  let privateKey: string;
  beforeAll(async () => {
    privateKey = await exportPKCS8(
      (await generateKeyPair('RS256', { extractable: true })).privateKey,
    );
  });

  const gateway = (answers: (url: string) => Response, sent: unknown[] = []) =>
    new FcmGateway(
      { projectId: 'demo', clientEmail: 'push@demo.iam.gserviceaccount.com', privateKey },
      (async (url: string, init: RequestInit) => {
        if (url.includes('fcm.')) sent.push(JSON.parse(init.body as string));
        return answers(url);
      }) as typeof fetch,
    );
  const token = () => Response.json({ access_token: 'short-lived' });
  const message = {
    token: 'phone',
    body: 'Nouveau message',
    channel: 'messages' as const,
    tag: 'chat',
    data: { kind: 'message', chat: 'chat' },
    seconds: 60,
  };

  it('signs in once and asks the phone to show neutral words', async () => {
    const sent: unknown[] = [];
    let signedIn = 0;
    const push = gateway((url) => {
      if (url.includes('oauth2')) {
        signedIn++;
        return token();
      }
      return Response.json({});
    }, sent);
    expect(await push.send(message)).toBe('sent');
    expect(await push.send(message)).toBe('sent');
    expect(signedIn).toBe(1);
    expect(sent[0]).toMatchObject({
      message: {
        token: 'phone',
        notification: { title: 'GudVib', body: 'Nouveau message' },
        android: { priority: 'HIGH', notification: { channel_id: 'messages', tag: 'chat' } },
      },
    });
  });

  it('reports a phone that left, and a key that is refused', async () => {
    const gone = gateway((url) =>
      url.includes('oauth2') ? token() : new Response('', { status: 404 }),
    );
    expect(await gone.send(message)).toBe('gone');
    expect(await gateway(() => new Response('', { status: 400 })).check()).toBe('keys refused');
    const forbidden = gateway((url) =>
      url.includes('oauth2') ? token() : new Response('', { status: 403 }),
    );
    expect(await forbidden.check()).toBe('the service account may not send messages');
  });
});
