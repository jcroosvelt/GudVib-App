import {
  Body,
  Controller,
  Delete,
  ForbiddenException,
  Get,
  HttpCode,
  Inject,
  NotFoundException,
  Param,
  ParseIntPipe,
  ParseUUIDPipe,
  Post,
  Put,
  Query,
  Req,
  Res,
  UseGuards,
} from '@nestjs/common';
import {
  ApiBearerAuth,
  ApiCreatedResponse,
  ApiExcludeController,
  ApiNoContentResponse,
  ApiOkResponse,
  ApiTags,
} from '@nestjs/swagger';
import { Throttle } from '../../common/rate-limit.js';
import type { Request, Response } from 'express';
import { Auth, AuthGuard } from '../auth/auth.guard.js';
import type { AccessClaims } from '../auth/token.service.js';
import { CompleteUploadBody, CreateUploadBody, Download, PartLink, Parts, Upload } from './dto.js';
import { LocalStore, MEDIA_STORE, type MediaStore } from './media-store.js';
import { MediaService } from './media.service.js';

@ApiTags('media')
@ApiBearerAuth()
@UseGuards(AuthGuard)
@Controller('media')
export class MediaController {
  constructor(@Inject(MediaService) private readonly media: MediaService) {}

  @Post()
  @Throttle({ default: { limit: 30, ttl: 60_000 } })
  @ApiCreatedResponse({ type: Upload })
  create(@Auth() auth: AccessClaims, @Body() body: CreateUploadBody): Promise<Upload> {
    return this.media.create(auth.userId, body);
  }

  @Get(':id/parts')
  @Throttle({ default: { limit: 120, ttl: 60_000 } })
  @ApiOkResponse({ type: Parts })
  parts(@Auth() auth: AccessClaims, @Param('id', ParseUUIDPipe) id: string): Promise<Parts> {
    return this.media.parts(auth.userId, id);
  }

  @Post(':id/parts/:number')
  @HttpCode(200)
  @Throttle({ default: { limit: 600, ttl: 60_000 } })
  @ApiOkResponse({ type: PartLink })
  part(
    @Auth() auth: AccessClaims,
    @Param('id', ParseUUIDPipe) id: string,
    @Param('number', ParseIntPipe) number: number,
  ): Promise<PartLink> {
    return this.media.part(auth.userId, id, number);
  }

  @Post(':id/complete')
  @HttpCode(204)
  @ApiNoContentResponse()
  complete(
    @Auth() auth: AccessClaims,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() body: CompleteUploadBody,
  ): Promise<void> {
    return this.media.complete(auth.userId, auth.deviceId, id, body);
  }

  @Post(':id/received')
  @HttpCode(204)
  @ApiNoContentResponse()
  received(@Auth() auth: AccessClaims, @Param('id', ParseUUIDPipe) id: string): Promise<void> {
    return this.media.received(auth.deviceId, id);
  }

  @Get(':id')
  // Scrolling through an album asks for every picture.
  @Throttle({ default: { limit: 600, ttl: 60_000 } })
  @ApiOkResponse({ type: Download })
  download(@Auth() auth: AccessClaims, @Param('id', ParseUUIDPipe) id: string): Promise<Download> {
    return this.media.download(auth.userId, id);
  }

  @Delete(':id')
  @HttpCode(204)
  @ApiNoContentResponse()
  remove(@Auth() auth: AccessClaims, @Param('id', ParseUUIDPipe) id: string): Promise<void> {
    return this.media.remove(auth.userId, id);
  }
}

/**
 * The links of the local storage. Like those of R2 they carry their own proof,
 * so no session is asked. With R2 these routes answer 404.
 */
@ApiExcludeController()
@Controller('media/content')
export class MediaContentController {
  constructor(@Inject(MEDIA_STORE) private readonly store: MediaStore | null) {}

  private local(method: string, key: string, query: Record<string, string>): LocalStore {
    if (!(this.store instanceof LocalStore)) throw new NotFoundException();
    const { size, until, sig, part } = query;
    const signed = part ? `${key}.${part}` : key;
    if (!this.store.allows(method, signed, Number(size), Number(until), String(sig))) {
      throw new ForbiddenException();
    }
    return this.store;
  }

  @Put(':key')
  @HttpCode(200)
  async put(
    @Param('key', ParseUUIDPipe) key: string,
    @Query() query: Record<string, string>,
    @Req() request: Request,
  ): Promise<void> {
    const store = this.local('PUT', key, query);
    const target = query.part ? `${key}.${query.part}` : key;
    if (!(await store.write(target, request, Number(query.size)))) throw new ForbiddenException();
  }

  @Get(':key')
  async get(
    @Param('key', ParseUUIDPipe) key: string,
    @Query() query: Record<string, string>,
    @Res() response: Response,
  ): Promise<void> {
    const store = this.local('GET', key, query);
    const size = await store.size(key);
    if (size === null) throw new NotFoundException();
    response.set({ 'content-type': 'application/octet-stream', 'content-length': String(size) });
    store.read(key).pipe(response);
  }
}
