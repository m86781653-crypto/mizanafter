// Structured legal print documents. Only code-owned tags/attributes/styles;
// all business values enter as text nodes, never parsed HTML.
type Attrs=Readonly<Record<string,string>>;
type Tag='header'|'div'|'strong'|'br'|'section'|'h1'|'h2'|'h3'|'small'|'span'|'bdi'|'p'|'table'|'thead'|'tbody'|'tr'|'th'|'td'|'footer';
export type PrintNode=string|{tag:Tag;attrs:Attrs;children:PrintNode[]};
export type LegalPrintDocument={title:string;style:string;body:PrintNode[]};
export function legalText(value:unknown):string {
  return String(value??'—').replace(/[٠-٩۰-۹]/g,d=>String(d.charCodeAt(0)&15));
}
export function el(tag:Tag,attrs:Attrs={},...children:PrintNode[]):PrintNode{return {tag,attrs,children};}
const escape=(s:string)=>s.replace(/[<>&"']/g,c=>({'<':'&lt;','>':'&gt;','&':'&amp;','"':'&quot;',"'":'&#39;'})[c]!);
function serialize(n:PrintNode):string{
  if(typeof n==='string')return escape(n);
  return '<'+n.tag+Object.entries(n.attrs).map(([k,v])=>' '+k+'="'+escape(v)+'"').join('')+'>'+n.children.map(serialize).join('')+(n.tag==='br'?'':'</'+n.tag+'>');
}
// Compatibility serializer for existing tests/consumers. The popup uses DOM only.
export function serializeLegalPrint(model:LegalPrintDocument):string{
  return '<!doctype html><html lang="ar" dir="rtl"><head><meta charset="utf-8"><title>'+escape(model.title)+'</title><style>'+model.style+'</style></head><body>'+model.body.map(serialize).join('')+'</body></html>';
}
export function renderLegalPrint(doc:Document,model:LegalPrintDocument):void{
  doc.documentElement.lang='ar';doc.documentElement.dir='rtl';doc.title=model.title;
  const style=doc.createElement('style');style.textContent=model.style;doc.head.append(style);
  function build(n:PrintNode):Node{
    if(typeof n==='string')return doc.createTextNode(n);
    const element=doc.createElement(n.tag);
    for(const [k,v] of Object.entries(n.attrs))element.setAttribute(k,v);
    element.append(...n.children.map(build));return element;
  }
  doc.body.replaceChildren(...model.body.map(build));
}
