// Report-only print model: data is never parsed as HTML or script.
export type PrintRow = readonly string[];
export type PrintSection = {
  title: string;
  headers?: readonly string[];
  rows: readonly PrintRow[];
  emptyMessage?: string;
  note?: string;
};
export type ReportPrintModel = {
  title: string;
  project: string;
  period: string;
  issuedAt: string;
  source: string;
  closureId: string | null;
  observedAt: string;
  cards: readonly (readonly [string, string])[];
  sections: readonly PrintSection[];
};

const REPORT_PRINT_STYLE = `@page{size:A4;margin:14mm}
body{font-family:'Cairo Variable','Noto Sans Arabic','DejaVu Sans','Segoe UI',system-ui,sans-serif;color:#17202a;line-height:1.6;font-size:12px}
h1{font-size:20px;margin:0 0 4px}h2{font-size:15px;margin:18px 0 8px;border-bottom:1px solid #ddd;padding-bottom:5px;break-after:avoid}
.meta{color:#667085;margin-bottom:18px}.grid{display:grid;grid-template-columns:repeat(3,1fr);gap:8px}
.card{border:1px solid #ddd;padding:9px;break-inside:avoid}.label{color:#667085;font-size:10px}.value{font-size:16px;font-weight:700}
table{width:100%;border-collapse:collapse;margin-top:8px;table-layout:fixed}
table:has(thead){font-size:11px}
table:has(thead) :is(th,td){padding:4px}
thead{display:table-header-group}
tr{break-inside:avoid}th,td{border:1px solid #ddd;padding:6px;text-align:right;overflow-wrap:anywhere}th{background:#f5f5f5}
.footer{margin-top:22px;color:#667085;font-size:10px}`;

export function printText(value: unknown): string {
  return typeof value === 'string' && value.trim() ? value : '—';
}

export function renderReportPrint(doc: Document, model: ReportPrintModel): void {
  doc.documentElement.lang = 'ar';
  doc.documentElement.dir = 'rtl';
  doc.title = model.project + ' - ' + model.title;
  const style = doc.createElement('style');
  style.textContent = REPORT_PRINT_STYLE;
  doc.head.append(style);
  const node = <K extends keyof HTMLElementTagNameMap>(tag: K, text?: string, className?: string): HTMLElementTagNameMap[K] => {
    const element = doc.createElement(tag);
    if (text !== undefined) element.textContent = text;
    if (className) element.className = className;
    return element;
  };
  const meta = node('div', undefined, 'meta');
  meta.append(node('p', 'هيئة مياه الريف — محافظة تعز'), node('p', 'المشروع: ' + model.project),
    node('p', 'الفترة: ' + model.period), node('p', 'تاريخ الإصدار: ' + model.issuedAt),
    node('p', model.source), node('p', 'وقت الملاحظة: ' + model.observedAt));
  if (model.closureId) meta.append(node('p', 'مرجع الإقفال: ' + model.closureId));
  const cards = node('div', undefined, 'grid');
  for (const [label, value] of model.cards) {
    const card = node('div', undefined, 'card');
    card.append(node('div', label, 'label'), node('div', value, 'value'));
    cards.append(card);
  }
  const content = doc.createDocumentFragment();
  content.append(node('h1', model.title), meta, cards);
  for (const section of model.sections) {
    const table = node('table');
    if (section.headers) {
      const row = node('tr');
      for (const heading of section.headers) {
        const cell = node('th', heading);
        cell.scope = 'col';
        row.append(cell);
      }
      const head = node('thead');
      head.append(row);
      table.append(head);
    }
    const body = node('tbody');
    for (const values of section.rows) {
      const row = node('tr');
      values.forEach((value, index) => {
        if (!section.headers && index === 0) {
          const cell = node('th', value);
          cell.scope = 'row';
          row.append(cell);
        } else {
          row.append(node('td', value));
        }
      });
      body.append(row);
    }
    if (!section.rows.length && section.emptyMessage) {
      const row = node('tr');
      const cell = node('td', section.emptyMessage);
      cell.colSpan = section.headers?.length ?? 2;
      row.append(cell);
      body.append(row);
    }
    table.append(body);
    content.append(node('h2', section.title), table);
    if (section.note) content.append(node('p', section.note, 'footer'));
  }
  content.append(node('div', 'تم إنشاء التقرير من MIZAN AI — ' + model.source, 'footer'));
  doc.body.replaceChildren(content);
}
