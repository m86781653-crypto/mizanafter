import { describe, expect, test } from "bun:test";
import { completeInterruptionEvidence, type InterruptionEvidenceState } from "./interruption-evidence-lifecycle";

function state(overrides: Partial<InterruptionEvidenceState> = {}): InterruptionEvidenceState {
  return { status: "open", stop_reading_id: null, restart_reading_id: null, ...overrides };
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
});
