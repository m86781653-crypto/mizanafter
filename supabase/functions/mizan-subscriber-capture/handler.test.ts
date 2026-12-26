import { expect, test } from 'bun:test';
import { createSubscriberCaptureHandler } from './handler';

const id = (suffix: string) => '00000000-0000-4000-8000-0000000000' + suffix;
const actor = id('01');
const objectId = id('02');
const capture = {
  project_id: id('03'), meter_id: id('04'), capture_id: id('05'), extension: 'png', reading_value: 125.71,
};
const image = Uint8Array.of(137, 80, 78, 71, 13, 10, 26, 10, 1, 2, 3);
const hex = (buffer: ArrayBuffer) => [...new Uint8Array(buffer)].map(value => value.toString(16).padStart(2, '0')).join('');
const actual = hex(await crypto.subtle.digest('SHA-256', image));
const key = new Uint8Array(32);
crypto.getRandomValues(key);
const configuration = {
  url: 'https://fixture.invalid', publicKey: 'fixture-public-key', attestationKey: hex(key.buffer),
  keyId: 'test', identityUrl: 'https://ocr.fixture.invalid/v1/meter-serial', identityToken: hex(key.buffer),
};

const execute = (body: unknown, authenticated = true) => new Request('https://fixture.invalid/functions/v1/capture', {
  method: 'POST',
  headers: authenticated ? { authorization: 'Bearer fixture-user-token' } : {},
  body: JSON.stringify(body),
});

test('verifier downloads as the authorized actor and signs the actual immutable object identity and digest', async () => {
  const requests: string[] = [];
  const handler = createSubscriberCaptureHandler(configuration, async (input, init) => {
    const url = new URL(String(input));
    const path = url.pathname;
    requests.push(path);
    if (url.hostname === 'ocr.fixture.invalid') {
      expect(new Headers(init?.headers).get('authorization')).toBe('Bearer ' + configuration.identityToken);
      expect(new Uint8Array(init?.body as Uint8Array)).toEqual(image);
      expect(new Headers(init?.headers).has('apikey')).toBe(false);
      return Response.json({ serial: 'METER123', reading: '125.71' });
    }
    expect(new Headers(init?.headers).get('authorization')).toBe('Bearer fixture-user-token');
    if (path === '/auth/v1/user') return Response.json({ id: actor });
    if (path.endsWith('/mizan_subscriber_evidence_identity')) return Response.json(objectId);
    if (path.startsWith('/storage/')) return new Response(image);
    expect(path).toBe('/rest/v1/rpc/mizan_accept_verified_subscriber_capture');
    const attestation = JSON.parse(String(init?.body));
    expect(JSON.parse(attestation.p_envelope)).toMatchObject({
      version: 2, kind: 'subscriber', key_id: 'test', actor_id: actor, object_id: objectId,
      evidence_sha256: actual, serial: 'METER123', observed_reading: '125.71', capture,
    });
    const signer = await crypto.subtle.importKey('raw', key, { name: 'HMAC', hash: 'SHA-256' }, false, ['sign']);
    const material = 'mizan-meter-identity-v2|' + attestation.p_envelope;
    expect(attestation.p_signature).toBe(hex(await crypto.subtle.sign('HMAC', signer, new TextEncoder().encode(material))));
    return Response.json({ status: 'accepted', capture_id: capture.capture_id });
  });
  const result = await handler(execute({ capture, evidence_sha256: actual }));
  expect(result.status).toBe(200);
  expect(await result.json()).toEqual({ status: 'accepted', capture_id: capture.capture_id });
  expect(requests).toHaveLength(5);
});

test('unauthenticated or foreign evidence never reaches acceptance', async () => {
  let calls = 0;
  const handler = createSubscriberCaptureHandler(configuration, async input => {
    calls++;
    return String(input).endsWith('/auth/v1/user') ? Response.json({ id: actor }) : Response.json(null);
  });
  expect((await handler(execute({ capture, evidence_sha256: actual }, false))).status).toBe(401);
  expect(calls).toBe(0);
  expect((await handler(execute({ capture, evidence_sha256: actual }))).status).toBe(403);
  expect(calls).toBe(2);
});

test('feature rejects a client digest that disagrees with the Storage bytes before acceptance', async () => {
  let calls = 0;
  const handler = createSubscriberCaptureHandler(configuration, async input => {
    calls++;
    if (String(input).endsWith('/auth/v1/user')) return Response.json({ id: actor });
    if (String(input).endsWith('/mizan_subscriber_evidence_identity')) return Response.json(objectId);
    return new Response(image);
  });
  const result = await handler(execute({ capture, evidence_sha256: '0'.repeat(64) }));
  expect(await result.json()).toEqual({ status: 'conflict_requires_review', capture_id: capture.capture_id });
  expect(calls).toBe(3);
});


test('production OCR evidence uses the production object path and acceptance domain', async () => {
  const productionCapture = { ...capture, detected_serial: 'CLIENTCLAIM' };
  const handler = createSubscriberCaptureHandler(configuration, async (input, init) => {
    const path = new URL(String(input)).pathname;
    if (path === '/auth/v1/user') return Response.json({ id: actor });
    const objectPath = capture.project_id + '/production/' + capture.meter_id + '/' + capture.capture_id + '.png';
    if (path.endsWith('/mizan_production_evidence_identity')) {
      expect(JSON.parse(String(init?.body)).p_path).toBe(objectPath);
      return Response.json(objectId);
    }
    if (path === '/storage/v1/object/meter-readings/' + objectPath) return new Response(image);
    if (path === '/v1/meter-serial') return Response.json({ serial: null });
    expect(path).toBe('/rest/v1/rpc/mizan_submit_verified_production_capture');
    const attestation = JSON.parse(String(init?.body));
    expect(JSON.parse(attestation.p_envelope)).toMatchObject({ kind: 'production', serial: null, observed_reading: null, capture: productionCapture });
    return Response.json({ status: 'conflict_requires_review', capture_id: capture.capture_id });
  });
  const result = await handler(execute({ kind: 'production', capture: productionCapture, evidence_sha256: actual }));
  expect(result.status).toBe(200);
  expect(await result.json()).toMatchObject({ status: 'conflict_requires_review' });
});


test('interruption unreadable evidence uses the scoped intent and reaches durable conflict handling', async () => {
  const intent = id('06');
  const path = [capture.project_id, 'production', capture.meter_id, 'interruption', id('07'),
    '_staged', id('08'), 'evidence.png'].join('/');
  const handler = createSubscriberCaptureHandler(configuration, async (input, init) => {
    const url = new URL(String(input));
    if (url.pathname === '/auth/v1/user') return Response.json({ id: actor });
    if (url.pathname.endsWith('/mizan_interruption_identity_object')) {
      expect(JSON.parse(String(init?.body))).toEqual({ p_intent_id: intent });
      return Response.json({ id: objectId, path });
    }
    if (url.pathname === '/storage/v1/object/meter-readings/' + path) return new Response(image);
    if (url.pathname === '/v1/meter-serial') return Response.json({ error: 'INVALID_IMAGE' }, { status: 422 });
    expect(url.pathname).toBe('/rest/v1/rpc/mizan_finalize_verified_interruption_evidence');
    const signed = JSON.parse(String(init?.body));
    expect(JSON.parse(signed.p_envelope)).toMatchObject({ kind: 'interruption', serial: null, observed_reading: null,
      capture: { intent_id: intent }, object_id: objectId, evidence_sha256: actual });
    return Response.json({ status: 'conflict_requires_review', intent_id: intent });
  });
  const response = await handler(execute({ kind: 'interruption', intent_id: intent, path: '/untrusted' }));
  expect(await response.json()).toEqual({ status: 'conflict_requires_review', intent_id: intent });
});


test('a substituted client number is not promoted to the signed independent observation', async () => {
  const substituted = { ...capture, reading_value: 123 };
  const handler = createSubscriberCaptureHandler(configuration, async (input, init) => {
    const path = new URL(String(input)).pathname;
    if (path === '/auth/v1/user') return Response.json({ id: actor });
    if (path.endsWith('/mizan_subscriber_evidence_identity')) return Response.json(objectId);
    if (path.startsWith('/storage/')) return new Response(image);
    if (path === '/v1/meter-serial') return Response.json({ serial: 'METER123', reading: '125.71' });
    const envelope = JSON.parse(JSON.parse(String(init?.body)).p_envelope);
    expect(envelope.capture.reading_value).toBe(123);
    expect(envelope.observed_reading).toBe('125.71');
    return Response.json({ status: 'conflict_requires_review', capture_id: capture.capture_id });
  });
  expect(await (await handler(execute({ capture: substituted, evidence_sha256: actual }))).json()).toMatchObject({ status: 'conflict_requires_review' });
});
