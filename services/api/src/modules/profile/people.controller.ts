import {
  Body,
  Controller,
  Delete,
  Get,
  HttpCode,
  Inject,
  Param,
  Post,
  Put,
  UseGuards,
} from '@nestjs/common';
import {
  ApiBearerAuth,
  ApiCreatedResponse,
  ApiNoContentResponse,
  ApiOkResponse,
  ApiTags,
} from '@nestjs/swagger';
import { Throttle } from '../../common/rate-limit.js';
import { Auth, AuthGuard } from '../auth/auth.guard.js';
import type { AccessClaims } from '../auth/token.service.js';
import {
  Avatar,
  AvatarBody,
  AvatarVersion,
  ContactList,
  Details,
  ReportBody,
  SupportBody,
  UpdateDetailsBody,
} from './people.dto.js';
import { PeopleService } from './people.service.js';

/** Photos are fetched once per person, then kept by the app. */
const PHOTOS = { default: { limit: 120, ttl: 60_000 } };
const CHANGES = { default: { limit: 20, ttl: 60_000 } };
const MESSAGES = { default: { limit: 5, ttl: 3_600_000 } };

@ApiTags('profile')
@ApiBearerAuth()
@UseGuards(AuthGuard)
@Controller()
export class PeopleController {
  constructor(@Inject(PeopleService) private readonly people: PeopleService) {}

  @Get('me/details')
  @ApiOkResponse({ type: Details })
  details(@Auth() auth: AccessClaims): Promise<Details> {
    return this.people.details(auth.userId);
  }

  @Put('me/details')
  @Throttle(CHANGES)
  @ApiOkResponse({ type: Details })
  saveDetails(@Auth() auth: AccessClaims, @Body() body: UpdateDetailsBody): Promise<Details> {
    return this.people.saveDetails(auth.userId, body);
  }

  @Put('me/avatar')
  @Throttle(CHANGES)
  @ApiOkResponse({ type: AvatarVersion })
  saveAvatar(@Auth() auth: AccessClaims, @Body() body: AvatarBody): Promise<AvatarVersion> {
    return this.people.saveAvatar(auth.userId, body.image);
  }

  @Delete('me/avatar')
  @HttpCode(204)
  @ApiNoContentResponse()
  removeAvatar(@Auth() auth: AccessClaims): Promise<void> {
    return this.people.removeAvatar(auth.userId);
  }

  @Get('users/:username/avatar')
  @Throttle(PHOTOS)
  @ApiOkResponse({ type: Avatar })
  avatar(@Auth() auth: AccessClaims, @Param('username') username: string): Promise<Avatar> {
    return this.people.avatar(auth.userId, username.slice(0, 40));
  }

  @Get('me/contacts')
  @ApiOkResponse({ type: ContactList })
  async contacts(@Auth() auth: AccessClaims): Promise<ContactList> {
    return { items: await this.people.contacts(auth.userId) };
  }

  @Get('me/requests')
  @ApiOkResponse({ type: ContactList })
  async requests(@Auth() auth: AccessClaims): Promise<ContactList> {
    return { items: await this.people.requests(auth.userId) };
  }

  @Get('me/accepted')
  @ApiOkResponse({ type: ContactList })
  async accepted(@Auth() auth: AccessClaims): Promise<ContactList> {
    return { items: await this.people.accepted(auth.userId) };
  }

  @Put('me/contacts/:username')
  @HttpCode(204)
  @Throttle(CHANGES)
  @ApiNoContentResponse()
  addContact(@Auth() auth: AccessClaims, @Param('username') username: string): Promise<void> {
    return this.people.addContact(auth.userId, username.slice(0, 40));
  }

  @Delete('me/contacts/:username')
  @HttpCode(204)
  @ApiNoContentResponse()
  removeContact(@Auth() auth: AccessClaims, @Param('username') username: string): Promise<void> {
    return this.people.removeContact(auth.userId, username.slice(0, 40));
  }

  @Post('support')
  @HttpCode(201)
  @Throttle(MESSAGES)
  @ApiCreatedResponse()
  support(@Auth() auth: AccessClaims, @Body() body: SupportBody): Promise<void> {
    return this.people.support(auth.userId, body);
  }

  @Post('users/:username/report')
  @HttpCode(201)
  @Throttle(MESSAGES)
  @ApiCreatedResponse()
  report(
    @Auth() auth: AccessClaims,
    @Param('username') username: string,
    @Body() body: ReportBody,
  ): Promise<void> {
    return this.people.report(auth.userId, username.slice(0, 40), body);
  }
}
