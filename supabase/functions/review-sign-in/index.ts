// The `review-sign-in` Edge Function: signs app store reviewers in to the
// one review account with a fixed code, because they can't receive emailed
// ones (see the store_review_sign_in migration and docs/BETA.md). Nobody is
// signed in yet when it is called; deploy with `--no-verify-jwt`.
//
// Secret: REVIEW_CODE, six digits. Without it this way in is closed.

import { handleReviewSignIn } from './review_sign_in.ts';

declare const Deno: {
  env: { get(name: string): string | undefined };
  serve(handler: (request: Request) => Promise<Response>): void;
};

Deno.serve((request) =>
  handleReviewSignIn(request, {
    supabaseUrl: Deno.env.get('SUPABASE_URL') ?? '',
    serviceKey: Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? '',
    reviewCode: Deno.env.get('REVIEW_CODE'),
    now: () => new Date(),
    fetch,
  })
);
