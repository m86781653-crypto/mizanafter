import { customerTypeLabels, formatCurrency, formatDate, formatNumber } from './utils';
import type { Invoice } from '../types';

function escapeHtml(value: unknown): string {
  return String(value ?? '—').replace(/[<>&"']/g, c => ({
    '<': '&lt;', '>': '&gt;', '&': '&amp;', '"': '&quot;', "'": '&#39;',
  })[c]!);
}

export function renderInvoicePrint(invoice: Invoice, logo: string): string {
  const snapshot = invoice.print_identity_snapshot;
  const issuer = snapshot?.issuer_snapshot;
  const customer = snapshot?.customer_snapshot;
  const meter = snapshot?.meter_snapshot;
  const text = escapeHtml;
  const amount = (n: number) => text(formatCurrency(n));
  const number = (n: number | null | undefined) => text(formatNumber(n));
  const row = (label: string, value: unknown) => `<tr><th scope="row">${label}</th><td>${text(value)}</td></tr>`;
  const tierRows = (snapshot?.tariff_snapshot ?? []).map(segment => {
    const details = segment.tier_lines.map(line => `<tr><td>شريحة ${number(line.from_m3)} – ${number(line.to_m3)}</td><td>${number(line.quantity_m3)}</td><td>${number(line.price_per_m3)}</td><td>${number(line.amount)}</td></tr>`).join('');
    return `<h3>${text(segment.tariff_name)} · الإصدار ${text(segment.tariff_version)} · ${text(segment.start_date)} إلى ${text(segment.end_date)}</h3>
      <table><thead><tr><th>البند</th><th>الكمية (م³)</th><th>السعر (ر.ي/م³)</th><th>القيمة قبل التقريب (ر.ي)</th></tr></thead>
      <tbody><tr><td>التعرفة الأساسية</td><td>${number(segment.included_m3)}</td><td>${number(segment.base_price_per_m3)}</td><td>${number(segment.included_m3 * (segment.base_price_per_m3 ?? 0))}</td></tr>${details}</tbody></table>
      <p>الاستهلاك بعد التقريب ${amount(segment.base_fee + segment.tiered_fee)} · الرسوم الثابتة ${amount(segment.fixed_fee)}</p>`;
  }).join('');
  return `<!doctype html><html lang="ar" dir="rtl"><head><meta charset="utf-8"><title>فاتورة مياه ${text(invoice.invoice_number)}</title>
  <style>@page{size:A4 portrait;margin:13mm}*{box-sizing:border-box}body{font:12px Tahoma,Arial,sans-serif;color:#14232d;margin:0}
  header{display:flex;justify-content:space-between;gap:16px;border-bottom:2px solid #164e63;padding-bottom:12px}
  .brand{display:flex;align-items:center;gap:8px;color:#164e63;font-weight:bold}h1,h2,h3{margin:12px 0 6px}
  table{width:100%;border-collapse:collapse}thead{display:table-header-group}tr{break-inside:avoid}th,td{border:1px solid #d5e0e6;padding:6px;text-align:right}
  th{background:#f1f6f8}.notice{padding:8px;border:1px solid #a66b21}footer{border-top:1px solid #d5e0e6;margin-top:14px;padding-top:8px}</style></head><body>
  <header><div><div class="brand">${logo} MIZAN AI</div><h1>فاتورة مياه</h1>${text(issuer?.authority)}<br>${text(issuer?.project)}</div>
  <div>رقم الفاتورة ${text(invoice.invoice_number)}<br>الإصدار ${text(formatDate(invoice.issue_date))}<br>الاستحقاق ${text(snapshot?.due_date ?? invoice.due_date)}</div></header>
  ${snapshot ? '' : '<p class="notice">فاتورة سابقة لحفظ اللقطة التاريخية. تظهر الحقول المحفوظة في الفاتورة فقط، وتُترك الهوية وتفاصيل الشرائح غير الموثقة فارغة.</p>'}
  <h2>المشترك والعداد</h2><table><tbody>
  ${row('الاسم', customer?.name)}${row('رقم المشترك', customer?.number)}
  ${row('التصنيف', customer?.classification ? customerTypeLabels[customer.classification] ?? customer.classification : null)}
  ${row('أفراد الأسرة عند الإصدار', customer?.household_members)}
  ${row('رقم العداد التشغيلي', meter?.operational_number)}${row('الرقم التسلسلي الفيزيائي', meter?.physical_serial)}
  </tbody></table>
  <h2>فترة الفوترة</h2><p>${text(invoice.billing_period_start)} إلى ${text(invoice.billing_period_end)} · الاستهلاك ${number(invoice.consumption_m3)} م³</p>
  ${tierRows ? `<h2>تفصيل التعرفة والشرائح</h2>${tierRows}` : ''}
  <h2>المبالغ</h2><table><tbody>
  ${row('الرسوم الثابتة',formatCurrency(invoice.fixed_fee))}${row('رسوم الاستهلاك',formatCurrency(invoice.consumption_fee))}
  ${row('استحقاق الفترة',formatCurrency(invoice.total_amount))}${row('المتأخرات السابقة',formatCurrency(invoice.previous_balance))}
  ${row('إجمالي الفاتورة',formatCurrency(invoice.grand_total))}${row('المدفوع حتى الآن',formatCurrency(invoice.amount_paid))}
  ${row('الرصيد المتبقي',formatCurrency(invoice.balance))}
  </tbody></table><footer><strong>التواصل والاعتراض</strong>
  <p>قدّم رقم الفاتورة والقراءة محل الاعتراض إلى إدارة المشروع.</p>
  <div>${[issuer?.organization,issuer?.phone,issuer?.email,issuer?.address].filter(Boolean).map(text).join(' · ') || 'بيانات التواصل غير محفوظة في هذه الفاتورة.'}</div>
  </footer></body></html>`;
}
