import { describe, expect, test } from "bun:test";
import { completeInterruptionEvidence, type InterruptionEvidenceState } from "./interruption-evidence-lifecycle";
import { prepareInterruptionEvidenceUpload, type PendingInterruptionEvidenceUpload } from "./interruption-evidence-upload";

function state(overrides: Partial<InterruptionEvidenceState> = {}): InterruptionEvidenceState {
  return { status: "open", stop_reading_id: null, restart_reading_id: null, ...overrides };
}

function pending(overrides: Partial<PendingInterruptionEvidenceUpload> = {}): PendingInterruptionEvidenceUpload {
  return {
    intent: { id: "intent-1", object_path: "project/production/meter/interruption/outage/_staged/intent-1/evidence.jpg", expected_size: 123, expected_content_type: "image/jpeg" },
    object_exists: true,
    object_valid: true,
    ...overrides,
  };
}

describe("interruption evidence ambiguous-outcome recovery", () => {
  test("reconciles a committed restart capture after its response is lost and restores once", async () => {
    let current = state();
    let captureCalls = 0;
    let restoreCalls = 0;

    await completeInterruptionEvidence({
      phase: "restart",
      readState: async () => current,
      capture: async () => {
        captureCalls += 1;
        current = { ...current, restart_reading_id: "reading-1" };
        throw new Error("capture response lost");
      },
      restore: async (readingId) => {
        expect(readingId).toBe("reading-1");
        restoreCalls += 1;
        current = { ...current, status: "restored" };
        throw new Error("restore response lost");
      },
    });

    expect(captureCalls).toBe(1);
    expect(restoreCalls).toBe(1);
    expect(current.status).toBe("restored");
  });

  test("resumes an existing restart reading after the application is reopened", async () => {
    let captureCalls = 0;
    const restoredWith: string[] = [];

    await completeInterruptionEvidence({
      phase: "restart",
      readState: async () => state({ restart_reading_id: "reading-existing" }),
      capture: async () => { captureCalls += 1; return { reading_id: "unexpected" }; },
      restore: async (readingId) => { restoredWith.push(readingId); },
    });

    expect(captureCalls).toBe(0);
    expect(restoredWith).toEqual(["reading-existing"]);
  });

  test("reconciles a committed stop capture after its response is lost", async () => {
    let current = state();
    let captureCalls = 0;

    await completeInterruptionEvidence({
      phase: "stop",
      readState: async () => current,
      capture: async () => {
        captureCalls += 1;
        current = { ...current, stop_reading_id: "stop-reading-1" };
        throw new Error("capture response lost");
      },
      restore: async () => {
        throw new Error("restore must not run for stop evidence");
      },
    });

    expect(captureCalls).toBe(1);
    expect(current.stop_reading_id).toBe("stop-reading-1");
  });

  test("does not recapture stop evidence already committed by the server", async () => {
    let captureCalls = 0;
    await completeInterruptionEvidence({
      phase: "stop",
      readState: async () => state({ stop_reading_id: "stop-reading-existing" }),
      capture: async () => { captureCalls += 1; return { reading_id: "unexpected" }; },
      restore: async () => {},
    });
    expect(captureCalls).toBe(0);
  });
  test("resumes a verified uploaded intent after reopening without the local photo", async () => {
    const calls: string[] = [];
    const intent = await prepareInterruptionEvidenceUpload({
      getPending: async () => { calls.push("get"); return pending(); },
      cancel: async () => { calls.push("cancel"); },
      create: async () => { calls.push("create"); return { id: "new", object_path: "new/path", expected_size: 123, expected_content_type: "image/jpeg" }; },
      markStarted: async () => { calls.push("mark"); },
      upload: async () => { calls.push("upload"); },
      file: null,
    });
    expect(intent.id).toBe("intent-1");
    expect(calls).toEqual(["get"]);
  });

  test("cancels a previous intent before creating and uploading a replacement", async () => {
    const calls: string[] = [];
    const file = { size: 123, type: "image/jpeg" } as File;
    const intent = await prepareInterruptionEvidenceUpload({
      getPending: async () => { calls.push("get"); return pending({ object_exists: false, object_valid: false }); },
      cancel: async (id) => { calls.push("cancel:" + id); },
      create: async () => { calls.push("create"); return { id: "intent-2", object_path: "new/path", expected_size: 123, expected_content_type: "image/jpeg" }; },
      markStarted: async (id) => { calls.push("mark:" + id); },
      upload: async (path, uploadedFile) => {
        expect(path).toBe("new/path");
        expect(uploadedFile).toBe(file);
        calls.push("upload");
      },
      file,
    });
    expect(intent.id).toBe("intent-2");
    expect(calls).toEqual(["get", "cancel:intent-1", "create", "mark:intent-2", "upload"]);
  });

  test("retries the same in-flight upload to its original path after an ambiguous mark response", async () => {
    const calls: string[] = [];
    const file = { size: 123, type: "image/jpeg" } as File;
    const intent = await prepareInterruptionEvidenceUpload({
      getPending: async () => { calls.push("get"); return pending({ object_exists: false, object_valid: false }); },
      cancel: async () => { calls.push("cancel"); },
      create: async () => { calls.push("create"); return { id: "new", object_path: "new/path", expected_size: 123, expected_content_type: "image/jpeg" }; },
      markStarted: async (id) => { calls.push("mark:" + id); },
      upload: async (path, uploadedFile) => {
        expect(path).toBe("project/production/meter/interruption/outage/_staged/intent-1/evidence.jpg");
        expect(uploadedFile).toBe(file);
        calls.push("upload");
      },
      file,
      reusablePendingFile: { intentId: "intent-1", file },
    });
    expect(intent.id).toBe("intent-1");
    expect(calls).toEqual(["get", "mark:intent-1", "upload"]);
  });

  test("reuses the same verified upload after an ambiguous upload response", async () => {
    const calls: string[] = [];
    const file = { size: 123, type: "image/jpeg" } as File;
    const intent = await prepareInterruptionEvidenceUpload({
      getPending: async () => { calls.push("get"); return pending(); },
      cancel: async () => { calls.push("cancel"); },
      create: async () => { calls.push("create"); return { id: "new", object_path: "new/path", expected_size: 123, expected_content_type: "image/jpeg" }; },
      markStarted: async () => { calls.push("mark"); },
      upload: async () => { calls.push("upload"); },
      file,
      reusablePendingFile: { intentId: "intent-1", file },
    });
    expect(intent.id).toBe("intent-1");
    expect(calls).toEqual(["get"]);
  });

  test("does not cancel a pending intent when no replacement photo exists", async () => {
    const calls: string[] = [];
    await expect(prepareInterruptionEvidenceUpload({
      getPending: async () => { calls.push("get"); return pending({ object_exists: false, object_valid: false }); },
      cancel: async () => { calls.push("cancel"); },
      create: async () => { calls.push("create"); return { id: "new", object_path: "new/path", expected_size: 123, expected_content_type: "image/jpeg" }; },
      markStarted: async () => { calls.push("mark"); },
      upload: async () => { calls.push("upload"); },
      file: null,
    })).rejects.toThrow("INTERRUPTION_EVIDENCE_CAPTURE_REQUIRED");
    expect(calls).toEqual(["get"]);
  });

  test("preserves ambiguous upload outcomes for later reconciliation", async () => {
    const calls: string[] = [];
    const file = { size: 123, type: "image/jpeg" } as File;
    await expect(prepareInterruptionEvidenceUpload({
      getPending: async () => { calls.push("get"); return null; },
      cancel: async () => { calls.push("cancel"); },
      create: async () => { calls.push("create"); return { id: "intent-3", object_path: "new/path", expected_size: 123, expected_content_type: "image/jpeg" }; },
      markStarted: async () => { calls.push("mark"); },
      upload: async () => { calls.push("upload"); throw new Error("upload response lost"); },
      file,
    })).rejects.toThrow("upload response lost");
    expect(calls).toEqual(["get", "create", "mark", "upload"]);
  });
});

test("field restart evidence is persisted without approving restoration", async () => {
  const current = state();
  await completeInterruptionEvidence({
    phase: "restart",
    readState: async () => current,
    capture: async () => {
      current.restart_reading_id = "pending-manager";
      return { reading_id: current.restart_reading_id };
    },
  });
  expect(current).toMatchObject({ status: "open", restart_reading_id: "pending-manager" });
});
