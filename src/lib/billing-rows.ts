import type { Invoice } from '../types';

export function isCollectible(invoice: Pick<Invoice, 'status' | 'balance'>): boolean {
  return ['unpaid', 'partial', 'overdue'].includes(invoice.status) && Number(invoice.balance) > 0;
}

type Charge = Pick<Invoice, 'customer_id' | 'status' | 'grand_total' | 'previous_balance' | 'amount_paid'>;

// Input is ordered by issue_date, created_at, id (ascending, nulls last).
// Include the opening arrears once per customer, even across PostgREST pages.
export function billingOutstanding(invoices: readonly Charge[]): number {
  const balances = new Map<string, number>();
  for (const invoice of invoices) {
    if (invoice.status === 'void') continue;
    const previous = Number(invoice.previous_balance ?? 0);
    const movement = Number(invoice.grand_total ?? 0) - previous - Number(invoice.amount_paid ?? 0);
    const opening = balances.get(invoice.customer_id) ?? previous;
    balances.set(invoice.customer_id, opening + movement);
  }
  let total = 0;
  for (const balance of balances.values()) total += Math.max(balance, 0);
  return total;
}

type BillingPageResult<T> = { data: T[] | null; error: unknown; count: number | null };

export async function loadBillingRows<T>(
  query: (from: number, to: number) => PromiseLike<BillingPageResult<T>>,
  isCurrent: () => boolean,
): Promise<T[]> {
  const rows: T[] = [];
  const pageSize = 500;
  while (isCurrent()) {
    const { data, error, count } = await query(rows.length, rows.length + pageSize - 1);
    if (error) throw error;
    if (!data || count == null || (!data.length && rows.length < count)) {
      throw new Error('تعذر تحميل جميع سجلات الفوترة.');
    }
    rows.push(...data);
    if (rows.length >= count) break;
  }
  return rows;
}
