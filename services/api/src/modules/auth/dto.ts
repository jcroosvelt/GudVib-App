import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import {
  IsBoolean,
  IsIn,
  IsOptional,
  IsString,
  IsUUID,
  Length,
  Matches,
  MaxLength,
} from 'class-validator';
import { PLATFORMS, type Platform } from '../meta/compatibility.dto.js';

const PIN = /^\d{4}$/;

export class GoogleSignInBody {
  @ApiProperty()
  @IsString()
  @Length(20, 8192)
  idToken: string;

  @ApiProperty({ enum: PLATFORMS })
  @IsIn(PLATFORMS)
  platform: Platform;

  /** Device id from an earlier sign-in of this installation. */
  @ApiPropertyOptional()
  @IsOptional()
  @IsUUID()
  deviceId?: string;

  /** Received with that device id: proves it is the same installation. */
  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @Length(40, 100)
  deviceSecret?: string;

  /** Two-factor code, asked from a new installation. */
  @ApiPropertyOptional({ example: '0000' })
  @IsOptional()
  @Matches(PIN)
  pin?: string;

  /** Code forgotten: asks for its delayed removal. */
  @ApiPropertyOptional()
  @IsOptional()
  @IsBoolean()
  forgotPin?: boolean;
}

export class PinBody {
  @ApiProperty({ example: '0000' })
  @Matches(PIN)
  pin: string;

  @ApiPropertyOptional()
  @IsOptional()
  @Matches(PIN)
  currentPin?: string;
}

export class RefreshBody {
  @ApiProperty()
  @IsString()
  @Length(40, 100)
  refreshToken: string;
}

export class CreateProfileBody {
  @ApiProperty({ example: 'marie.d' })
  @IsString()
  @MaxLength(40)
  username: string;

  @ApiProperty({ example: 'Marie' })
  @IsString()
  @MaxLength(100)
  displayName: string;
}

export class Profile {
  @ApiProperty()
  username: string;

  @ApiProperty()
  displayName: string;

  @ApiProperty({ type: String, nullable: true })
  bio: string | null;
}

export class SessionResponse {
  @ApiProperty()
  accessToken: string;

  @ApiProperty()
  expiresIn: number;

  @ApiProperty()
  refreshToken: string;

  @ApiProperty()
  deviceId: string;

  @ApiProperty({ type: Profile, nullable: true })
  profile: Profile | null;

  @ApiProperty({ type: String, nullable: true })
  suggestedName: string | null;

  /** False until the account has chosen its two-factor code. */
  @ApiProperty()
  hasPin: boolean;

  /** Given at sign-in only, to be kept by the installation. */
  @ApiPropertyOptional()
  deviceSecret?: string;
}

export class MeResponse {
  @ApiProperty({ type: Profile, nullable: true })
  profile: Profile | null;

  /** Whether this account runs the service. */
  @ApiProperty()
  admin: boolean;
}

export class AvailabilityResponse {
  @ApiProperty()
  available: boolean;

  @ApiProperty({ enum: ['invalid', 'reserved', 'taken'], nullable: true })
  reason: 'invalid' | 'reserved' | 'taken' | null;
}
