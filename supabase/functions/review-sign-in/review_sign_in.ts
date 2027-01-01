import { samplePhoto } from './sample_photo.ts';

/** The app knows this address too (`AuthRepository.reviewEmail`). `.example`
 * is reserved, so nobody can ever receive a code sent to it. */
export const reviewEmail = 'review@bakas.example';
export const friendEmail = 'sample@bakas.example';

export interface ReviewSetup {
  supabaseUrl: string;
  serviceKey: string;
  /** The code given to the stores, if it's set. */
  reviewCode: string | undefined;
  now: () => Date;
  fetch: typeof fetch;
}

/**
 * Trades `{code, today}` for `{token_hash}`, a one-time sign-in to the review
 * account. `today` is the phone's `yyyy-mm-dd`, for the sample check-ins.
 */
export async function handleReviewSignIn(
  request: Request,
  setup: ReviewSetup,
): Promise<Response> {
  if (request.method !== 'POST') return reply(405);
  if (!/^\d{6}$/.test(setup.reviewCode ?? '')) return reply(401);
  const body = await request.json().catch(() => null);
  const code = body?.code;
  if (typeof code !== 'string' || !/^\d{6}$/.test(code)) return reply(400);

  const allowed = await call(setup, '/rest/v1/rpc/start_review_attempt', {});
  if (allowed !== true) return reply(429);
  if (!sameCode(code, setup.reviewCode!)) return reply(401);

  await createUser(setup, reviewEmail);
  await createUser(setup, friendEmail);
  const sample = await call(setup, '/rest/v1/rpc/prepare_review_account', {
    review_email: reviewEmail,
    friend_email: friendEmail,
    today: localDay(body.today, setup.now()),
  });
  if (!sample.has_photo) await uploadPhoto(setup, sample.photo_path);

  const link = await call(setup, '/auth/v1/admin/generate_link', {
    type: 'magiclink',
    email: reviewEmail,
  });
  return reply(200, { token_hash: link.hashed_token });
}

const reply = (status: number, body?: unknown) =>
  body === undefined
    ? new Response(null, { status })
    : Response.json(body, { status });

const serviceHeaders = (setup: ReviewSetup) => ({
  apikey: setup.serviceKey,
  Authorization: `Bearer ${setup.serviceKey}`,
});

const post = (setup: ReviewSetup, path: string, body: unknown) =>
  setup.fetch(`${setup.supabaseUrl}${path}`, {
    method: 'POST',
    headers: { ...serviceHeaders(setup), 'Content-Type': 'application/json' },
    body: JSON.stringify(body),
  });

async function call(setup: ReviewSetup, path: string, body: unknown) {
  const response = await post(setup, path, body);
  if (!response.ok) throw new Error(`${path}: ${response.status}`);
  return await response.json();
}

/** Creates the account unless it's there. It has no password. */
async function createUser(setup: ReviewSetup, email: string): Promise<void> {
  const response = await post(setup, '/auth/v1/admin/users', {
    email,
    email_confirm: true,
  });
  if (response.ok) return;
  const error = await response.json().catch(() => null);
  if (error?.error_code !== 'email_exists') {
    throw new Error(`Create user: ${response.status}`);
  }
}

async function uploadPhoto(setup: ReviewSetup, path: string): Promise<void> {
  const response = await setup.fetch(
    `${setup.supabaseUrl}/storage/v1/object/shared-photos/${path}`,
    {
      method: 'POST',
      headers: {
        ...serviceHeaders(setup),
        'Content-Type': 'image/jpeg',
        'x-upsert': 'true',
      },
      body: Uint8Array.from(atob(samplePhoto), (c) => c.charCodeAt(0)),
    },
  );
  if (!response.ok) throw new Error(`Sample photo: ${response.status}`);
}

/** The phone's day if it can be one (within a day of UTC's), else UTC's. */
function localDay(claimed: unknown, now: Date): string {
  const day = (offset: number) =>
    new Date(now.getTime() + offset * 86_400_000).toISOString().slice(0, 10);
  const possible = [day(-1), day(0), day(1)];
  return possible.find((d) => d === claimed) ?? day(0);
}

/** Compares without stopping at the first wrong digit. */
function sameCode(a: string, b: string): boolean {
  let difference = a.length ^ b.length;
  for (let i = 0; i < a.length; i++) {
    difference |= a.charCodeAt(i) ^ b.charCodeAt(i);
  }
  return difference === 0;
}
