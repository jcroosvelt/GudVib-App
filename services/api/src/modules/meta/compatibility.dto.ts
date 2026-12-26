import { ApiProperty } from '@nestjs/swagger';
import { IsIn, Matches } from 'class-validator';

export const PLATFORMS = ['android', 'ios', 'web'] as const;
export type Platform = (typeof PLATFORMS)[number];

export class CompatibilityQuery {
  @ApiProperty({ enum: PLATFORMS })
  @IsIn(PLATFORMS)
  platform: Platform;

  @ApiProperty({ example: '0.1.0' })
  @Matches(/^\d{1,5}\.\d{1,5}\.\d{1,5}$/)
  version: string;
}

export class CompatibilityResponse {
  @ApiProperty()
  supported: boolean;

  @ApiProperty()
  updateAvailable: boolean;

  @ApiProperty()
  minimumVersion: string;

  @ApiProperty()
  latestVersion: string;
}
