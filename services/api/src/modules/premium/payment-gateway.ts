import { BadGatewayException, Logger } from '@nestjs/common';
import type { Env } from '../../config/env.js';

export const PAYMENT_GATEWAY = Symbol('PAYMENT_GATEWAY');

/** As the provider names them, the card first. */
export const PAYMENT_METHODS = ['carte', 'moncash', 'natcash', 'kashpaw'] as const;

/** Shown, but not to be chosen: card payments do not work yet at the provider. */
export const CLOSED_METHODS: readonly (typeof PAYMENT_METHODS)[number][] = ['carte'];
export type PaymentMethod = (typeof PAYMENT_METHODS)[number];

export interface PaymentState {
  paid: boolean;
  /** As the provider reports it; its currency for a card is not documented. */
  amount: number;
}

export interface PaymentGateway {
  /** Opens a payment and returns the page where the person pays. */
  create(reference: string, amount: number, method: PaymentMethod): Promise<string>;
  /** What the provider knows of the payment; null when it cannot say. */
  verify(reference: string): Promise<PaymentState | null>;
}

/** https://plopplop.solutionip.app/paiement-doc */
export class PlopPlopGateway implements PaymentGateway {
  private readonly logger = new Logger(PlopPlopGateway.name);

  constructor(
    private readonly clientId: string,
    private readonly base = 'https://plopplop.solutionip.app',
  ) {}

  async create(reference: string, amount: number, method: PaymentMethod): Promise<string> {
    const answer = await this.post('api/paiement-marchand', {
      refference_id: reference,
      montant: amount,
      payment_method: method,
    });
    const url = answer?.['url'];
    if (answer?.['status'] !== true || typeof url !== 'string' || !url.startsWith('https://')) {
      throw new BadGatewayException({ reason: 'payment_refused' });
    }
    return url;
  }

  async verify(reference: string): Promise<PaymentState | null> {
    // `refference_id` is spelt that way by the provider.
    const answer = await this.post('api/paiement-verify', { refference_id: reference });
    if (answer?.['status'] !== true || answer['refference_id'] !== reference) return null;
    return { paid: answer['trans_status'] === 'ok', amount: Number(answer['montant']) };
  }

  private async post(path: string, body: object): Promise<Record<string, unknown> | null> {
    try {
      const response = await fetch(`${this.base}/${path}`, {
        method: 'POST',
        headers: { 'content-type': 'application/json', accept: 'application/json' },
        body: JSON.stringify({ client_id: this.clientId, ...body }),
        signal: AbortSignal.timeout(15_000),
      });
      if (!response.ok) {
        this.logger.warn(`Payment provider answered ${response.status}`);
        return null;
      }
      return (await response.json()) as Record<string, unknown>;
    } catch (error) {
      this.logger.warn(`Payment provider unreachable: ${(error as Error).name}`);
      return null;
    }
  }
}

export const paymentGateway = (env: Env): PaymentGateway | null =>
  env.PLOPPLOP_CLIENT_ID ? new PlopPlopGateway(env.PLOPPLOP_CLIENT_ID) : null;
