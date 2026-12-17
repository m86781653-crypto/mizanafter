import { customerClassification, formatCurrency, formatDate, formatNumber } from './utils';
import type { Invoice } from '../types';
import {el,legalText as text,serializeLegalPrint,renderLegalPrint,type LegalPrintDocument,type PrintNode} from './legal-print';
const STYLE="\n  @page{size:A4 portrait;margin:0}\n  *{box-sizing:border-box}\n  body{font:12px 'Cairo Variable','Noto Sans Arabic','DejaVu Sans','Segoe UI',system-ui,sans-serif;color:#14232d;margin:13mm}\n  header{display:flex;justify-content:space-between;gap:16px;border-bottom:2px solid #164e63;padding-bottom:12px}\n  .brand{display:flex;align-items:center;gap:8px;color:#164e63;font-weight:bold}\n  .project{text-align:left}\n  .title{border:2px solid #164e63;text-align:center;padding:10px;margin:12px 0;break-inside:avoid}\n  .title h1{margin:0 0 6px}\n  .metadata{display:flex;justify-content:center;gap:14px;flex-wrap:wrap}\n  h2,h3{margin:12px 0 6px;break-after:avoid}\n  table{width:100%;border-collapse:collapse}thead{display:table-header-group}tr{break-inside:avoid}\n  th,td{border:1px solid #d5e0e6;padding:6px;text-align:right}\n  th{background:#f1f6f8}.notice{padding:8px;border:1px solid #a66b21}footer{border-top:1px solid #d5e0e6;margin-top:14px;padding-top:8px}\n  @media print{body{print-color-adjust:exact;-webkit-print-color-adjust:exact}}\n  ";
function invoiceModel(invoice:Invoice):LegalPrintDocument{
  const snapshot=invoice.print_identity_snapshot;
  const issuer=snapshot?.issuer_snapshot, customer=snapshot?.customer_snapshot,meter=snapshot?.meter_snapshot;
  const amount=(n:number)=>text(formatCurrency(n)),number=(n:number|null|undefined)=>text(formatNumber(n));
  const row=(label:string,value:unknown)=>el('tr',{},el('th',{scope:'row'},label),el('td',{},text(value)));
  const table=(...rows:PrintNode[])=>el('table',{},el('tbody',{},...rows));
  // Only tier lines store pre-round amounts. The snapshot stores base_fee after rounding.
  const tierRows=(snapshot?.tariff_snapshot??[]).flatMap(segment=>{
    const tierLine=(...cells:string[])=>el('tr',{},...cells.map(c=>el('td',{},c)));
    return [
      el('h3',{},text(segment.tariff_name)+' · الإصدار '+text(segment.tariff_version)+' · '+text(segment.start_date)+' إلى '+text(segment.end_date)),
      el('table',{},el('thead',{},el('tr',{},...['البند','الكمية (م³)','السعر (ر.ي/م³)','القيمة قبل التقريب (ر.ي)'].map(h=>el('th',{},h)))),
        el('tbody',{},tierLine('التعرفة الأساسية',number(segment.included_m3),number(segment.base_price_per_m3),'غير محفوظة قبل التقريب'),
        ...segment.tier_lines.map(line=>tierLine(line.to_m3==null?'أكثر من '+number(line.from_m3)+' م³':'من '+number(line.from_m3)+' إلى '+number(line.to_m3)+' م³',number(line.quantity_m3),number(line.price_per_m3),number(line.amount))))),
      ...(segment.allowance_m3==null?[]:[el('p',{},'الحد الأساسي للفترة '+number(segment.allowance_m3)+' م³ · '+number(segment.days)+' من '+number(segment.reference_period_days)+' يومًا مرجعيًا')]),
      el('p',{},'بعد التقريب · التعرفة الأساسية '+amount(segment.base_fee)+' · الشرائح '+amount(segment.tiered_fee)+' · الرسوم الثابتة '+amount(segment.fixed_fee))
    ];
  });
  const bdi=(v:unknown)=>el('bdi',{dir:'ltr'},text(v));
  return {title:'فاتورة مياه '+text(invoice.invoice_number),style:STYLE,body:[
    el('header',{},el('div',{},el('div',{class:'brand'},'MIZAN AI'),el('strong',{},'هيئة مياه الريف — محافظة تعز')),
      el('div',{class:'project'},el('strong',{},text(issuer?.project)),el('br'),text(issuer?.district))),
    el('section',{class:'title'},el('h1',{},'فاتورة استهلاك مياه ',el('small',{lang:'en',dir:'ltr'},'(Water Consumption Invoice)')),
      el('div',{class:'metadata'},el('span',{},'رقم الفاتورة ',bdi(invoice.invoice_number)),el('span',{},'الإصدار ',bdi(formatDate(invoice.issue_date))),
        el('span',{},'الاستحقاق ',bdi(snapshot?.due_date??invoice.due_date)),el('span',{},'فترة القراءة ',bdi(invoice.billing_period_start),' إلى ',bdi(invoice.billing_period_end)))),
    ...(snapshot?[]:[el('p',{class:'notice'},'فاتورة سابقة لحفظ اللقطة التاريخية. تظهر الحقول المحفوظة في الفاتورة فقط، وتُترك الهوية وتفاصيل الشرائح غير الموثقة فارغة.')]),
    el('h2',{},'المشترك والعداد'),table(row('الاسم',customer?.name),row('رقم المشترك',customer?.number),
      row('التصنيف',customerClassification(customer?.classification)),row('أفراد الأسرة عند الإصدار',customer?.household_members),row('العنوان / العزلة',customer?.address),
      row('رقم العداد التشغيلي',meter?.operational_number),row('الرقم التسلسلي الفيزيائي',meter?.physical_serial),
      row('القراءة السابقة',number(invoice.previous_reading)),row('القراءة الحالية',number(invoice.current_reading)),row('أيام القراءة',number(invoice.billing_days)),row('صافي الاستهلاك (م³)',number(invoice.consumption_m3))),
    ...(tierRows.length?[el('h2',{},'تفصيل التعرفة والشرائح'),...tierRows]:[]),
    el('h2',{},'المبالغ'),table(row('الرسوم الثابتة',formatCurrency(invoice.fixed_fee)),row('رسوم الاستهلاك',formatCurrency(invoice.consumption_fee)),
      row('استحقاق الفترة',formatCurrency(invoice.total_amount)),row('المتأخرات السابقة',formatCurrency(invoice.previous_balance)),row('إجمالي الفاتورة',formatCurrency(invoice.grand_total)),
      row('المدفوع حتى الآن',formatCurrency(invoice.amount_paid)),row('الرصيد المتبقي',formatCurrency(invoice.balance))),
    el('footer',{},el('strong',{},'التواصل والاعتراض'),el('p',{},'قدّم رقم الفاتورة والقراءة محل الاعتراض إلى إدارة المشروع.'),
      el('div',{},[issuer?.authority,issuer?.organization,issuer?.phone,issuer?.email,issuer?.address].filter(Boolean).map(text).join(' · ')||'بيانات التواصل غير محفوظة في هذه الفاتورة.'))
  ]};
}
// The legacy logo argument is deliberately not interpreted as markup.
export function renderInvoicePrint(...[invoice]: [Invoice, string?]): string {
  return serializeLegalPrint(invoiceModel(invoice));
}
export function renderInvoicePrintDocument(doc:Document,invoice:Invoice):void{renderLegalPrint(doc,invoiceModel(invoice));}
