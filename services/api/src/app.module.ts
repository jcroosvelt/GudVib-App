import { Module } from '@nestjs/common';
import { APP_GUARD, Reflector } from '@nestjs/core';
import type pg from 'pg';
import {
  MemoryRateLimitStore,
  PgRateLimitStore,
  RateLimitGuard,
  RateLimitStore,
} from './common/rate-limit.js';
import { PG_POOL } from './database/pg-pool.token.js';
import { MaintenanceController } from './modules/maintenance/maintenance.controller.js';
import { MaintenanceService } from './modules/maintenance/maintenance.service.js';
import { ChannelsController } from './modules/channels/channels.controller.js';
import { ChannelsService } from './modules/channels/channels.service.js';
import { ConfigModule } from './config/config.module.js';
import { ENV, type Env } from './config/env.js';
import { ScheduledController } from './modules/scheduled/scheduled.controller.js';
import { ScheduledService } from './modules/scheduled/scheduled.service.js';
import { WalletsController } from './modules/wallets/wallets.controller.js';
import { WalletsService } from './modules/wallets/wallets.service.js';
import { CapsulesController } from './modules/capsules/capsules.controller.js';
import { CapsulesService } from './modules/capsules/capsules.service.js';
import { CallsController } from './modules/calls/calls.controller.js';
import { CallsService } from './modules/calls/calls.service.js';
import { LivesController } from './modules/lives/lives.controller.js';
import { LivesService } from './modules/lives/lives.service.js';
import { AccountDataController } from './modules/account-data/account-data.controller.js';
import { AccountDataService } from './modules/account-data/account-data.service.js';
import { DatabaseModule } from './database/database.module.js';
import { HealthController } from './modules/health/health.controller.js';
import { AccountController } from './modules/auth/account.controller.js';
import { AuthController } from './modules/auth/auth.controller.js';
import { AuthGuard } from './modules/auth/auth.guard.js';
import { AuthService } from './modules/auth/auth.service.js';
import { GOOGLE_VERIFIER, GoogleVerifier } from './modules/auth/google-verifier.js';
import { PinService } from './modules/auth/pin.service.js';
import { ProfileService } from './modules/auth/profile.service.js';
import { TokenService } from './modules/auth/token.service.js';
import { BackupController } from './modules/backup/backup.controller.js';
import { BackupService } from './modules/backup/backup.service.js';
import { DevicesController } from './modules/devices/devices.controller.js';
import { DevicesService } from './modules/devices/devices.service.js';
import { KeysController } from './modules/keys/keys.controller.js';
import { KeysService } from './modules/keys/keys.service.js';
import { ChatsController } from './modules/chats/chats.controller.js';
import { Arrivals } from './modules/chats/arrivals.js';
import { GroupsController, InvitationsController } from './modules/chats/groups.controller.js';
import { GroupsService } from './modules/chats/groups.service.js';
import { ChatsService } from './modules/chats/chats.service.js';
import { MediaContentController, MediaController } from './modules/media/media.controller.js';
import { MediaService } from './modules/media/media.service.js';
import { MEDIA_STORE, mediaStore } from './modules/media/media-store.js';
import { FcmGateway, PUSH_GATEWAY } from './modules/push/push-gateway.js';
import { PushController } from './modules/push/push.controller.js';
import { PushService } from './modules/push/push.service.js';
import { liveKitRooms, MEDIA_ROOMS } from './modules/meetings/media-rooms.js';
import { MeetingsController } from './modules/meetings/meetings.controller.js';
import { MeetingsService } from './modules/meetings/meetings.service.js';
import { MetaController } from './modules/meta/meta.controller.js';
import { DirectoryService } from './modules/profile/directory.service.js';
import { PresenceService } from './modules/profile/presence.service.js';
import { PrivacyService } from './modules/profile/privacy.service.js';
import { PeopleController } from './modules/profile/people.controller.js';
import { FindersController } from './modules/profile/finders.controller.js';
import { FindersService } from './modules/profile/finders.service.js';
import { PeopleService } from './modules/profile/people.service.js';
import { ProfileController } from './modules/profile/profile.controller.js';
import { PAYMENT_GATEWAY, paymentGateway } from './modules/premium/payment-gateway.js';
import { PremiumController } from './modules/premium/premium.controller.js';
import { PremiumService } from './modules/premium/premium.service.js';
import { AdminController, AnnouncementsController } from './modules/admin/admin.controller.js';
import { AdminGuard, AdminService } from './modules/admin/admin.guard.js';
import { AdminToolsService } from './modules/admin/admin.service.js';
import {
  AdminReleasesController,
  DownloadController,
  ReleasesController,
} from './modules/releases/releases.controller.js';
import { ReleasesService } from './modules/releases/releases.service.js';

@Module({
  imports: [ConfigModule, DatabaseModule],
  controllers: [
    HealthController,
    MetaController,
    AuthController,
    AccountController,
    AccountDataController,
    ProfileController,
    PeopleController,
    FindersController,
    DevicesController,
    BackupController,
    KeysController,
    ChatsController,
    GroupsController,
    ChannelsController,
    InvitationsController,
    MeetingsController,
    CapsulesController,
    ScheduledController,
    WalletsController,
    CallsController,
    LivesController,
    MediaContentController,
    MediaController,
    MaintenanceController,
    PushController,
    PremiumController,
    AnnouncementsController,
    AdminController,
    ReleasesController,
    DownloadController,
    AdminReleasesController,
  ],
  providers: [
    AdminService,
    AdminGuard,
    AdminToolsService,
    ReleasesService,
    AccountDataService,
    {
      provide: PUSH_GATEWAY,
      inject: [ENV],
      useFactory: (env: Env) => (env.FIREBASE ? new FcmGateway(env.FIREBASE) : null),
    },
    PushService,
    // Counted in memory for one server, in the database for several. See ADR 0004.
    {
      provide: RateLimitStore,
      inject: [ENV, PG_POOL],
      useFactory: (env: Env, pool: pg.Pool) =>
        env.SHARED_STATE
          ? new PgRateLimitStore(pool, env.AUTH_TOKEN_SECRET ?? env.DATABASE_URL)
          : new MemoryRateLimitStore(),
    },
    {
      provide: APP_GUARD,
      inject: [Reflector, RateLimitStore, ENV, TokenService],
      useFactory: (reflector: Reflector, store: RateLimitStore, env: Env, tokens: TokenService) =>
        new RateLimitGuard(
          reflector,
          store,
          { limit: env.RATE_LIMIT_PER_MINUTE, ttl: 60_000 },
          (authorization) => tokens.accountOf(authorization),
        ),
    },
    {
      provide: GOOGLE_VERIFIER,
      inject: [ENV],
      useFactory: (env: Env) => new GoogleVerifier(env.GOOGLE_CLIENT_IDS),
    },
    TokenService,
    AuthService,
    ProfileService,
    PinService,
    PrivacyService,
    PresenceService,
    DirectoryService,
    PeopleService,
    FindersService,
    DevicesService,
    BackupService,
    KeysService,
    ChatsService,
    Arrivals,
    GroupsService,
    ChannelsService,
    { provide: MEDIA_ROOMS, inject: [ENV], useFactory: liveKitRooms },
    MeetingsService,
    CapsulesService,
    ScheduledService,
    WalletsService,
    CallsService,
    LivesService,
    { provide: PAYMENT_GATEWAY, inject: [ENV], useFactory: paymentGateway },
    PremiumService,
    { provide: MEDIA_STORE, inject: [ENV], useFactory: mediaStore },
    MediaService,
    MaintenanceService,
    AuthGuard,
  ],
})
export class AppModule {}
