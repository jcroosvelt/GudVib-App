import { ApiProperty } from '@nestjs/swagger';
import { IsString, MaxLength } from 'class-validator';

export class ReleaseBody {
  /** What is new, shown in the team's message. */
  @ApiProperty()
  @IsString()
  @MaxLength(500)
  notes: string;
}

export class Release {
  @ApiProperty() version: string;
  @ApiProperty() build: number;
  @ApiProperty() size: number;
  @ApiProperty() sha256: string;
  @ApiProperty() notes: string;
  /** The team's message that carries the button. */
  @ApiProperty({ type: String, nullable: true }) postId: string | null;
  @ApiProperty() url: string;
}

export class LatestRelease {
  @ApiProperty({ type: Release, nullable: true }) release: Release | null;
}

export class AdminRelease {
  @ApiProperty() id: string;
  @ApiProperty() version: string;
  @ApiProperty() build: number;
  @ApiProperty() size: number;
  @ApiProperty() status: string;
  @ApiProperty() at: string;
}

export class AdminReleaseList {
  /** Where the operator adds the file before announcing it. */
  @ApiProperty() page: string;
  @ApiProperty({ type: [AdminRelease] }) items: AdminRelease[];
}
