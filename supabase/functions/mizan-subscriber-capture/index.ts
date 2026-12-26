import { createSubscriberCaptureHandler } from './handler.ts';

Deno.serve(createSubscriberCaptureHandler({
  url: Deno.env.get('SUPABASE_URL') ?? '',
  publicKey: Deno.env.get('SUPABASE_ANON_KEY') ?? '',
  attestationKey: Deno.env.get('MIZAN_METER_IDENTITY_HMAC') ?? '',
  keyId: Deno.env.get('MIZAN_METER_IDENTITY_KEY_ID') ?? '',
  identityUrl: Deno.env.get('MIZAN_IDENTITY_WORKER_URL') ?? '',
  identityToken: Deno.env.get('MIZAN_IDENTITY_WORKER_TOKEN') ?? '',
}));
