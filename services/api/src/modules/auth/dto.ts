import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { IsIn, IsOptional, IsString, IsUUID, Length, MaxLength } from 'class-validator';
import { PLATFORMS, type Platform } from '../meta/compatibility.dto.js';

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
}

export class MeResponse {
  @ApiProperty({ type: Profile, nullable: true })
  profile: Profile | null;
}

export class AvailabilityResponse {
  @ApiProperty()
  available: boolean;

  @ApiProperty({ enum: ['invalid', 'reserved', 'taken'], nullable: true })
  reason: 'invalid' | 'reserved' | 'taken' | null;
}
