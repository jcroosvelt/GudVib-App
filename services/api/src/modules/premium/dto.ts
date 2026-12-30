import { ApiProperty } from '@nestjs/swagger';
import { IsIn, Matches } from 'class-validator';
import { PAYMENT_METHODS, type PaymentMethod } from './payment-gateway.js';

export class PremiumPlan {
  @ApiProperty() code: string;
  @ApiProperty() months: number;
  /** The price shown, in US cents. */
  @ApiProperty() amountUsdCents: number;
  /** What it comes to in gourdes today. */
  @ApiProperty() amountHtg: number;
}

export class PremiumState {
  /** Whether a payment can be started. */
  @ApiProperty() available: boolean;
  @ApiProperty({ type: [String], enum: PAYMENT_METHODS }) methods: PaymentMethod[];
  /** Means that exist but cannot be chosen for now. */
  @ApiProperty({ type: [String], enum: PAYMENT_METHODS }) unavailable: PaymentMethod[];
  @ApiProperty({ type: [PremiumPlan] }) plans: PremiumPlan[];
  @ApiProperty({ type: String, format: 'date-time', nullable: true }) until: string | null;
  /** An order of the last two days still waits for its payment. */
  @ApiProperty() pending: boolean;
  /** Usernames of my connections who are Premium, for their badge. */
  @ApiProperty({ type: [String] }) contacts: string[];
}

export class PremiumOrderBody {
  @ApiProperty()
  @Matches(/^[a-z0-9_]{1,20}$/)
  plan: string;

  @ApiProperty({ enum: PAYMENT_METHODS })
  @IsIn(PAYMENT_METHODS)
  method: PaymentMethod;
}

export class PremiumOrder {
  @ApiProperty() id: string;
  /** The provider's page where the person pays. */
  @ApiProperty() url: string;
}

export class RedeemBody {
  @ApiProperty()
  @Matches(/^[A-Z0-9]{8,16}$/)
  code: string;
}
