// CI-only, return bounded enumerated diagnostics, never secrets or raw exceptions.
const worker = Deno.env.get('MIZAN_IDENTITY_WORKER_URL') ?? '';
const wrong = Deno.env.get('MIZAN_TEST_OCR_WRONG_URL') ?? '';
const isolated = /^https:\/\/(?:10\.|172\.(?:1[6-9]|2[0-9]|3[01])\.|192\.168\.)[0-9.]+:57892\/v1\/meter-serial$/;
function category(e: unknown) {
  const s = String(e).toLowerCase();
  if (/certificate|unknownissuer|notvalidforname|invalid peer|cert/.test(s)) return 'CERTIFICATE';
  if (/dns|name resolution|lookup/.test(s)) return 'DNS';
  if (/refused|connect|network|unreachable/.test(s)) return 'CONNECT';
  if (/timeout|timed out|abort/.test(s)) return 'TIMEOUT';
  if (/not a function|not supported|permission|unstable/.test(s)) return 'RUNTIME_API';
  return 'OTHER';
}
Deno.serve(async (request) => {
  const answer = (data: unknown, status=200) => Response.json(data,{status});
  const token = Deno.env.get('MIZAN_IDENTITY_WORKER_TOKEN') ?? '';
  const ca = atob(Deno.env.get('MIZAN_TEST_OCR_CA_B64') ?? '');
  if (worker===wrong || !isolated.test(worker) || !isolated.test(wrong) || !/^[a-f0-9]{64}$/.test(token) || !ca.startsWith('-----BEGIN CERTIFICATE-----')) return answer({stage:'ENV_MISSING'},503);
  if (request.method !== 'POST' || !request.body) return answer({stage:'BAD_REQUEST'},400);
  let client: ReturnType<typeof Deno.createHttpClient>;
  try { client = Deno.createHttpClient({caCerts:[ca]}); }
  catch(e) { return answer({stage:'CLIENT_CREATE',category:category(e)},502); }
  const length=Number(request.headers.get('content-length'));
  if (!Number.isInteger(length)||length<=0||length>1048576) return answer({stage:'INVALID_LENGTH'},400);
  const bytes = new Uint8Array(await request.arrayBuffer());
  if(bytes.length!==length) return answer({stage:'INVALID_LENGTH'},400);
  const options = {method:'POST',headers:{authorization:'Bearer '+token,'content-type':'application/octet-stream'},body:bytes,redirect:'error' as const,signal:AbortSignal.timeout(20000)};
  const result: Record<string, unknown> = {};
  for(const [name,fn] of [
    ['untrusted',()=>fetch(worker,options)],
    ['wrong_hostname',()=>fetch(wrong,{...options,client})],
  ] as const) {
    try { const r=await fn(); result[name]='REACHED'; await r.body?.cancel(); }
    catch(e) { result[name]=category(e); }
  }
  try {
    const r=await fetch(worker,{...options,client});
    result.positive_status=r.status;
    const data=await r.json().catch(()=>null);
    result.observation_match=r.ok&&data?.serial==='METER90816'&&data?.reading==='123';
  } catch(e) { result.positive_error=category(e); }
  const passed=result.untrusted==='CERTIFICATE'&&result.wrong_hostname==='CERTIFICATE'&&result.observation_match===true;
  return answer({stage:'TLS',passed,...result},passed?200:502);
});
