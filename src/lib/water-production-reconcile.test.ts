import { describe, expect, test } from "bun:test";
import { matchesProductionCaptureResult, reconcileAfterRPCError } from "./water-production-reconcile";

const rpcError = new Error("RPC response lost");

describe("water production RPC outcome reconciliation", () => {
  test("capture with a server reading is treated as success and evidence is retained", async () => {
    const result = await reconcileAfterRPCError({
      rpcType: "capture",
      error: rpcError,
      fetchServerState: async () => ({ kind: "reading", readingId: "reading-1" }),
    });
    expect(result).toEqual({
      action: "treat-as-success",
      state: { kind: "reading", readingId: "reading-1" },
    });
  });

  test("capture without a server reading is treated as failure and cleanup is permitted", async () => {
    const result = await reconcileAfterRPCError({
      rpcType: "capture",
      error: rpcError,
      fetchServerState: async () => null,
    });
    expect(result.action).toBe("treat-as-failure");
  });

  test("capture lookup failure is unknown and must retain evidence without automatic retry", async () => {
    const result = await reconcileAfterRPCError({
      rpcType: "capture",
      error: rpcError,
      fetchServerState: async () => { throw new Error("SELECT unavailable"); },
    });
    expect(result.action).toBe("unknown");
  });

  test("start with a matching cycle is treated as success", async () => {
    const result = await reconcileAfterRPCError({
      rpcType: "start",
      error: rpcError,
      fetchServerState: async () => ({ kind: "cycle", cycleId: "cycle-1", status: "running" }),
    });
    expect(result.action).toBe("treat-as-success");
  });

  test("start without a matching cycle is treated as failure", async () => {
    const result = await reconcileAfterRPCError({
      rpcType: "start",
      error: rpcError,
      fetchServerState: async () => null,
    });
    expect(result.action).toBe("treat-as-failure");
  });

  test("stop with a completed cycle is treated as success", async () => {
    const result = await reconcileAfterRPCError({
      rpcType: "stop",
      error: rpcError,
      fetchServerState: async () => ({ kind: "cycle", cycleId: "cycle-1", status: "completed" }),
    });
    expect(result.action).toBe("treat-as-success");
  });

  test("stop with a non-completed cycle is treated as failure", async () => {
    const result = await reconcileAfterRPCError({
      rpcType: "stop",
      error: rpcError,
      fetchServerState: async () => ({ kind: "cycle", cycleId: "cycle-1", status: "running" }),
    });
    expect(result.action).toBe("treat-as-failure");
  });

  test("stop without a cycle is treated as failure", async () => {
    const result = await reconcileAfterRPCError({
      rpcType: "stop",
      error: rpcError,
      fetchServerState: async () => null,
    });
    expect(result.action).toBe("treat-as-failure");
  });

  test("stop lookup failure is unknown and must not trigger automatic retry", async () => {
    const result = await reconcileAfterRPCError({
      rpcType: "stop",
      error: rpcError,
      fetchServerState: async () => { throw new Error("SELECT unavailable"); },
    });
    expect(result.action).toBe("unknown");
  });
});


describe('production capture receipt', () => {
  const receipt = { reading_id: 'reading', cycle_id: 'cycle', production_m3: null };
  const start = { phase: 'start', cycle_id: null } as const;
  const stop = { phase: 'stop', cycle_id: 'cycle' } as const;

  test('a start receipt identifies the reading and new cycle without a volume', () => {
    expect(matchesProductionCaptureResult(receipt, start)).toBe(true);
    expect(matchesProductionCaptureResult({ ...receipt, production_m3: 0 }, start)).toBe(false);
    expect(matchesProductionCaptureResult({ ...receipt, reading_id: '' }, start)).toBe(false);
    expect(matchesProductionCaptureResult({ ...receipt, cycle_id: ' ' }, start)).toBe(false);
  });

  test('a stop receipt identifies the requested cycle and includes a nonnegative finite volume', () => {
    expect(matchesProductionCaptureResult({ ...receipt, production_m3: 0 }, stop)).toBe(true);
    expect(matchesProductionCaptureResult({ ...receipt, production_m3: 12.5 }, stop)).toBe(true);
    expect(matchesProductionCaptureResult({ ...receipt, cycle_id: 'other', production_m3: 1 }, stop)).toBe(false);
    for (const production_m3 of [null, undefined, -1, Infinity, NaN, '1']) {
      expect(matchesProductionCaptureResult({ ...receipt, production_m3 }, stop)).toBe(false);
    }
  });
});
