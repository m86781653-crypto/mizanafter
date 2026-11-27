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
