import { customerTypeLabels, formatCurrency, formatDate, formatNumber } from './utils';
import type { Invoice } from '../types';

function escapeHtml(value: unknown): string {
  return String(value ?? '—').replace(/[٠-٩۰-۹]/g, digit => String(digit.charCodeAt(0) & 15)).replace(/[<>&"']/g, c => ({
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
    const details = segment.tier_lines.map(line => `<tr><td>${line.to_m3 == null
      ? `أكثر من ${number(line.from_m3)} م³`
      : `من ${number(line.from_m3)} إلى ${number(line.to_m3)} م³`}</td><td>${number(line.quantity_m3)}</td><td>${number(line.price_per_m3)}</td><td>${number(line.amount)}</td></tr>`).join('');
    return `<h3>${text(segment.tariff_name)} · الإصدار ${text(segment.tariff_version)} · ${text(segment.start_date)} إلى ${text(segment.end_date)}</h3>
      <table><thead><tr><th>البند</th><th>الكمية (م³)</th><th>السعر (ر.ي/م³)</th><th>القيمة قبل التقريب (ر.ي)</th></tr></thead>
      <tbody><tr><td>التعرفة الأساسية</td><td>${number(segment.included_m3)}</td><td>${number(segment.base_price_per_m3)}</td><td>${number(segment.included_m3 * (segment.base_price_per_m3 ?? 0))}</td></tr>${details}</tbody></table>
      ${segment.allowance_m3 == null ? '' : `<p>الحد الأساسي للفترة ${number(segment.allowance_m3)} م³ · ${number(segment.days)} من ${number(segment.reference_period_days)} يومًا مرجعيًا</p>`}
      <p>الاستهلاك بعد التقريب ${amount(segment.base_fee + segment.tiered_fee)} · الرسوم الثابتة ${amount(segment.fixed_fee)}</p>`;
  }).join('');
  return `<!doctype html><html lang="ar" dir="rtl"><head><meta charset="utf-8"><title>فاتورة مياه ${text(invoice.invoice_number)}</title>
  <style>
  @page{size:A4 portrait;margin:0}
  *{box-sizing:border-box}
  body{font:12px Tahoma,Arial,sans-serif;color:#14232d;margin:13mm}
  header{display:flex;justify-content:space-between;gap:16px;border-bottom:2px solid #164e63;padding-bottom:12px}
  .brand{display:flex;align-items:center;gap:8px;color:#164e63;font-weight:bold}
  .project{text-align:left}
  .title{border:2px solid #164e63;text-align:center;padding:10px;margin:12px 0;break-inside:avoid}
  .title h1{margin:0 0 6px}
  .metadata{display:flex;justify-content:center;gap:14px;flex-wrap:wrap}
  h2,h3{margin:12px 0 6px;break-after:avoid}
  table{width:100%;border-collapse:collapse}thead{display:table-header-group}tr{break-inside:avoid}
  th,td{border:1px solid #d5e0e6;padding:6px;text-align:right}
  th{background:#f1f6f8}.notice{padding:8px;border:1px solid #a66b21}footer{border-top:1px solid #d5e0e6;margin-top:14px;padding-top:8px}
  @media print{body{print-color-adjust:exact;-webkit-print-color-adjust:exact}}
  </style></head><body>
  <header>
    <div><div class="brand">${logo} MIZAN AI</div><strong>هيئة مياه الريف — محافظة تعز</strong></div>
    <div class="project"><strong>${text(issuer?.project)}</strong><br>${text(issuer?.district)}</div>
  </header>
  <section class="title">
    <h1>فاتورة استهلاك مياه <small lang="en" dir="ltr">(Water Consumption Invoice)</small></h1>
    <div class="metadata">
      <span>رقم الفاتورة <bdi dir="ltr">${text(invoice.invoice_number)}</bdi></span>
      <span>الإصدار <bdi dir="ltr">${text(formatDate(invoice.issue_date))}</bdi></span>
      <span>الاستحقاق <bdi dir="ltr">${text(snapshot?.due_date ?? invoice.due_date)}</bdi></span>
      <span>فترة القراءة <bdi dir="ltr">${text(invoice.billing_period_start)}</bdi> إلى <bdi dir="ltr">${text(invoice.billing_period_end)}</bdi></span>
    </div>
  </section>
  ${snapshot ? '' : '<p class="notice">فاتورة سابقة لحفظ اللقطة التاريخية. تظهر الحقول المحفوظة في الفاتورة فقط، وتُترك الهوية وتفاصيل الشرائح غير الموثقة فارغة.</p>'}
  <h2>المشترك والعداد</h2><table><tbody>
  ${row('الاسم', customer?.name)}${row('رقم المشترك', customer?.number)}
  ${row('التصنيف', customer?.classification ? customerTypeLabels[customer.classification] ?? customer.classification : null)}
  ${row('أفراد الأسرة عند الإصدار', customer?.household_members)}${row('العنوان / العزلة', customer?.address)}
  ${row('رقم العداد التشغيلي', meter?.operational_number)}${row('الرقم التسلسلي الفيزيائي', meter?.physical_serial)}
  ${row('القراءة السابقة',number(invoice.previous_reading))}${row('القراءة الحالية',number(invoice.current_reading))}
  ${row('أيام القراءة',number(invoice.billing_days))}${row('صافي الاستهلاك (م³)',number(invoice.consumption_m3))}
  </tbody></table>
  ${tierRows ? `<h2>تفصيل التعرفة والشرائح</h2>${tierRows}` : ''}
  <h2>المبالغ</h2><table><tbody>
  ${row('الرسوم الثابتة',formatCurrency(invoice.fixed_fee))}${row('رسوم الاستهلاك',formatCurrency(invoice.consumption_fee))}
  ${row('استحقاق الفترة',formatCurrency(invoice.total_amount))}${row('المتأخرات السابقة',formatCurrency(invoice.previous_balance))}
  ${row('إجمالي الفاتورة',formatCurrency(invoice.grand_total))}${row('المدفوع حتى الآن',formatCurrency(invoice.amount_paid))}
  ${row('الرصيد المتبقي',formatCurrency(invoice.balance))}
  </tbody></table><footer><strong>التواصل والاعتراض</strong>
  <p>قدّم رقم الفاتورة والقراءة محل الاعتراض إلى إدارة المشروع.</p>
  <div>${[issuer?.authority,issuer?.organization,issuer?.phone,issuer?.email,issuer?.address].filter(Boolean).map(text).join(' · ') || 'بيانات التواصل غير محفوظة في هذه الفاتورة.'}</div>
  </footer></body></html>`;
}
