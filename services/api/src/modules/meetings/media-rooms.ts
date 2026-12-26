import { RoomServiceClient } from 'livekit-server-sdk';
import type { Env } from '../../config/env.js';

export const MEDIA_ROOMS = Symbol('MEDIA_ROOMS');

/** The two things the host may ask of the media server. */
export interface MediaRooms {
  close(room: string): Promise<void>;
  remove(room: string, identity: string): Promise<void>;
}

/** A room or a person that already left is not an error. */
const gone = (error: unknown) => {
  if ((error as { status?: number }).status !== 404) throw error;
};

export function liveKitRooms(env: Env): MediaRooms {
  const client = () =>
    new RoomServiceClient(
      env.LIVEKIT_URL!.replace(/^ws/, 'http'),
      env.LIVEKIT_API_KEY,
      env.LIVEKIT_API_SECRET,
    );
  return {
    close: (room) => client().deleteRoom(room).catch(gone),
    remove: (room, identity) => client().removeParticipant(room, identity).catch(gone),
  };
}
