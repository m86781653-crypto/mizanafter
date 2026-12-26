import type { ProductionCapture, ProductionResult } from './productionOfflineDb';

export function matchesProductionCaptureResult(
  value: unknown, capture: Pick<ProductionCapture, 'phase' | 'cycle_id'>,
): value is ProductionResult {
  if (!value || typeof value !== 'object') return false;
  const { reading_id, cycle_id, production_m3 } = value as Partial<ProductionResult>;
  if (typeof reading_id !== 'string' || !reading_id.trim() ||
      typeof cycle_id !== 'string' || !cycle_id.trim()) return false;

  // A start opens a new cycle. A stop returns the requested cycle and its volume.
  if (capture.phase === 'start') return production_m3 === null;
  return cycle_id === capture.cycle_id && typeof production_m3 === 'number' &&
    Number.isFinite(production_m3) && production_m3 >= 0;
}

export type WaterProductionRpcType = 'capture' | 'start' | 'stop';

export type WaterProductionServerState =
  | { kind: 'reading'; readingId: string }
  | { kind: 'cycle'; cycleId: string; status: 'running' | 'completed' | 'cancelled' | 'review_required' };

export type WaterProductionReconcileResult =
  | { action: 'treat-as-success'; state: WaterProductionServerState }
  | { action: 'treat-as-failure' }
  | { action: 'unknown' };

type ReconcileInput = {
  rpcType: WaterProductionRpcType;
  error: unknown;
  fetchServerState: () => Promise<WaterProductionServerState | null>;
};

/**
 * Resolve an ambiguous RPC outcome using a read-only lookup of the exact
 * server-side record affected by that RPC. A failed lookup is never treated
 * as proof that the write failed.
 */
export async function reconcileAfterRPCError({
  rpcType,
  error: _error,
  fetchServerState,
}: ReconcileInput): Promise<WaterProductionReconcileResult> {
  let state: WaterProductionServerState | null;

  try {
    state = await fetchServerState();
  } catch {
    return { action: 'unknown' };
  }

  if (!state) return { action: 'treat-as-failure' };

  if (rpcType === 'capture') {
    return state.kind === 'reading'
      ? { action: 'treat-as-success', state }
      : { action: 'treat-as-failure' };
  }

  if (rpcType === 'start') {
    return state.kind === 'cycle'
      ? { action: 'treat-as-success', state }
      : { action: 'treat-as-failure' };
  }

  return state.kind === 'cycle' && state.status === 'completed'
    ? { action: 'treat-as-success', state }
    : { action: 'treat-as-failure' };
}
