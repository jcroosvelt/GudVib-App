import { R2Store } from '../../src/modules/media/media-store.js';

describe('R2 links', () => {
  it('sign one file, its size and a short time, without the secret', async () => {
    const store = new R2Store('account', 'key-id', 'not-a-real-secret', 'gudvib-media');
    const url = new URL(await store.uploadUrl('object', 1234));
    expect(url.host).toBe('account.r2.cloudflarestorage.com');
    expect(url.pathname).toBe('/gudvib-media/object');
    expect(url.searchParams.get('X-Amz-Expires')).toBe('600');
    expect(url.searchParams.get('X-Amz-SignedHeaders')).toBe('content-length;host');
    expect(url.searchParams.get('X-Amz-Signature')).toMatch(/^[0-9a-f]{64}$/);
    expect(url.toString()).not.toContain('not-a-real-secret');
  });
});
