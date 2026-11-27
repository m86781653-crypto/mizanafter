import { describe, expect, test } from "bun:test";

describe("billing payment idempotency contract", () => {
  test("a payment form reuses its client idempotency key when the request is retried", async () => {
    const source = await Bun.file(new URL("./BillingPage.tsx", import.meta.url)).text();
    const openPaymentStart = source.indexOf("const openPayment=");
    const recordPaymentStart = source.indexOf("const recordPayment=", openPaymentStart);
    if (openPaymentStart < 0 || recordPaymentStart < 0) {
      throw new Error("Billing payment handlers were not found");
    }

    const openPayment = source.slice(openPaymentStart, recordPaymentStart);
    const recordPaymentEnd = source.indexOf("const reviewPayment=", recordPaymentStart);
    if (recordPaymentEnd < 0) throw new Error("Billing review handler was not found");
    const recordPayment = source.slice(recordPaymentStart, recordPaymentEnd);
    expect(openPayment).toContain("client_payment_id:crypto.randomUUID()");
    expect(recordPayment).toContain("const paymentInput = { ...paymentForm }");
    expect(recordPayment).toContain("const clientPaymentId = paymentInput.client_payment_id");
    expect(recordPayment).toContain("clientPaymentId,");
    expect(recordPayment).toContain("p_client_payment_id:clientPaymentId");
    expect(recordPayment).not.toContain("crypto.randomUUID()");
    expect(source).not.toContain("p_client_payment_id:paymentForm.client_payment_id");
  });

  test("persists the exact operation before RPC and restores it after reload", async () => {
    const source = await Bun.file(new URL("./BillingPage.tsx", import.meta.url)).text();
    const persistAt = source.indexOf("sessionStorage.setItem(storageKey, JSON.stringify(draft))");
    const rpcAt = source.indexOf("supabase.rpc('mizan_record_payment'");
    expect(persistAt).toBeGreaterThanOrEqual(0);
    expect(rpcAt).toBeGreaterThan(persistAt);
    const recordPaymentStart = source.indexOf("const recordPayment=");
    const recordPaymentEnd = source.indexOf("const reviewPayment=", recordPaymentStart);
    const recordPayment = source.slice(recordPaymentStart, recordPaymentEnd);
    expect(source).toContain("pendingPaymentStorageKey(currentProject.id, profile.id)");
    expect(source).toContain("parsePendingPaymentDraft(raw)");
    expect(source).toContain("client_payment_id: draft.clientPaymentId");
    expect(source).toContain("setShowPaymentForm(true)");
    expect(source).toContain("disabled={paymentRetryLocked}");
    expect(recordPayment).toContain("clientPaymentId,");
    expect(recordPayment).toContain("existing.clientPaymentId !== clientPaymentId");
    const persistAt = recordPayment.indexOf("sessionStorage.setItem(storageKey, JSON.stringify(draft))");
    const rpcAt = recordPayment.indexOf("supabase.rpc('mizan_record_payment'");
    expect(persistAt).toBeGreaterThanOrEqual(0);
    expect(rpcAt).toBeGreaterThan(persistAt);
    expect(recordPayment).toContain("p_client_payment_id:clientPaymentId");
  });

  test("ambiguous failures retain the key; idempotency conflicts cannot silently release it", async () => {
    const helper = await Bun.file(new URL("../lib/payment-idempotency.ts", import.meta.url)).text();
    expect(helper).toContain("PAYMENT_IDEMPOTENCY_KEY_REUSED");
    expect(helper).toContain("PAYMENT_REFERENCE_REUSED");
    expect(helper).toContain('["22", "23"].includes(code.slice(0, 2))');
    expect(helper).toContain('["40000", "40001", "40002", "40P01"].includes(code)');
    expect(helper).toContain('code === "P0001"');
    expect(helper).toContain('code === "42501"');
    expect(helper).not.toContain('!value.code.startsWith("PGRST")');
  });
});
