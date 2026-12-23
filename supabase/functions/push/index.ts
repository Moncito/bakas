// The `push` Edge Function: sends one notification through Firebase Cloud
// Messaging. The database calls it with a fresh event's id (see the
// create_push migration). The id is random and works once, so it is all the
// caller needs to prove itself; deploy with `--no-verify-jwt`.
//
// Secret: FIREBASE_SERVICE_ACCOUNT, the service account's JSON key.

import { handlePush } from './push.ts';

declare const Deno: {
  env: { get(name: string): string | undefined };
  serve(handler: (request: Request) => Promise<Response>): void;
};

Deno.serve((request) =>
  handlePush(request, {
    supabaseUrl: Deno.env.get('SUPABASE_URL') ?? '',
    serviceKey: Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? '',
    serviceAccount: Deno.env.get('FIREBASE_SERVICE_ACCOUNT'),
    fetch,
  })
);
