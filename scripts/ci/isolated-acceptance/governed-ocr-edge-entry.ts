// Test-only entrypoint. Kept outside supabase/functions and never deployed.
import { createSubscriberCaptureHandler } from './handler.ts';

const worker = Deno.env.get('MIZAN_IDENTITY_WORKER_URL') ?? '';
const isolated = /^https:\/\/(?:10\.|172\.(?:1[6-9]|2[0-9]|3[01])\.|192\.168\.)[0-9.]+:57892\/v1\/meter-serial$/;
const ca = atob(Deno.env.get('MIZAN_TEST_OCR_CA_B64') ?? '');
if (!isolated.test(worker) ||
    !ca.startsWith('-----BEGIN CERTIFICATE-----')) throw new Error('CI worker trust missing');
const client = Deno.createHttpClient({ caCerts: [ca] });
const requestUpstream = ((input: RequestInfo | URL, init?: RequestInit) => {
  const url = input instanceof Request ? input.url : String(input);
  return url === worker ? fetch(input, {...init, client}) : fetch(input, init);
}) as typeof fetch;

Deno.serve(createSubscriberCaptureHandler({
  url: Deno.env.get('SUPABASE_URL') ?? '',
  publicKey: Deno.env.get('SUPABASE_ANON_KEY') ?? '',
  attestationKey: Deno.env.get('MIZAN_METER_IDENTITY_HMAC') ?? '',
  keyId: Deno.env.get('MIZAN_METER_IDENTITY_KEY_ID') ?? '',
  identityUrl: worker,
  identityToken: Deno.env.get('MIZAN_IDENTITY_WORKER_TOKEN') ?? '',
}, requestUpstream));
