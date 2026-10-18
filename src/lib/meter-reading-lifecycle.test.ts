import { describe, expect, test } from "bun:test";
import { classifyVerificationError, verificationFailureMessage } from "./meter-reading-lifecycle";

async function readPageSource() {
  return Bun.file(new URL("../pages/ReadingsPage.tsx", import.meta.url)).text();
}

async function readOfflineDbSource() {
  return Bun.file(new URL("./mirrorOfflineDb.ts", import.meta.url)).text();
}

async function readSyncSource() {
  return Bun.file(new URL("./mirrorSync.ts", import.meta.url)).text();
}

function section(source: string, startMarker: string, endMarker: string) {
  const start = source.indexOf(startMarker);
  const end = source.indexOf(endMarker, start);
  if (start < 0 || end < 0) throw new Error(`Source contract markers not found: ${startMarker} / ${endMarker}`);
  return source.slice(start, end);
}

describe("meter reading lifecycle contracts", () => {
  test("IndexedDB queue read errors are not converted into an empty queue", async () => {
    const source = await readOfflineDbSource();
    const implementation = section(source, "export async function idbGetAll", "/** الكتابة الحرجة");
    expect(implementation).toContain("idbGetAll<T>(store:string):Promise<T[]>{return");
    expect(implementation).not.toContain("catch");
  });

  test("readings page exposes local queue status and manual retry", async () => {
    const source = await readPageSource();
    expect(source).toContain("subscribeToMeterQueue");
    expect(source).toContain("queueReadError");
    expect(source).toContain("syncPendingReadings(true)");
    expect(source).toContain("بانتظار المزامنة");
  });

  test("readings page releases the meter sync scheduler on unmount", async () => {
    const source = await readPageSource();
    expect(source).toContain("useEffect(() => {\n    return startMeterReadingSync();\n  }, []);");
  });

  test("identity mismatch has an explicit Arabic user-facing message", () => {
    expect(verificationFailureMessage("IDENTITY_FAILED")).toContain("رقم العداد غير مطابق");
  });

  test("capture clears stale OCR fields before recognition and rejects ambiguous or mismatched identity", async () => {
    const source = await readPageSource();
    const capture = section(source, "const handleCapture = async", "const save = async");
    const clearOldResult = capture.indexOf("reading_value: '', ai_extracted_value: '', ai_confidence: '', detected_meter_serial: ''");
    const runOcr = capture.indexOf("recognizeMeterImage(file");
    expect(clearOldResult).toBeGreaterThanOrEqual(0);
    expect(runOcr).toBeGreaterThan(clearOldResult);
    expect(capture).toContain("if (result.readingAmbiguous || result.readingValue == null)");
    expect(capture).toContain("if (!result.meterNumberMatch)");
    expect(capture).toContain("setFormError(err instanceof Error ? err.message : 'تعذر تحليل صورة العداد')");
    expect(capture).toContain("finally");
    expect(capture).toContain("setOcrProcessing(false)");
  });

  test("save validates photo, value, confidence, identity, and monotonic reading before persistence", async () => {
    const source = await readPageSource();
    const save = section(source, "const save = async", "const reviewReading = async");
    const setSaving = save.indexOf("setSaving(true)");
    const lastValidation = save.indexOf("if (value < selectedMeter.last_reading)");
    expect(save).toContain("if (alreadyReadToday)");
    expect(save).toContain("if (!capturedPhoto)");
    expect(save).toContain("if (!Number.isFinite(value) || value < 0)");
    expect(save).toContain("if (!Number.isFinite(confidence) || confidence < 70)");
    expect(save).toContain("if (!form.detected_meter_serial)");
    expect(lastValidation).toBeGreaterThanOrEqual(0);
    expect(setSaving).toBeGreaterThan(lastValidation);
  });

  test("offline save queues the reading with the captured photo and identity evidence", async () => {
    const source = await readPageSource();
    const save = section(source, "const save = async", "const reviewReading = async");
    expect(save).toContain("if (!navigator.onLine)");
    expect(save).toContain("await addPendingReading({");
    expect(save).toContain("readingSource: 'OCR'");
    expect(save).toContain("detectedMeterSerialNumber: form.detected_meter_serial");
    expect(save).toContain("}, capturedPhoto.file)");
  });

  test("online and offline captures persist one local queue item before any network sync", async () => {
    const source = await readPageSource();
    const save = section(source, "const save = async", "const reviewReading = async");
    const persist = save.indexOf("await addPendingReading({");
    const sync = save.indexOf("await syncPendingReadings(true)");
    expect(persist).toBeGreaterThanOrEqual(0);
    expect(sync).toBeGreaterThan(persist);
    expect(save).toContain("const queued = await addPendingReading({");
    expect(save).toContain("if (!navigator.onLine)");
    expect(save).toContain("find((item) => item.clientId === queued.clientId)");
    expect(save).not.toContain("supabase.rpc('mrx_capture_meter_reading'");
    expect(save).not.toContain("supabase.storage.from('meter-readings').upload");
    expect(save).not.toContain("supabase.storage.from('meter-readings').remove");
  });

  test("retry reuses the durable queue id for evidence path and governed capture RPC", async () => {
    const source = await readSyncSource();
    const upload = section(source, "async function uploadEvidence", "async function syncOne");
    const syncOne = section(source, "async function syncOne", "export async function syncPendingReadings");
    expect(upload).toContain("${item.clientId}");
    expect(upload).toContain("already exists");
    expect(syncOne).toContain("p_client_capture_id: item.clientId");
    expect(syncOne).toContain("p_image_url: imagePath");
    expect(syncOne).not.toContain("supabase.storage.from('meter-readings').remove");
  });

  test("server and timeout errors are classified separately", () => {
    expect(classifyVerificationError(new Error("server error"))).toBe("SERVER_ERROR");
    expect(classifyVerificationError(new Error("request timed out"))).toBe("TIMEOUT");
  });
});
