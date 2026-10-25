export interface PendingPaymentDraft {
  version: 1;
  projectId: string;
  actorId: string;
  invoiceId: string;
  amount: string;
  paymentMethod: string;
  referenceNumber: string;
  clientPaymentId: string;
  createdAt: number;
}

const UUID_PATTERN = /^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;

export function pendingPaymentStorageKey(projectId: string, actorId: string): string {
  return `mizan:pending-payment:v1:${encodeURIComponent(projectId)}:${encodeURIComponent(actorId)}`;
}

export function parsePendingPaymentDraft(raw: string | null): PendingPaymentDraft | null {
  if (!raw) return null;
  try {
    const value: unknown = JSON.parse(raw);
    if (!value || typeof value !== "object") return null;
    const draft = value as Partial<PendingPaymentDraft>;
    if (
      draft.version !== 1 ||
      typeof draft.projectId !== "string" || !draft.projectId ||
      typeof draft.actorId !== "string" || !draft.actorId ||
      typeof draft.invoiceId !== "string" || !draft.invoiceId ||
      typeof draft.amount !== "string" ||
      typeof draft.paymentMethod !== "string" || !draft.paymentMethod ||
      typeof draft.referenceNumber !== "string" ||
      typeof draft.clientPaymentId !== "string" || !UUID_PATTERN.test(draft.clientPaymentId) ||
      typeof draft.createdAt !== "number" || !Number.isFinite(draft.createdAt)
    ) return null;
    return draft as PendingPaymentDraft;
  } catch {
    return null;
  }
}

export function isDefinitivePaymentRejection(error: unknown): boolean {
  if (!error || typeof error !== "object") return false;
  const value = error as { code?: unknown; message?: unknown };
  const message = typeof value.message === "string" ? value.message : "";
  if (
    message.includes("PAYMENT_IDEMPOTENCY_KEY_REUSED") ||
    message.includes("PAYMENT_REFERENCE_REUSED")
  ) return false;
  // Only allow known SQLSTATE classes whose transaction outcome is definitive.
  // Connection failures (08), server shutdowns (57), internal errors (XX), PostgREST
  // transport errors, and unknown codes stay ambiguous so the key is retained.
  const code = value.code;
  if (typeof code !== "string" || !/^[0-9A-Z]{5}$/.test(code) || code.startsWith("PGRST")) return false;
  return code === "P0001" ||
    code === "42501" ||
    ["22", "23"].includes(code.slice(0, 2)) ||
    ["40000", "40001", "40002", "40P01"].includes(code);
}
