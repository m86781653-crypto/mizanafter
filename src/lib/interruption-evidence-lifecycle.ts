export type InterruptionEvidencePhase = "stop" | "restart";

export interface InterruptionEvidenceState {
  status: string;
  stop_reading_id: string | null;
  restart_reading_id: string | null;
}

export interface InterruptionEvidenceCapture {
  reading_id: string;
}

interface CompleteInterruptionEvidenceOptions {
  phase: InterruptionEvidencePhase;
  readState: () => Promise<InterruptionEvidenceState>;
  capture: () => Promise<InterruptionEvidenceCapture>;
  restore: (readingId: string) => Promise<void>;
}

/**
 * Completes a stop/restart evidence operation by reconciling durable database
 * state after ambiguous capture or restore responses.
 */
export async function completeInterruptionEvidence({
  phase,
  readState,
  capture,
  restore,
}: CompleteInterruptionEvidenceOptions): Promise<void> {
  const state = await readState();

  if (phase === "stop") {
    if (state.stop_reading_id) return;
    await capture();
    return;
  }

  if (state.status === "restored") return;

  const captured = await capture();
  if (!captured.reading_id) throw new Error("INTERRUPTION_RESTART_READING_ID_MISSING");
  await restore(captured.reading_id);
}
