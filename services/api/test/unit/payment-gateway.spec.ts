import { afterEach, vi } from 'vitest';
import { loadEnv } from '../../src/config/env.js';
import { PlopPlopGateway } from '../../src/modules/premium/payment-gateway.js';

const answer = (body: unknown, status = 200) =>
  vi.fn(
    async (_url: string, _init: { body: string }) => new Response(JSON.stringify(body), { status }),
  );

describe('PlopPlop', () => {
  afterEach(() => vi.unstubAllGlobals());
  const gateway = new PlopPlopGateway('pp_merchant');

  it('opens a payment with the fields of its documentation', async () => {
    const http = answer({ status: true, url: 'https://pay.example.test/1' });
    vi.stubGlobal('fetch', http);
    await expect(gateway.create('GVref', 500, 'carte')).resolves.toBe('https://pay.example.test/1');
    const [url, init] = http.mock.calls[0]!;
    expect(url).toBe('https://plopplop.solutionip.app/api/paiement-marchand');
    expect(JSON.parse(init.body)).toEqual({
      client_id: 'pp_merchant',
      refference_id: 'GVref',
      montant: 500,
      payment_method: 'carte',
    });
  });

  it('refuses an answer without a page to pay on', async () => {
    vi.stubGlobal('fetch', answer({ status: true, url: null }));
    await expect(gateway.create('GVref', 500, 'moncash')).rejects.toThrow();
    vi.stubGlobal('fetch', answer({}, 404));
    await expect(gateway.create('GVref', 500, 'moncash')).rejects.toThrow();
  });

  it('counts a payment as made only when it says so, for that reference', async () => {
    const reply = { status: true, refference_id: 'GVref', trans_status: 'ok', montant: 500 };
    vi.stubGlobal('fetch', answer(reply));
    await expect(gateway.verify('GVref')).resolves.toEqual({ paid: true, amount: 500 });
    await expect(gateway.verify('GVother')).resolves.toBeNull();
    vi.stubGlobal('fetch', answer({ ...reply, trans_status: 'no' }));
    await expect(gateway.verify('GVref')).resolves.toEqual({ paid: false, amount: 500 });
    vi.stubGlobal('fetch', answer({}, 503));
    await expect(gateway.verify('GVref')).resolves.toBeNull();
  });

  it('forgives a label pasted with the merchant number, and names a bad one', () => {
    const env = (value: string) =>
      loadEnv({
        DATABASE_URL: 'postgres://user:pass@localhost:5432/gudvib',
        PLOPPLOP_CLIENT_ID: value,
      });
    expect(env(' "client_id: pp_abcd1234" ').PLOPPLOP_CLIENT_ID).toBe('pp_abcd1234');
    expect(env('PLOPPLOP_CLIENT_ID=pp_abcd1234').PLOPPLOP_CLIENT_ID).toBe('pp_abcd1234');
    expect(env('pp abcd').PAYMENT_PROBLEM).toBe('PLOPPLOP_CLIENT_ID malformed');
  });
});
