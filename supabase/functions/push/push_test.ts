// Run with: node --test supabase/functions/push/push_test.ts
import assert from 'node:assert/strict';
import { generateKeyPairSync, verify } from 'node:crypto';
import { test } from 'node:test';

import { bodyFor, messageFor, type PushEvent } from './messages.ts';
import { handlePush } from './push.ts';

const id = '3f0c6f5e-2f7b-4c55-9d8e-0a4a2f6f1b11';
const keys = generateKeyPairSync('rsa', { modulusLength: 2048 });
const serviceAccount = JSON.stringify({
  project_id: 'test-project',
  client_email: 'push@test-project.example',
  private_key: keys.privateKey.export({ type: 'pkcs8', format: 'pem' }),
});

const groove: PushEvent = {
  kind: 'groove',
  name: 'Ana',
  username: 'ana',
  post: 'p1',
  date: '2026-12-22',
  others: 0,
  devices: [
    { fid: 'phone/1', language: 'en', silent: false },
    { fid: 'phone/2', language: 'fil', silent: true },
  ],
};
const follow: PushEvent = { ...groove, kind: 'follow', post: null, date: null };

interface Call {
  url: string;
  method: string;
  body: string;
}

/** Runs the function against a pretend Supabase, Google and Firebase. */
async function run(options: {
  event?: PushEvent | null;
  body?: unknown;
  account?: string | undefined;
  gone?: string;
  broken?: string;
}) {
  const calls: Call[] = [];
  const fetcher = (async (input: string, init: RequestInit) => {
    const body = String(init.body ?? '');
    calls.push({ url: input, method: init.method!, body });
    if (input.endsWith('claim_push_event')) {
      return Response.json(options.event === undefined ? groove : options.event);
    }
    if (input.includes('oauth2')) return Response.json({ access_token: 'at' });
    if (options.broken && body.includes(options.broken)) {
      return new Response('oops', { status: 500 });
    }
    if (options.gone && body.includes(options.gone)) {
      return Response.json(
        { error: { details: [{ errorCode: 'UNREGISTERED' }] } },
        { status: 404 },
      );
    }
    return Response.json({});
  }) as typeof fetch;
  const response = await handlePush(
    new Request('https://x.example', {
      method: 'POST',
      body: JSON.stringify(options.body ?? { event: id }),
    }),
    {
      supabaseUrl: 'https://db.example',
      serviceKey: 'service',
      serviceAccount: 'account' in options ? options.account : serviceAccount,
      fetch: fetcher,
    },
  );
  return { status: response.status, calls };
}

const sent = (calls: Call[]) =>
  calls.filter((c) => c.url.endsWith('messages:send'))
    .map((c) => JSON.parse(c.body).message);

test('says who did what, in the language of the phone', () => {
  assert.equal(bodyFor(groove, 'en'), 'Ana grooved your photo');
  assert.equal(
    bodyFor({ ...groove, others: 1 }, 'en'),
    'Ana and 1 other grooved your photo',
  );
  assert.equal(
    bodyFor({ ...groove, others: 4 }, 'en'),
    'Ana and 4 others grooved your photo',
  );
  assert.equal(bodyFor(follow, 'en'), 'Ana started following you');
  assert.equal(bodyFor(groove, 'fil'), 'Na-groove ni Ana ang photo mo');
  assert.equal(
    bodyFor({ ...groove, others: 2 }, 'fil'),
    'Na-groove ni Ana at 2 pa ang photo mo',
  );
  assert.equal(bodyFor(follow, 'fil'), 'Fina-follow ka na ni Ana');
});

test('is silent at night, and one per post', () => {
  const [day, night] = groove.devices.map((d) => messageFor(groove, d));
  assert.equal(day.android.notification.channel_id, 'friends');
  assert.deepEqual(day.apns.payload.aps, { sound: 'default' });
  assert.equal(night.android.notification.channel_id, 'friends_quiet');
  assert.deepEqual(night.apns.payload.aps, {});
  assert.equal(day.android.notification.tag, 'groove-p1');
  assert.deepEqual(day.data, { kind: 'groove', date: '2026-12-22' });
  assert.deepEqual(messageFor(follow, groove.devices[0]).data, {
    kind: 'follow',
    username: 'ana',
  });
});

test('sends to every phone', async () => {
  const { status, calls } = await run({});
  assert.equal(status, 204);
  assert.deepEqual(sent(calls).map((m) => m.fid), ['phone/1', 'phone/2']);
  assert.ok(calls.at(-1)!.url.includes('/projects/test-project/'));
});

test('signs in to Google with the service account', async () => {
  const { calls } = await run({});
  const form = new URLSearchParams(
    calls.find((c) => c.url.includes('oauth2'))!.body,
  );
  const [header, claims, signature] = form.get('assertion')!.split('.');
  assert.ok(verify(
    'RSA-SHA256',
    Buffer.from(`${header}.${claims}`),
    keys.publicKey,
    Buffer.from(signature, 'base64url'),
  ));
  const { iss } = JSON.parse(Buffer.from(claims, 'base64url').toString());
  assert.equal(iss, 'push@test-project.example');
});

test('sends nothing for an event that is gone or has no phones', async () => {
  for (const event of [null, { ...groove, devices: [] }]) {
    const { status, calls } = await run({ event });
    assert.equal(status, 204);
    assert.equal(calls.length, 1);
  }
});

test('refuses anything but an event id, before asking the database', async () => {
  for (const body of [{}, { event: 'x' }, { event: 7 }, 'hi']) {
    const { status, calls } = await run({ body });
    assert.equal(status, 400);
    assert.equal(calls.length, 0);
  }
});

test('leaves the event unclaimed while Firebase is not set up', async () => {
  const { status, calls } = await run({ account: undefined });
  assert.equal(status, 503);
  assert.equal(calls.length, 0);
});

test('forgets a phone Bakas was removed from', async () => {
  const { status, calls } = await run({ gone: 'phone/1' });
  assert.equal(status, 204);
  const deletes = calls.filter((c) => c.method === 'DELETE');
  assert.deepEqual(deletes.map((c) => c.url), [
    'https://db.example/rest/v1/push_devices?fid=eq.phone%2F1',
  ]);
});

test('one phone failing does not stop the others or drop it', async () => {
  const { status, calls } = await run({ broken: 'phone/1' });
  assert.equal(status, 204);
  assert.equal(sent(calls).length, 2);
  assert.equal(calls.filter((c) => c.method === 'DELETE').length, 0);
});
