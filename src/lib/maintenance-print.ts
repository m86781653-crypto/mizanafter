import type { WorkOrder } from '../types';
import { formatCurrency, formatDate, formatDateTime, workOrderPriorityLabels, workOrderStatusLabels, workOrderTypeLabels } from './utils';

export function renderMaintenanceMemo(order: WorkOrder, context: {
  project: string; district: string | null; target: string | null; diagnosis: string | null;
}) {
  const safe = (value: unknown) => String(value ?? '—')
    .replace(/[٠-٩۰-۹]/g, digit => String(digit.charCodeAt(0) & 15))
    .replace(/[<>&]/g, c => ({'<':'&lt;','>':'&gt;','&':'&amp;'}[c]!));
  const row = (label: string, value: unknown) => `<tr><th scope="row">${label}</th><td>${safe(value)}</td></tr>`;
  return `<!doctype html><html lang="ar" dir="rtl"><head><meta charset="utf-8"><title>مذكرة صيانة ${safe(order.work_order_number)}</title>
  <style>@page{size:A4 portrait;margin:12mm}body{font:12px Tahoma,Arial,sans-serif;color:#17232b}
  header,.signatures{display:flex;justify-content:space-between;gap:12px}
  h1{font-size:19px;text-align:center;border:2px solid #234454;padding:10px}h2{font-size:14px;margin:16px 0 5px}
  table{width:100%;border-collapse:collapse}th,td,.safety,.signatures>div{border:1px solid #b5c5cd;padding:7px;text-align:right}
  th{background:#eef4f7;width:35%}.signatures>div{flex:1;min-height:40px}.check{white-space:nowrap}
  @media print{.no-print{display:none}tr,.safety,.signatures{break-inside:avoid}}</style></head><body>
  <header><strong>هيئة مياه الريف — محافظة تعز</strong><div>${safe(context.project)}<br>المديرية · ${safe(context.district)}</div></header>
  <h1>مذكرة أمر صيانة ميداني <span lang="en" dir="ltr">(Maintenance Work Order)</span></h1>
  <p>الإصدار ${safe(order.memo_version ?? 1)} · ${safe(formatDateTime(order.memo_issued_at))}</p>
  <table><tbody>
  ${row('رقم الأمر',order.work_order_number)}${row('النوع',workOrderTypeLabels[order.type] ?? 'غير محدد')}
  ${row('الأولوية',workOrderPriorityLabels[order.priority] ?? 'غير محددة')}${row('الحالة',workOrderStatusLabels[order.status] ?? 'غير محددة')}
  ${row('الأصل المتضرر ورمزه',context.target)}${row('المنفذ المكلّف',order.assigned_to)}
  ${row('التاريخ المجدول',formatDate(order.scheduled_date))}
  </tbody></table>
  <h2>تشخيص العطل ونطاق العمل والسلامة (HSE)</h2><section class="safety">
  <p>التشخيص · ${safe(context.diagnosis)}</p><p>نطاق العمل · ${safe(order.description)}</p>
  <p class="check">[ ] عُزلت مصادر الطاقة والضغط</p><p class="check">[ ] فُحص الموقع ومعدات الوقاية</p><p class="check">[ ] أُبلغ فريق التشغيل قبل العمل</p></section>
  <h2>التنفيذ الميداني وقطع الغيار</h2><table><tbody>
  ${row('الأعمال المنفذة',order.notes)}${row('مدة التوقف الفعلية بالساعات',order.downtime_hours)}
  ${row('قطع الغيار والمواد',order.parts_used)}${row('التكلفة',formatCurrency(order.cost))}
  </tbody></table><p>[ ] تم اختبار التشغيل &nbsp; [ ] لا يوجد تسرب/اهتزاز &nbsp; [ ] عادت الخدمة للمستفيدين</p>
  <footer class="signatures"><div>المنفذ / الفني</div><div>مشرف التشغيل والصيانة</div><div>اعتماد مدير المشروع</div></footer>
  </body></html>`;
}
