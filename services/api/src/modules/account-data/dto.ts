import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { IsOptional, IsString, Matches, MaxLength } from 'class-validator';

export class DeleteAccountBody {
  /** The account's own username, typed again to confirm. Empty before a profile exists. */
  @ApiProperty()
  @IsString()
  @MaxLength(40)
  username!: string;

  /** Required when the account has a two-factor code. */
  @ApiPropertyOptional()
  @IsOptional()
  @Matches(/^\d{4}$/)
  pin?: string;
}

export class AccountExport {
  @ApiProperty()
  createdAt!: string;

  /** One list of rows per subject. */
  @ApiProperty({ type: 'object', additionalProperties: true })
  data!: Record<string, unknown[]>;
}
