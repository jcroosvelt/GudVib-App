import { ApiProperty } from '@nestjs/swagger';
import {
  IsBoolean,
  IsDateString,
  IsInt,
  IsOptional,
  IsString,
  IsUUID,
  Matches,
  Max,
  MaxLength,
  Min,
} from 'class-validator';

/** In the currency's smallest unit; far from what a number can no longer hold. */
export const MAX_AMOUNT = 1_000_000_000_000;

export class NewWalletBody {
  /** Chosen by the device: sent twice, it is made once. */
  @IsUUID()
  id!: string;

  @IsString()
  @Matches(/\S/)
  @MaxLength(80)
  title!: string;

  @IsOptional()
  @IsString()
  @MaxLength(500)
  description?: string;

  /** ISO 4217 code. */
  @Matches(/^[A-Z]{3}$/)
  currency!: string;

  @IsOptional()
  @IsInt()
  @Min(1)
  @Max(MAX_AMOUNT)
  goal?: number;

  /** A day, as 2027-03-31. */
  @IsOptional()
  @IsDateString({ strict: true })
  @MaxLength(10)
  deadline?: string;
}

export class NewContributionBody {
  @IsUUID()
  id!: string;

  @IsInt()
  @Min(1)
  @Max(MAX_AMOUNT)
  amount!: number;

  @IsOptional()
  @IsString()
  @MaxLength(200)
  note?: string;
}

export class DecisionBody {
  @IsBoolean()
  confirmed!: boolean;
}

export class NewExpenseBody {
  @IsUUID()
  id!: string;

  @IsInt()
  @Min(1)
  @Max(MAX_AMOUNT)
  amount!: number;

  @IsString()
  @Matches(/\S/)
  @MaxLength(120)
  label!: string;

  @IsOptional()
  @IsString()
  @MaxLength(64)
  receiptMessageId?: string;
}

export class WalletSummary {
  id!: string;
  title!: string;
  currency!: string;
  @ApiProperty({ type: Number, nullable: true })
  goal!: number | null;
  /** Confirmed contributions only. */
  confirmed!: number;
  spent!: number;
  balance!: number;
  closed!: boolean;
}

export class WalletList {
  @ApiProperty({ type: [WalletSummary] })
  wallets!: WalletSummary[];
}

export class Contribution {
  id!: string;
  name!: string;
  mine!: boolean;
  amount!: number;
  note!: string;
  /** pending, confirmed, rejected or withdrawn. */
  status!: string;
  at!: string;
}

export class Expense {
  id!: string;
  name!: string;
  amount!: number;
  label!: string;
  @ApiProperty({ type: String, nullable: true })
  receiptMessageId!: string | null;
  voided!: boolean;
  at!: string;
}

export class WalletEvent {
  name!: string;
  action!: string;
  @ApiProperty({ type: Number, nullable: true })
  amount!: number | null;
  at!: string;
}

export class Wallet extends WalletSummary {
  description!: string;
  @ApiProperty({ type: String, nullable: true })
  deadline!: string | null;
  /** Declared and not yet confirmed: not money collected. */
  pending!: number;
  /** Whether this account may confirm, spend and close. */
  manage!: boolean;
  @ApiProperty({ type: [Contribution] })
  contributions!: Contribution[];
  @ApiProperty({ type: [Expense] })
  expenses!: Expense[];
  @ApiProperty({ type: [WalletEvent] })
  journal!: WalletEvent[];
}
