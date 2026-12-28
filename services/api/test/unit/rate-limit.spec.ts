import { MemoryRateLimitStore, tracker } from '../../src/common/rate-limit.js';

describe('Request limits', () => {
  it('counts per window and starts again after it', async () => {
    vi.useFakeTimers();
    const store = new MemoryRateLimitStore();
    expect((await store.increment('a', 60_000)).hits).toBe(1);
    expect(await store.increment('a', 60_000)).toEqual({ hits: 2, seconds: 60 });
    expect((await store.increment('b', 60_000)).hits).toBe(1);
    vi.advanceTimersByTime(60_000);
    expect((await store.increment('a', 60_000)).hits).toBe(1);
    vi.useRealTimers();
  });

  it('counts a whole IPv6 subnet as one address', () => {
    expect(tracker('2001:db8:1:2:aaaa::1')).toBe(tracker('2001:db8:1:2::ffff'));
    expect(tracker('2001:db8::1')).toBe('2001:db8:0:0');
    expect(tracker('203.0.113.7')).toBe('203.0.113.7');
    expect(tracker('::ffff:203.0.113.7')).toBe('::ffff:203.0.113.7');
  });
});
