import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import {
  ArrayMaxSize,
  IsArray,
  IsEmail,
  IsIn,
  IsOptional,
  IsString,
  MaxLength,
  ValidateIf,
} from 'class-validator';

export const SITUATIONS = ['single', 'relationship', 'married', 'other'] as const;
/** The details that may be shown on a profile. The number is never kept. */
export const SHOWABLE = [
  'firstName',
  'lastName',
  'birthDate',
  'contactEmail',
  'city',
  'situation',
] as const;
export const SUPPORT_CATEGORIES = ['help', 'bug', 'idea', 'other'] as const;
export const REPORT_REASONS = [
  'spam',
  'harassment',
  'impersonation',
  'illegal_content',
  'other',
] as const;

export class UpdateDetailsBody {
  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MaxLength(60)
  firstName?: string;

  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MaxLength(60)
  lastName?: string;

  /** `AAAA-MM-JJ`, empty to remove it. */
  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MaxLength(10)
  birthDate?: string;

  @ApiPropertyOptional()
  @ValidateIf((body: UpdateDetailsBody) => Boolean(body.contactEmail))
  @IsEmail()
  @MaxLength(254)
  contactEmail?: string;

  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MaxLength(80)
  city?: string;

  /** With its `+` country code, empty to remove it. */
  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MaxLength(30)
  phone?: string;

  @ApiPropertyOptional({ enum: [...SITUATIONS, ''] })
  @IsOptional()
  @IsIn([...SITUATIONS, ''])
  situation?: string;

  /** Those the accepted connections see: all, unless hidden. Kept when left out. */
  @ApiPropertyOptional({ enum: SHOWABLE, isArray: true })
  @IsOptional()
  @IsArray()
  @ArrayMaxSize(SHOWABLE.length)
  @IsIn(SHOWABLE, { each: true })
  shown?: string[];
}

export class Details {
  @ApiProperty({ type: String, nullable: true })
  firstName: string | null;

  @ApiProperty({ type: String, nullable: true })
  lastName: string | null;

  @ApiProperty({ type: String, nullable: true })
  birthDate: string | null;

  @ApiProperty({ type: String, nullable: true })
  contactEmail: string | null;

  @ApiProperty({ type: String, nullable: true })
  city: string | null;

  /** The last two digits of the number, which itself is not kept. */
  @ApiProperty({ type: String, nullable: true })
  phoneEnd: string | null;

  @ApiProperty({ type: String, nullable: true, enum: SITUATIONS })
  situation: string | null;

  @ApiProperty({ type: [String], enum: SHOWABLE })
  shown: string[];
}

export class AvatarBody {
  /** A JPEG of at most 100 kB, in base64. */
  @ApiProperty()
  @IsString()
  @MaxLength(136_600)
  image: string;
}

export class Avatar {
  @ApiProperty()
  image: string;

  @ApiProperty()
  version: number;
}

export class AvatarVersion {
  @ApiProperty()
  version: number;
}

export class Contact {
  @ApiProperty()
  username: string;

  @ApiProperty()
  displayName: string;

  /** Added by hand, rather than only known through a conversation. */
  @ApiProperty()
  saved: boolean;
}

export class ContactList {
  @ApiProperty({ type: [Contact] })
  items: Contact[];
}

export class SupportBody {
  @ApiProperty({ enum: SUPPORT_CATEGORIES })
  @IsIn(SUPPORT_CATEGORIES)
  category: (typeof SUPPORT_CATEGORIES)[number];

  @ApiProperty()
  @IsString()
  @MaxLength(2000)
  message: string;
}

export class ReportBody {
  @ApiProperty({ enum: REPORT_REASONS })
  @IsIn(REPORT_REASONS)
  reason: (typeof REPORT_REASONS)[number];

  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MaxLength(1000)
  details?: string;
}
