// What notifications say, and how they are sent. These strings can't come
// from the app's ARB files: the phone shows them while Bakas is closed.

export type Language = 'en' | 'fil';

export interface Device {
  /** The Firebase Installation ID. */
  fid: string;
  language: Language;
  silent: boolean;
}

/** What `claim_push_event` returns. */
export interface PushEvent {
  kind: 'groove' | 'follow';
  name: string;
  username: string;
  post: string | null;
  date: string | null;
  others: number;
  devices: Device[];
}

export function bodyFor(event: PushEvent, language: Language): string {
  const { name, others } = event;
  if (language === 'fil') {
    if (event.kind === 'follow') return `Fina-follow ka na ni ${name}`;
    if (others === 0) return `Na-groove ni ${name} ang photo mo`;
    return `Na-groove ni ${name} at ${others} pa ang photo mo`;
  }
  if (event.kind === 'follow') return `${name} started following you`;
  if (others === 0) return `${name} grooved your photo`;
  return `${name} and ${others} ${others === 1 ? 'other' : 'others'} ` +
    'grooved your photo';
}

/** The Firebase message for one phone. */
export function messageFor(event: PushEvent, device: Device) {
  // One notification per post: a new groove replaces the last one.
  const tag = event.kind === 'groove'
    ? `groove-${event.post}`
    : `follow-${event.username}`;
  return {
    fid: device.fid,
    notification: { title: 'Bakas', body: bodyFor(event, device.language) },
    // Where a tap leads; read by the app's push_target.dart.
    data: event.kind === 'groove'
      ? { kind: 'groove', date: event.date ?? '' }
      : { kind: 'follow', username: event.username },
    android: {
      collapse_key: tag,
      notification: {
        tag,
        // Android takes sound and vibration from the channel. Both are made
        // by the app when "Friends' activity" is turned on.
        channel_id: device.silent ? 'friends_quiet' : 'friends',
      },
    },
    apns: {
      headers: { 'apns-collapse-id': tag },
      payload: { aps: device.silent ? {} : { sound: 'default' } },
    },
  };
}
