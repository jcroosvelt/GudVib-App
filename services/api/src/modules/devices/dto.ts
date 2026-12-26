import { ApiProperty } from '@nestjs/swagger';

export class Device {
  @ApiProperty()
  id: string;

  @ApiProperty({ enum: ['android', 'ios', 'web'] })
  platform: string;

  /** The device making this request. */
  @ApiProperty()
  current: boolean;

  @ApiProperty()
  addedOn: string;

  /** A day, not a time: no more than needed to recognise the device. */
  @ApiProperty({ type: String, nullable: true })
  lastActiveOn: string | null;
}

export class DeviceList {
  @ApiProperty({ type: [Device] })
  items: Device[];
}

export class SecurityEvent {
  @ApiProperty()
  code: string;

  @ApiProperty()
  at: string;
}

export class SecurityEventList {
  @ApiProperty({ type: [SecurityEvent] })
  items: SecurityEvent[];
}
