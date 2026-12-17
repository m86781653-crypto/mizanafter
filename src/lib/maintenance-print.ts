import type {WorkOrder} from '../types';
import {formatCurrency,formatDate,formatDateTime,workOrderPriorityLabels,workOrderStatusLabels,workOrderTypeLabels} from './utils';
import {el,legalText as text,serializeLegalPrint,renderLegalPrint,type LegalPrintDocument,type PrintNode} from './legal-print';
type Context={project:string;district:string|null;target:string|null;diagnosis:string|null};
const STYLE="@page{size:A4 portrait;margin:12mm}body{font:12px 'Cairo Variable','Noto Sans Arabic','DejaVu Sans','Segoe UI',system-ui,sans-serif;color:#17232b}\n  header,.signatures{display:flex;justify-content:space-between;gap:12px}\n  h1{font-size:19px;text-align:center;border:2px solid #234454;padding:10px}h2{font-size:14px;margin:16px 0 5px}\n  table{width:100%;border-collapse:collapse}thead{display:table-header-group}tr{break-inside:avoid}th,td,.safety,.signatures>div{border:1px solid #b5c5cd;padding:7px;text-align:right}\n  th{background:#eef4f7;width:35%}.signatures>div{flex:1;min-height:40px}.check{white-space:nowrap}\n  @media print{.no-print{display:none}tr,.safety,.signatures{break-inside:avoid}}";
function memoModel(order:WorkOrder,context:Context):LegalPrintDocument{
  const row=(label:string,value:unknown)=>el('tr',{},el('th',{scope:'row'},label),el('td',{},text(value)));
  const table=(...rows:PrintNode[])=>el('table',{},el('tbody',{},...rows));
  return {title:'مذكرة صيانة '+text(order.work_order_number),style:STYLE,body:[
    el('header',{},el('strong',{},'هيئة مياه الريف — محافظة تعز'),el('div',{},text(context.project),el('br'),'المديرية · '+text(context.district))),
    el('h1',{},'مذكرة أمر صيانة ميداني ',el('span',{lang:'en',dir:'ltr'},'(Maintenance Work Order)')),
    el('p',{},'الإصدار '+text(order.memo_version)+' · '+text(formatDateTime(order.memo_issued_at))),
    table(row('رقم الأمر',order.work_order_number),row('النوع',workOrderTypeLabels[order.type]??'غير محدد'),
      row('الأولوية',workOrderPriorityLabels[order.priority]??'غير محددة'),row('الحالة',workOrderStatusLabels[order.status]??'غير محددة'),
      row('الأصل المتضرر ورمزه',context.target),row('المنفذ المكلّف',order.assigned_to),row('التاريخ المجدول',formatDate(order.scheduled_date))),
    el('h2',{},'تشخيص العطل ونطاق العمل والسلامة (HSE)'),el('section',{class:'safety'},
      el('p',{},'التشخيص · '+text(context.diagnosis)),el('p',{},'نطاق العمل · '+text(order.description)),
      ...['[ ] عُزلت مصادر الطاقة والضغط','[ ] فُحص الموقع ومعدات الوقاية','[ ] أُبلغ فريق التشغيل قبل العمل'].map(s=>el('p',{class:'check'},s))),
    el('h2',{},'التنفيذ الميداني وقطع الغيار'),table(row('الأعمال المنفذة',order.notes),row('مدة التوقف الفعلية بالساعات',order.downtime_hours),
      row('قطع الغيار والمواد',order.parts_used),row('التكلفة',formatCurrency(order.cost))),
    el('p',{},'[ ] تم اختبار التشغيل   [ ] لا يوجد تسرب/اهتزاز   [ ] عادت الخدمة للمستفيدين'),
    el('footer',{class:'signatures'},...['المنفذ / الفني','مشرف التشغيل والصيانة','اعتماد مدير المشروع'].map(s=>el('div',{},s)))
  ]};
}
export function renderMaintenanceMemo(order:WorkOrder,context:Context):string{return serializeLegalPrint(memoModel(order,context));}
export function renderMaintenanceMemoDocument(doc:Document,order:WorkOrder,context:Context):void{renderLegalPrint(doc,memoModel(order,context));}
