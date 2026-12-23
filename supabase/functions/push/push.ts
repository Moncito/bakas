import { type Device, messageFor, type PushEvent } from './messages.ts';

export interface PushSetup {
  supabaseUrl: string;
  serviceKey: string;
  /** The Firebase service account's JSON key, if it's set. */
  serviceAccount: string | undefined;
  fetch: typeof fetch;
}

interface ServiceAccount {
  project_id: string;
  client_email: string;
  private_key: string;
}

const uuid = /^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i;

/** Sends the event named in the request to every phone of its recipient. */
export async function handlePush(
  request: Request,
  setup: PushSetup,
): Promise<Response> {
  if (request.method !== 'POST') return reply(405);
  const body = await request.json().catch(() => null);
  const id = body?.event;
  if (typeof id !== 'string' || !uuid.test(id)) return reply(400);
  if (!setup.serviceAccount) {
    console.error('FIREBASE_SERVICE_ACCOUNT is not set');
    return reply(503);
  }
  const account: ServiceAccount = JSON.parse(setup.serviceAccount);

  const event = await claim(id, setup);
  // The same answer whether it was unknown, sent before or has no phones.
  if (!event || event.devices.length === 0) return reply(204);

  const accessToken = await googleToken(account, setup.fetch);
  await Promise.all(event.devices.map(async (device) => {
    try {
      await send(event, device, account.project_id, accessToken, setup);
    } catch (error) {
      // One phone's trouble doesn't keep it from the others.
      console.error('Send failed:', error);
    }
  }));
  return reply(204);
}

const reply = (status: number) => new Response(null, { status });

const serviceHeaders = (setup: PushSetup) => ({
  apikey: setup.serviceKey,
  Authorization: `Bearer ${setup.serviceKey}`,
  'Content-Type': 'application/json',
});

async function claim(id: string, setup: PushSetup): Promise<PushEvent | null> {
  const response = await setup.fetch(
    `${setup.supabaseUrl}/rest/v1/rpc/claim_push_event`,
    {
      method: 'POST',
      headers: serviceHeaders(setup),
      body: JSON.stringify({ event: id }),
    },
  );
  if (!response.ok) throw new Error(`Claim failed: ${response.status}`);
  return await response.json();
}

async function send(
  event: PushEvent,
  device: Device,
  projectId: string,
  accessToken: string,
  setup: PushSetup,
): Promise<void> {
  const response = await setup.fetch(
    `https://fcm.googleapis.com/v1/projects/${projectId}/messages:send`,
    {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${accessToken}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({ message: messageFor(event, device) }),
    },
  );
  if (response.ok) return;
  const error = await response.json().catch(() => null);
  const code = error?.error?.details
    ?.find((d: { errorCode?: string }) => d.errorCode)?.errorCode;
  if (code !== 'UNREGISTERED') {
    throw new Error(`Firebase said ${response.status} ${code ?? ''}`);
  }
  // Bakas was removed from that phone, or signed out there.
  await setup.fetch(
    `${setup.supabaseUrl}/rest/v1/push_devices?fid=eq.` +
      encodeURIComponent(device.fid),
    { method: 'DELETE', headers: serviceHeaders(setup) },
  );
}

/** Trades the service account's key for a short-lived access token. */
async function googleToken(
  account: ServiceAccount,
  fetcher: typeof fetch,
): Promise<string> {
  const audience = 'https://oauth2.googleapis.com/token';
  const now = Math.floor(Date.now() / 1000);
  const unsigned = [
    { alg: 'RS256', typ: 'JWT' },
    {
      iss: account.client_email,
      scope: 'https://www.googleapis.com/auth/firebase.messaging',
      aud: audience,
      iat: now,
      exp: now + 600,
    },
  ].map((part) => base64Url(new TextEncoder().encode(JSON.stringify(part))))
    .join('.');

  const pem = account.private_key.replace(/-----[^-]+-----|\s/g, '');
  const key = await crypto.subtle.importKey(
    'pkcs8',
    Uint8Array.from(atob(pem), (c) => c.charCodeAt(0)),
    { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' },
    false,
    ['sign'],
  );
  const signature = await crypto.subtle.sign(
    'RSASSA-PKCS1-v1_5',
    key,
    new TextEncoder().encode(unsigned),
  );

  const response = await fetcher(audience, {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams({
      grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer',
      assertion: `${unsigned}.${base64Url(new Uint8Array(signature))}`,
    }),
  });
  if (!response.ok) throw new Error(`Google sign-in: ${response.status}`);
  return (await response.json()).access_token;
}

const base64Url = (bytes: Uint8Array) =>
  btoa(String.fromCharCode(...bytes))
    .replaceAll('+', '-').replaceAll('/', '_').replace(/=+$/, '');
