import { describe, expect, test } from "bun:test";
import {
  isDefinitivePaymentRejection,
  parsePendingPaymentDraft,
  pendingPaymentStorageKey,
} from "./payment-idempotency";

const validDraft = {
  version: 1 as const,
  projectId: "project-a",
  actorId: "actor-a",
  invoiceId: "invoice-a",
  amount: "10",
  paymentMethod: "cash",
  referenceNumber: "",
  clientPaymentId: "00000000-0000-4000-8000-000000000621",
  createdAt: 1792920000000,
};

describe("durable payment retry identity", () => {
  test("scopes pending operation storage to both project and authenticated actor", () => {
    expect(pendingPaymentStorageKey("project-a", "actor-a")).not.toBe(
      pendingPaymentStorageKey("project-b", "actor-a"),
    );
    expect(pendingPaymentStorageKey("project-a", "actor-a")).not.toBe(
      pendingPaymentStorageKey("project-a", "actor-b"),
    );
  });

  test("round-trips a complete pending operation without changing its idempotency key", () => {
    const draft = parsePendingPaymentDraft(JSON.stringify(validDraft));
    expect(draft).toEqual(validDraft);
    expect(parsePendingPaymentDraft(JSON.stringify(draft))?.clientPaymentId).toBe(
      validDraft.clientPaymentId,
    );
  });

  test("rejects malformed or unsupported pending-operation records", () => {
    expect(parsePendingPaymentDraft(null)).toBeNull();
    expect(parsePendingPaymentDraft("{")).toBeNull();
    expect(parsePendingPaymentDraft(JSON.stringify({ ...validDraft, version: 2 }))).toBeNull();
    expect(parsePendingPaymentDraft(JSON.stringify({ ...validDraft, clientPaymentId: "not-a-uuid" }))).toBeNull();
    expect(parsePendingPaymentDraft(JSON.stringify({ ...validDraft, actorId: "" }))).toBeNull();
  });

  test("only definitive database rejections may release an operation for correction", () => {
    expect(isDefinitivePaymentRejection({ code: "P0001", message: "INVALID_PAYMENT_AMOUNT" })).toBe(true);
    expect(isDefinitivePaymentRejection({ code: "PGRST116", message: "API error" })).toBe(false);
    expect(isDefinitivePaymentRejection(new TypeError("Failed to fetch"))).toBe(false);
    expect(isDefinitivePaymentRejection({
      code: "22023",
      message: "PAYMENT_IDEMPOTENCY_KEY_REUSED",
    })).toBe(false);
    expect(isDefinitivePaymentRejection({
      code: "22023",
      message: "PAYMENT_REFERENCE_REUSED",
    })).toBe(false);
  });
});
