import { ApiProperty } from '@nestjs/swagger';
import {
  ArrayMaxSize,
  IsArray,
  IsBoolean,
  IsLatitude,
  IsLongitude,
  IsOptional,
  IsString,
  MaxLength,
} from 'class-validator';
import { Contact } from './people.dto.js';

export const MAX_PHONEBOOK = 3000;

export class PhonebookBody {
  /** Numbers with their `+` country code; the others are ignored. */
  @ApiProperty({ type: [String] })
  @IsArray()
  @ArrayMaxSize(MAX_PHONEBOOK)
  @IsString({ each: true })
  @MaxLength(30, { each: true })
  numbers: string[];
}

export class Suggestions {
  /** This account gave its phone book. */
  @ApiProperty()
  enabled: boolean;

  /** Without a number of its own, nobody who has it can be suggested. */
  @ApiProperty()
  hasNumber: boolean;

  @ApiProperty({ type: [Contact] })
  items: Contact[];
}

export class PositionBody {
  @ApiProperty()
  @IsLatitude()
  latitude: number;

  @ApiProperty()
  @IsLongitude()
  longitude: number;

  /**
   * Stay visible until told otherwise. Sent only by an application that says so
   * to the person; without it, the older ones keep their half hour.
   */
  @ApiProperty({ required: false })
  @IsOptional()
  @IsBoolean()
  stay?: boolean;
}

export class NearbyPerson {
  @ApiProperty()
  username: string;

  @ApiProperty()
  displayName: string;

  /** Less than this many kilometres away; never more precise. */
  @ApiProperty({ enum: [1, 5] })
  km: number;

  /** `none`, `sent`, `received` or `accepted`. */
  @ApiProperty()
  link: string;
}

export class NearbyList {
  @ApiProperty({ type: [NearbyPerson] })
  items: NearbyPerson[];
}
