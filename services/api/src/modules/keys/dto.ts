import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { ArrayMaxSize, IsArray, IsBase64, IsOptional, IsString, MaxLength } from 'class-validator';

export const MAX_UPLOAD = 50;
const MAX_PACKAGE = 2000;

export class PublishKeysBody {
  /** Ed25519 public key of this device, base64. It can never be replaced. */
  @ApiProperty()
  @IsBase64()
  @MaxLength(44)
  identityKey: string;

  /** MLS key packages, each used once. The server cannot read more than bytes. */
  @ApiProperty({ type: [String] })
  @IsArray()
  @ArrayMaxSize(MAX_UPLOAD)
  @IsString({ each: true })
  @IsBase64({}, { each: true })
  @MaxLength(MAX_PACKAGE, { each: true })
  keyPackages: string[];

  /** Handed out only when the single-use ones are exhausted. */
  @ApiPropertyOptional()
  @IsOptional()
  @IsBase64()
  @MaxLength(MAX_PACKAGE)
  lastResort?: string;
}

export class KeyStatus {
  /** The name this device carries inside encrypted conversations. */
  @ApiProperty()
  identity: string;

  @ApiProperty()
  published: boolean;

  @ApiProperty()
  available: number;

  @ApiProperty()
  hasLastResort: boolean;
}

export class ClaimedKeyPackage {
  @ApiProperty()
  identity: string;

  @ApiProperty()
  signatureKey: string;

  @ApiProperty()
  data: string;
}

export class ClaimedKeyPackageList {
  @ApiProperty({ type: [ClaimedKeyPackage] })
  items: ClaimedKeyPackage[];
}
