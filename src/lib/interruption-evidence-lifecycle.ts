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
  // Field capture ends here. Approval requires a separate manager action.
  restore?: (readingId: string) => Promise<void>;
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
    try {
      await capture();
    } catch (error) {
      const reconciled = await readState();
      if (reconciled.stop_reading_id) return;
      throw error;
    }
    return;
  }

  if (state.status === "restored") return;

  let readingId = state.restart_reading_id;
  if (!readingId) {
    try {
      const captured = await capture();
      readingId = captured.reading_id;
    } catch (error) {
      const reconciled = await readState();
      if (reconciled.status === "restored") return;
      readingId = reconciled.restart_reading_id;
      if (!readingId) throw error;
    }
  }

  if (!readingId) throw new Error("INTERRUPTION_RESTART_READING_ID_MISSING");

  if (!restore) return;
  try {
    await restore(readingId);
  } catch (error) {
    const reconciled = await readState();
    if (reconciled.status !== "restored") throw error;
  }
}
