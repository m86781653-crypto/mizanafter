import assert from 'node:assert/strict';

const baseUrl = process.env.SUPABASE_URL;
const anonKey = process.env.SUPABASE_ANON_KEY;
const email = 'dbv-runtime-user@test.invalid';
const password = 'MizanRuntimeTest#2026';
const interruptionId = '00000000-0000-4000-8000-000000000908';
const png = Buffer.from(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+/X2cAAAAASUVORK5CYII=',
  'base64',
);

assert(baseUrl && anonKey, 'SUPABASE_URL and SUPABASE_ANON_KEY are required');
const base = baseUrl.replace(/\/$/, '');
const headers = (token) => ({
  apikey: anonKey,
  Authorization: `Bearer ${token}`,
  'Content-Type': 'application/json',
});
const fail = (message) => { throw new Error(message); };
function logHttpFailure(method, path, status, responseBody) {
  console.error(`[HTTP FAILURE] ${method} ${path} returned ${status}`);
  console.error(`[HTTP RESPONSE BODY] ${responseBody || '<empty response body>'}`);
}

async function jsonRequest(path, init = {}, token = null) {
  const response = await fetch(`${base}${path}`, {
    ...init,
    headers: { apikey: anonKey, ...(token ? { Authorization: `Bearer ${token}` } : {}), ...(init.headers || {}) },
  });
  const raw = await response.text();
  let body;
  try { body = raw ? JSON.parse(raw) : null; } catch { body = raw; }
  if (!response.ok) {
    logHttpFailure(init.method || 'GET', path, response.status, raw);
    fail(`${init.method || 'GET'} ${path} failed (${response.status}): ${raw}`);
  }
  return body;
}
async function rpc(name, args, token) {
  return jsonRequest(`/rest/v1/rpc/${name}`, {
    method: 'POST',
    headers: { ...headers(token) },
    body: JSON.stringify(args),
  }, token);
}
function objectUrl(path) {
  return `${base}/storage/v1/object/meter-readings/${path.split('/').map(encodeURIComponent).join('/')}`;
}
async function upload(path, token, loseResponse = false) {
  const url = objectUrl(path);
  const init = {
    method: 'POST',
    headers: { apikey: anonKey, Authorization: `Bearer ${token}`, 'Content-Type': 'image/png', 'x-upsert': 'false' },
    body: png,
  };
  if (!loseResponse) {
    const response = await fetch(url, init);
    const raw = await response.text();
    if (!response.ok) logHttpFailure('POST', '/storage/v1/object/meter-readings/[redacted-path]', response.status, raw);
    assert(response.ok, `Storage upload failed (${response.status}): ${raw}`);
    return;
  }

  const originalFetch = globalThis.fetch;
  let responseWasDropped = false;
  globalThis.fetch = async (input, options) => {
    const response = await originalFetch(input, options);
    if (!responseWasDropped && String(input) === url && options?.method === 'POST' && response.ok) {
      await response.arrayBuffer();
      responseWasDropped = true;
      throw new TypeError('SIMULATED_RESPONSE_LOSS_AFTER_STORAGE_ACCEPTED_UPLOAD');
    }
    return response;
  };
  try {
    await assert.rejects(() => fetch(url, init), /SIMULATED_RESPONSE_LOSS_AFTER_STORAGE_ACCEPTED_UPLOAD/);
  } finally {
    globalThis.fetch = originalFetch;
  }
  assert(responseWasDropped, 'The simulated upload response was not dropped after server acceptance');
}
async function download(path, token) {
  const response = await fetch(`${base}/storage/v1/object/authenticated/meter-readings/${path.split('/').map(encodeURIComponent).join('/')}`, {
    headers: { apikey: anonKey, Authorization: `Bearer ${token}` },
  });
  if (!response.ok) {
    const raw = await response.text();
    logHttpFailure('GET', '/storage/v1/object/authenticated/meter-readings/[redacted-path]', response.status, raw);
    fail(`Storage object is not readable after lifecycle step: ${response.status} ${raw}`);
  }
  return Buffer.from(await response.arrayBuffer());
}

const auth = await jsonRequest('/auth/v1/token?grant_type=password', {
  method: 'POST',
  headers: { 'Content-Type': 'application/json' },
  body: JSON.stringify({ email, password }),
});
assert(auth.access_token && auth.user?.id, 'Real Auth password session was not issued');
const token = auth.access_token;
const jwtSegments = token.split('.');
assert.equal(jwtSegments.length, 3, 'Local Auth access token is not a compact JWT');
const jwtHeader = JSON.parse(Buffer.from(jwtSegments[0], 'base64url').toString('utf8'));
const jwtClaims = JSON.parse(Buffer.from(jwtSegments[1], 'base64url').toString('utf8'));
assert(jwtHeader.alg && jwtHeader.kid, 'Local Auth JWT is missing alg or kid');
assert.equal(jwtClaims.sub, auth.user.id, 'Local Auth JWT sub does not match the authenticated user');
const jwksResponse = await fetch(`${base}/auth/v1/.well-known/jwks.json`);
assert(jwksResponse.ok, `Local Auth JWKS endpoint failed (${jwksResponse.status})`);
const jwks = await jwksResponse.json();
assert(Array.isArray(jwks.keys), 'Local Auth JWKS response has no keys array');
const privateMembers = ['d', 'p', 'q', 'dp', 'dq', 'qi', 'oth', 'k'];
const publicSigningKeys = jwks.keys.filter((key) =>
  key && key.use !== 'enc' &&
  (!Array.isArray(key.key_ops) || key.key_ops.includes('verify')) &&
  typeof key.kid === 'string' && typeof key.kty === 'string' && key.kty !== 'oct' &&
  !privateMembers.some((member) => Object.hasOwn(key, member))
);
const matchingSigningKeys = publicSigningKeys.filter((key) =>
  key.kid === jwtHeader.kid && key.alg === jwtHeader.alg
);
assert.equal(matchingSigningKeys.length, 1, 'Local Auth JWT has no unique matching public JWKS key');
console.log(`PASS: local Auth JWT metadata and public JWKS match (alg=${jwtHeader.alg}, kid_present=true, sub_matches_user=true)`);
console.log('PASS: authenticated user session issued by local Auth');

const firstArgs = {
  p_interruption_id: interruptionId,
  p_evidence_phase: 'stop',
  p_idempotency_key: '10000000-0000-4000-8000-000000000001',
  p_expected_size: png.length,
  p_expected_content_type: 'image/png',
  p_reading_value: 123.45,
  p_detected_serial_number: 'DBV-SERIAL-01',
  p_ai_confidence: 95,
  p_ai_model: 'dbv-runtime-fixture',
  p_gps_lat: null,
  p_gps_lng: null,
  p_gps_accuracy: null,
};
const firstIntent = await rpc('mizan_create_interruption_evidence_upload_intent', firstArgs, token);
assert(firstIntent?.id && firstIntent?.object_path && firstIntent.status === 'prepared', 'Intent was not created in prepared state');
const firstPath = firstIntent.object_path;
console.log('PASS: upload intent created through authenticated RPC');

const deniedBeforeStart = await fetch(objectUrl(firstPath), {
  method: 'POST',
  headers: { apikey: anonKey, Authorization: `Bearer ${token}`, 'Content-Type': 'image/png', 'x-upsert': 'false' },
  body: png,
});
assert(!deniedBeforeStart.ok, 'Storage accepted staged upload before intent entered uploading state');
console.log('PASS: Storage rejected upload before upload-start transition');

await rpc('mizan_mark_interruption_evidence_upload_started', { p_intent_id: firstIntent.id }, token);
console.log('PASS: upload-start transition accepted');

await upload(firstPath, token, true);
const pendingAfterLostUploadResponse = await rpc('mizan_get_pending_interruption_evidence_upload', {
  p_interruption_id: interruptionId,
  p_evidence_phase: 'stop',
}, token);
assert(pendingAfterLostUploadResponse?.object_exists === true, 'Pending intent did not reconcile uploaded object after lost response');
assert(pendingAfterLostUploadResponse?.object_valid === true, 'Uploaded object owner/size validation failed after lost response');
assert.deepEqual(await download(firstPath, token), png, 'Uploaded object bytes differ after lost response');
console.log('PASS: upload accepted by Storage; simulated lost response reconciled by pending-intent lookup and object validation');

const finalizeUrl = `${base}/rest/v1/rpc/mizan_finalize_interruption_evidence_upload_intent`;
const originalFetch = globalThis.fetch;
let finalizeResponseDropped = false;
globalThis.fetch = async (input, options) => {
  const response = await originalFetch(input, options);
  if (!finalizeResponseDropped && String(input) === finalizeUrl && options?.method === 'POST' && response.ok) {
    await response.arrayBuffer();
    finalizeResponseDropped = true;
    throw new TypeError('SIMULATED_RESPONSE_LOSS_AFTER_FINALIZATION_COMMIT');
  }
  return response;
};
try {
  await assert.rejects(
    () => rpc('mizan_finalize_interruption_evidence_upload_intent', { p_intent_id: firstIntent.id }, token),
    /SIMULATED_RESPONSE_LOSS_AFTER_FINALIZATION_COMMIT/,
  );
} finally {
  globalThis.fetch = originalFetch;
}
assert(finalizeResponseDropped, 'Finalization response was not dropped after server commit');
const replay = await rpc('mizan_finalize_interruption_evidence_upload_intent', { p_intent_id: firstIntent.id }, token);
assert(replay?.status === 'committed' && replay?.reading_id, 'Finalization retry did not reconcile committed intent');
const replayAgain = await rpc('mizan_finalize_interruption_evidence_upload_intent', { p_intent_id: firstIntent.id }, token);
assert(replayAgain?.reading_id === replay.reading_id, 'Finalization retry changed reading identity');

const query = new URLSearchParams({
  select: 'id,image_url,captured_by,production_meter_id,project_id,reading_value',
  image_url: `eq.${firstPath}`,
});
const readings = await jsonRequest(`/rest/v1/water_production_readings?${query}`, { headers: headers(token) }, token);
assert(Array.isArray(readings) && readings.length === 1, `Expected exactly one reading for staged object; got ${readings?.length}`);
assert(readings[0].id === replay.reading_id, 'Reading row does not match committed intent reading_id');
assert(readings[0].captured_by === auth.user.id, 'Reading actor does not match authenticated user');
const interruptionRows = await jsonRequest(
  `/rest/v1/service_interruptions?select=id,stop_reading_id&id=eq.${interruptionId}`,
  { headers: headers(token) },
  token,
);
assert(interruptionRows?.[0]?.stop_reading_id === replay.reading_id, 'Interruption stop_reading_id is not linked to committed reading');
assert.deepEqual(await download(firstPath, token), png, 'Committed evidence object disappeared');
console.log('PASS: finalization response-loss replay preserved one reading and linked interruption stop_reading_id');

const restartIntent = await rpc('mizan_create_interruption_evidence_upload_intent', {
  ...firstArgs,
  p_evidence_phase: 'restart',
  p_idempotency_key: '10000000-0000-4000-8000-000000000002',
  p_reading_value: 124.10,
}, token);
assert(restartIntent?.id && restartIntent?.status === 'prepared', 'Restart intent fixture was not created');
await rpc('mizan_mark_interruption_evidence_upload_started', { p_intent_id: restartIntent.id }, token);

// Independent transport-failure path: fail the first POST before it reaches
// Storage, then retry the exact same intent/object path with an ordinary request.
const retryUrl = objectUrl(restartIntent.object_path);
const fetchBeforeRetryFailure = globalThis.fetch;
let injectedUploadFailure = false;
globalThis.fetch = async (input, options) => {
  if (!injectedUploadFailure && String(input) === retryUrl && options?.method === 'POST') {
    injectedUploadFailure = true;
    throw new TypeError('SIMULATED_UPLOAD_TRANSPORT_FAILURE_BEFORE_STORAGE_REQUEST');
  }
  return fetchBeforeRetryFailure(input, options);
};
try {
  await assert.rejects(
    () => upload(restartIntent.object_path, token, false),
    /SIMULATED_UPLOAD_TRANSPORT_FAILURE_BEFORE_STORAGE_REQUEST/,
  );
} finally {
  globalThis.fetch = fetchBeforeRetryFailure;
}
assert(injectedUploadFailure, 'The pre-Storage upload failure was not injected');
await upload(restartIntent.object_path, token, false);
assert.deepEqual(await download(restartIntent.object_path, token), png, 'Retried upload did not persist expected object bytes');
console.log('PASS: upload failed after upload-start before Storage acceptance; retry of the same intent/object path succeeded');

const edgeUrl = `${base}/functions/v1/mizan-interruption-evidence-cleanup`;

// Capture the unauthenticated response before asserting. A failing response must
// not prevent the authenticated, non-eligible path from running independently.
let unauthenticatedStatus = null;
let unauthenticatedRaw = '';
let unauthenticatedError = null;
try {
  const unauthenticatedEdge = await fetch(edgeUrl, {
    method: 'POST',
    headers: { apikey: anonKey, 'Content-Type': 'application/json' },
    body: JSON.stringify({ intent_id: restartIntent.id }),
  });
  unauthenticatedStatus = unauthenticatedEdge.status;
  unauthenticatedRaw = await unauthenticatedEdge.text();
  console.error(`[EDGE UNAUTHENTICATED RESPONSE] status=${unauthenticatedStatus}`);
  console.error(`[EDGE UNAUTHENTICATED RESPONSE BODY] ${unauthenticatedRaw || '<empty response body>'}`);
} catch (error) {
  unauthenticatedError = error instanceof Error ? error.message : String(error);
  console.error(`[EDGE UNAUTHENTICATED TRANSPORT ERROR] ${unauthenticatedError}`);
}

// Always attempt the authenticated request even if the unauthenticated call
// returned an unexpected status or failed at the transport layer.
let edgeStatus = null;
let edgeRaw = '';
let edgeBody = null;
let edgeError = null;
try {
  const edgeResponse = await fetch(edgeUrl, {
    method: 'POST',
    headers: { apikey: anonKey, Authorization: `Bearer ${token}`, 'Content-Type': 'application/json' },
    body: JSON.stringify({ intent_id: restartIntent.id }),
  });
  edgeStatus = edgeResponse.status;
  edgeRaw = await edgeResponse.text();
  try { edgeBody = edgeRaw ? JSON.parse(edgeRaw) : null; } catch { edgeBody = edgeRaw; }
  if (!edgeResponse.ok || edgeBody?.status !== 'not_eligible') {
    logHttpFailure('POST', '/functions/v1/mizan-interruption-evidence-cleanup [authenticated]', edgeStatus, edgeRaw);
  }
} catch (error) {
  edgeError = error instanceof Error ? error.message : String(error);
  console.error(`[EDGE AUTHENTICATED TRANSPORT ERROR] ${edgeError}`);
}

assert.equal(unauthenticatedError, null, `Unauthenticated Edge request transport error: ${unauthenticatedError}`);
assert.equal(
  unauthenticatedStatus,
  401,
  `Unauthenticated Edge Function call expected 401, got ${unauthenticatedStatus}; body=${unauthenticatedRaw || '<empty response body>'}`,
);
assert.equal(edgeError, null, `Authenticated Edge request transport error: ${edgeError}`);
assert(
  edgeStatus !== null && edgeStatus >= 200 && edgeStatus < 300 && edgeBody?.status === 'not_eligible',
  `Non-eligible cleanup path unexpected: ${edgeStatus} ${JSON.stringify(edgeBody)}`,
);
assert.deepEqual(await download(restartIntent.object_path, token), png, 'Edge Function removed an object for a non-eligible intent');
console.log('PASS: Edge Function rejected unauthenticated call and returned not_eligible for NULL-expiry intent; object remained present');
console.log('PASS: DBV-FIX-03B authenticated Storage/RPC/Edge integration assertions completed');
