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
    expect(openPayment).toContain("client_payment_id:crypto.randomUUID()");
    expect(source).toContain("p_client_payment_id:paymentForm.client_payment_id");
    expect(source).not.toContain("p_client_payment_id:crypto.randomUUID()");
  });
});
