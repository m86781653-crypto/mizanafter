const uuid = /^[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}$/;
const digest = /^[0-9a-f]{64}$/;
const sizeLimit = 10 * 1024 * 1024;
const headers = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, apikey, content-type, x-client-info',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
  'Cache-Control': 'no-store',
};

type Configuration = {
  url: string;
  publicKey: string;
  attestationKey: string;
  keyId: string;
  identityUrl: string;
  identityToken: string;
};
const hex = (bytes: ArrayBuffer) => Array.from(new Uint8Array(bytes), value => value.toString(16).padStart(2, '0')).join('');

async function readBounded(stream: ReadableStream<Uint8Array> | null, limit: number) {
  if (!stream) throw new Error('EMPTY_BODY');
  const reader = stream.getReader();
  const chunks: Uint8Array[] = [];
  let length = 0;
  try {
    for (;;) {
      const { done, value } = await reader.read();
      if (done) break;
      length += value.length;
      if (length > limit) {
        await reader.cancel();
        throw new Error('BODY_TOO_LARGE');
      }
      chunks.push(value);
    }
  } finally {
    reader.releaseLock();
  }
  if (!length) throw new Error('EMPTY_BODY');
  const result = new Uint8Array(length);
  let offset = 0;
  for (const chunk of chunks) {
    result.set(chunk, offset);
    offset += chunk.length;
  }
  return result;
}

function matchesImage(bytes: Uint8Array, extension: string) {
  const text = (start: number, end: number) => String.fromCharCode(...bytes.subarray(start, end));
  if (extension === 'jpg') return bytes[0] === 255 && bytes[1] === 216 && bytes[2] === 255;
  if (extension === 'png') return [137, 80, 78, 71, 13, 10, 26, 10].every((value, index) => bytes[index] === value);
  return text(0, 4) === 'RIFF' && text(8, 12) === 'WEBP';
}

export function createSubscriberCaptureHandler(configuration: Configuration, requestUpstream = fetch) {
  return async (request: Request): Promise<Response> => {
    const reply = (body: unknown, status = 200) => Response.json(body, { headers, status });
    if (request.method === 'OPTIONS') return new Response(null, { status: 204, headers });
    if (request.method !== 'POST') return reply({ error: 'METHOD_NOT_ALLOWED' }, 405);
    const authorization = request.headers.get('authorization');
    if (!authorization?.startsWith('Bearer ')) return reply({ error: 'AUTH_REQUIRED' }, 401);
    if (!configuration.url || !configuration.publicKey || !digest.test(configuration.attestationKey)
      || !/^[a-z0-9_]{1,24}$/.test(configuration.keyId)
      || !digest.test(configuration.identityToken)) {
      return reply({ error: 'SUBSCRIBER_VERIFIER_UNAVAILABLE' }, 503);
    }
    let identityUrl: URL;
    try {
      identityUrl = new URL(configuration.identityUrl);
      if (identityUrl.protocol !== 'https:' || identityUrl.username || identityUrl.password ||
        identityUrl.search || identityUrl.hash || identityUrl.pathname !== '/v1/meter-serial') {
        return reply({ error: 'SUBSCRIBER_VERIFIER_UNAVAILABLE' }, 503);
      }
    } catch {
      return reply({ error: 'SUBSCRIBER_VERIFIER_UNAVAILABLE' }, 503);
    }
    const upstreamHeaders = { authorization, apikey: configuration.publicKey, 'content-type': 'application/json' };
    const upstream = (path: string, body?: object) => requestUpstream(new URL(path, configuration.url), {
      method: body ? 'POST' : 'GET',
      headers: upstreamHeaders,
      ...(body ? { body: JSON.stringify(body) } : {}),
      redirect: 'error',
      signal: AbortSignal.timeout(20_000),
    });

    try {
      const user = await upstream('/auth/v1/user');
      if (user.status === 401 || user.status === 403) return reply({ error: 'AUTH_REQUIRED' }, 401);
      if (!user.ok) return reply({ error: 'SUBSCRIBER_VERIFIER_UNAVAILABLE' }, 503);
      const actor: unknown = (await user.json()).id;
      if (typeof actor !== 'string' || !uuid.test(actor)) return reply({ error: 'AUTH_REQUIRED' }, 401);

      const payload = await readBounded(request.body, 16 * 1024)
        .then(bytes => JSON.parse(new TextDecoder().decode(bytes))).catch(() => null);
      const kind = payload?.kind ?? 'subscriber';
      if (kind !== 'subscriber' && kind !== 'production' && kind !== 'interruption') {
        return reply({ error: 'INVALID_CAPTURE_KIND' }, 400);
      }
      let capture: Record<string, unknown>;
      let captureId: string;
      let path: string;
      let extension: string;
      let objectId: unknown;
      if (kind === 'interruption') {
        const intentId = payload?.intent_id;
        if (typeof intentId !== 'string' || !uuid.test(intentId)) return reply({ error: 'INVALID_EVIDENCE_INTENT' }, 400);
        const identity = await upstream('/rest/v1/rpc/mizan_interruption_identity_object', { p_intent_id: intentId });
        if (!identity.ok) return reply({ error: 'SUBSCRIBER_VERIFIER_UNAVAILABLE' }, 503);
        const object = await identity.json();
        const parts = typeof object?.path === 'string' ? object.path.split('/') : [];
        if (parts.length !== 8 || ![parts[0], parts[2], parts[4], parts[6]].every(value => uuid.test(value))
          || parts[1] !== 'production' || parts[3] !== 'interruption' || parts[5] !== '_staged'
          || !/^evidence\.(jpg|png|webp)$/.test(parts[7])) return reply({ error: 'INTERRUPTION_EVIDENCE_NOT_OWNED' }, 403);
        path = parts.join('/');
        extension = parts[7].slice('evidence.'.length);
        objectId = object.id;
        capture = { intent_id: intentId };
        captureId = intentId;
      } else {
        const c = payload?.capture;
        if (!c || ![c.capture_id, c.project_id, c.meter_id].every(value => typeof value === 'string' && uuid.test(value))
          || !['jpg', 'png', 'webp'].includes(c.extension)
          || typeof payload.evidence_sha256 !== 'string' || !digest.test(payload.evidence_sha256)) {
          return reply({ error: 'INVALID_SUBSCRIBER_CAPTURE' }, 400);
        }
        path = c.project_id + (kind === 'production' ? '/production/' : '/') + c.meter_id + '/' + c.capture_id + '.' + c.extension;
        const identityRpc = kind === 'production' ? 'mizan_production_evidence_identity' : 'mizan_subscriber_evidence_identity';
        const identity = await upstream('/rest/v1/rpc/' + identityRpc, { p_path: path });
        if (!identity.ok) return reply({ error: 'SUBSCRIBER_VERIFIER_UNAVAILABLE' }, 503);
        objectId = await identity.json();
        capture = c;
        captureId = c.capture_id;
        extension = c.extension;
      }
      if (typeof objectId !== 'string' || !uuid.test(objectId)) return reply({ error: 'METER_EVIDENCE_NOT_OWNED' }, 403);

      const image = await upstream('/storage/v1/object/meter-readings/' + path);
      if (!image.ok) return reply({ error: 'SUBSCRIBER_EVIDENCE_UNAVAILABLE' }, 503);
      const bytes = await readBounded(image.body, sizeLimit);
      const actual = hex(await crypto.subtle.digest('SHA-256', bytes));
      const validImage = matchesImage(bytes, extension);
      if (kind !== 'interruption' && (payload.evidence_sha256 !== actual || !validImage)) {
        return reply({ status: 'conflict_requires_review', capture_id: captureId });
      }
      let serial: unknown = null;
      let observedReading: unknown = null;
      if (validImage) {
        const recognized = await requestUpstream(identityUrl, {
          method: 'POST',
          headers: { authorization: 'Bearer ' + configuration.identityToken, 'content-type': 'application/octet-stream' },
          body: bytes,
          redirect: 'error',
          signal: AbortSignal.timeout(20_000),
        });
        if (recognized.ok) {
          const observation = JSON.parse(new TextDecoder().decode(await readBounded(recognized.body, 1024)));
          serial = observation?.serial;
          observedReading = observation?.reading ?? null;
          if (observedReading !== null && (typeof observedReading !== 'string' || !/^[0-9]{1,15}(?:\.[0-9]{1,6})?$/.test(observedReading))) {
            return reply({ error: 'SUBSCRIBER_IDENTITY_WORKER_UNAVAILABLE' }, 503);
          }
          if (serial !== null && (typeof serial !== 'string' || !/^[A-Z0-9]{1,80}$/.test(serial))) {
            return reply({ error: 'SUBSCRIBER_IDENTITY_WORKER_UNAVAILABLE' }, 503);
          }
        } else if (recognized.status !== 422) {
          return reply({ error: 'SUBSCRIBER_IDENTITY_WORKER_UNAVAILABLE' }, 503);
        }
      }
      const key = await crypto.subtle.importKey(
        'raw', Uint8Array.from(configuration.attestationKey.match(/../g)!, pair => parseInt(pair, 16)),
        { name: 'HMAC', hash: 'SHA-256' }, false, ['sign'],
      );
      const envelope = JSON.stringify({
        version: 2, kind, key_id: configuration.keyId, issued_at: Math.floor(Date.now() / 1000),
        actor_id: actor, object_id: objectId, evidence_sha256: actual, serial, observed_reading: observedReading, capture,
      });
      const material = new TextEncoder().encode('mizan-meter-identity-v2|' + envelope);
      const signature = hex(await crypto.subtle.sign('HMAC', key, material));
      const acceptanceRpc = {
        production: 'mizan_submit_verified_production_capture',
        subscriber: 'mizan_accept_verified_subscriber_capture',
        interruption: 'mizan_finalize_verified_interruption_evidence',
      }[kind];
      const result = await upstream('/rest/v1/rpc/' + acceptanceRpc, {
        p_envelope: envelope, p_signature: signature,
      });
      const resultBody = await result.json();
      if (!result.ok) {
        const code = typeof resultBody.message === 'string' && /^[A-Z0-9_]{1,80}$/.test(resultBody.message)
          ? resultBody.message : 'SUBSCRIBER_CAPTURE_REJECTED';
        return reply({ error: code }, resultBody.code === '55000' ? 503 : result.status);
      }
      return reply(resultBody);
    } catch {
      return reply({ error: 'SUBSCRIBER_VERIFIER_UNAVAILABLE' }, 503);
    }
  };
}
