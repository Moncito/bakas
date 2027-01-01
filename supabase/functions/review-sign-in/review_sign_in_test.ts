// Run with: node --test supabase/functions/review-sign-in/review_sign_in_test.ts
import assert from 'node:assert/strict';
import { test } from 'node:test';

import {
  friendEmail,
  handleReviewSignIn,
  reviewEmail,
} from './review_sign_in.ts';

interface Call {
  path: string;
  body: string | Uint8Array;
}

/** Runs the function against a pretend Supabase. */
async function run(options: {
  body?: unknown;
  method?: string;
  reviewCode?: string;
  allowed?: boolean;
  exists?: boolean;
  createFails?: boolean;
  hasPhoto?: boolean;
} = {}) {
  const calls: Call[] = [];
  const method = options.method ?? 'POST';
  const response = await handleReviewSignIn(
    new Request('https://ref.supabase.co/functions/v1/review-sign-in', {
      method,
      body: method === 'POST'
        ? JSON.stringify(options.body ?? { code: '246810', today: '2027-01-03' })
        : undefined,
    }),
    {
      supabaseUrl: 'https://ref.supabase.co',
      serviceKey: 'service',
      reviewCode: 'reviewCode' in options ? options.reviewCode : '246810',
      now: () => new Date('2027-01-02T20:00:00Z'),
      fetch: ((url: string, init: RequestInit) => {
        const path = new URL(url).pathname;
        calls.push({ path, body: init.body as string | Uint8Array });
        return Promise.resolve(answer(path));
      }) as typeof fetch,
    },
  );

  function answer(path: string): Response {
    if (path.endsWith('start_review_attempt')) {
      return Response.json(options.allowed ?? true);
    }
    if (path.endsWith('admin/users')) {
      if (options.createFails) return Response.json({}, { status: 500 });
      return options.exists
        ? Response.json({ error_code: 'email_exists' }, { status: 422 })
        : Response.json({ id: 'new' });
    }
    if (path.endsWith('prepare_review_account')) {
      return Response.json({
        photo_path: 'friend/sample.jpg',
        has_photo: options.hasPhoto ?? false,
      });
    }
    if (path.endsWith('generate_link')) {
      return Response.json({ hashed_token: 'hash' });
    }
    return Response.json({});
  }
  return { response, calls, paths: calls.map((c) => c.path) };
}

test('the right code opens the review account, with sample data', async () => {
  const { response, calls, paths } = await run();

  assert.equal(response.status, 200);
  assert.deepEqual(await response.json(), { token_hash: 'hash' });
  assert.deepEqual(paths, [
    '/rest/v1/rpc/start_review_attempt',
    '/auth/v1/admin/users',
    '/auth/v1/admin/users',
    '/rest/v1/rpc/prepare_review_account',
    '/storage/v1/object/shared-photos/friend/sample.jpg',
    '/auth/v1/admin/generate_link',
  ]);
  assert.deepEqual(JSON.parse(calls[3].body as string), {
    review_email: reviewEmail,
    friend_email: friendEmail,
    today: '2027-01-03',
  });
  const photo = calls[4].body as Uint8Array;
  assert.deepEqual([...photo.slice(0, 3)], [0xff, 0xd8, 0xff]);
  assert.equal(JSON.parse(calls[5].body as string).email, reviewEmail);
});

test('accounts and a photo that are already there are kept', async () => {
  const { response, paths } = await run({ exists: true, hasPhoto: true });

  assert.equal(response.status, 200);
  assert.ok(!paths.some((p) => p.startsWith('/storage')));
});

test('a wrong code only counts as a try', async () => {
  const { response, paths } = await run({ body: { code: '246811' } });

  assert.equal(response.status, 401);
  assert.deepEqual(paths, ['/rest/v1/rpc/start_review_attempt']);
});

test('after too many tries even the right code waits', async () => {
  const { response, paths } = await run({ allowed: false });

  assert.equal(response.status, 429);
  assert.equal(paths.length, 1);
});

test('without a proper code set, the way in is closed', async () => {
  for (const reviewCode of [undefined, '', 'abc', '12345']) {
    const { response, paths } = await run({ reviewCode });
    assert.equal(response.status, 401);
    assert.equal(paths.length, 0);
  }
});

test('refuses anything that is not a six-digit code', async () => {
  assert.equal((await run({ method: 'GET' })).response.status, 405);
  for (const body of [{}, { code: 246810 }, { code: '12' }, []]) {
    const { response, paths } = await run({ body });
    assert.equal(response.status, 400);
    assert.equal(paths.length, 0);
  }
});

test('a day that cannot be right falls back to the server\'s', async () => {
  for (const today of [undefined, '2031-05-05', 'x', 5]) {
    const { calls } = await run({ body: { code: '246810', today } });
    assert.equal(JSON.parse(calls[3].body as string).today, '2027-01-02');
  }
});

test('signs nobody in when an account cannot be made', async () => {
  await assert.rejects(run({ createFails: true }), /Create user: 500/);
});
