// Test-only entry point for the disposable Edge Runtime container.
// No Supabase client, remote host, automatic startup or production fallback.
const token = Deno.env.get("MIZAN_IDENTITY_WORKER_TOKEN") ?? "";
const ca = Deno.env.get("MIZAN_TEST_OCR_CA_PEM") ?? "";
if (!/^[a-f0-9]{64}$/.test(token) || !ca.startsWith("-----BEGIN CERTIFICATE-----")) {
  throw new Error("The disposable OCR TLS probe requires an ephemeral bearer and a test CA");
}

const client = Deno.createHttpClient({ caCerts: [ca] });
const worker = "https://mizan-ocr:57892/v1/meter-serial";
const wrongHostname = "https://mizan-ocr-wrong:57892/v1/meter-serial";
const maxBytes = 1024 * 1024;

Deno.serve(async (request) => {
  if (request.method !== "POST" || Number(request.headers.get("content-length")) > maxBytes) {
    return new Response(null, { status: 400 });
  }
  // Only send the supplied synthetic fixture to the private test aliases.
  if (!request.body) return new Response(null, { status: 400 });
  const reader = request.body.getReader();
  const image = new Uint8Array(maxBytes);
  let length = 0;
  try {
    while (true) {
      const next = await reader.read();
      if (next.done) break;
      if (length + next.value.length > maxBytes) {
        await reader.cancel();
        return new Response(null, { status: 413 });
      }
      image.set(next.value, length);
      length += next.value.length;
    }
  } finally {
    reader.releaseLock();
  }
  if (!length) return new Response(null, { status: 400 });
  const options = {
    method: "POST",
    headers: { authorization: "Bearer " + token, "content-type": "application/octet-stream" },
    body: image.subarray(0, length),
    redirect: "error" as const,
    signal: AbortSignal.timeout(20_000),
  };
  for (const probe of [
    () => fetch(worker, options),
    () => fetch(wrongHostname, { ...options, client }),
  ]) {
    try {
      const response = await probe();
      await response.body?.cancel();
      return Response.json({ passed: false, reason: "NEGATIVE_TLS_PROBE_REACHED_WORKER" }, { status: 502 });
    } catch {
      // Failure by itself does not distinguish cert validation from DNS. Use
      // the same worker aliases and verify their resolution in the test network.
    }
  }
  const verified = await fetch(worker, { ...options, client });
  const data = await verified.json().catch(() => null);
  const passed = verified.ok && data?.serial === "METER90816";
  return Response.json({ passed }, { status: passed ? 200 : 502 });
});
