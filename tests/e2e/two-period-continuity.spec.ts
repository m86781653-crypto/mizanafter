// Separate continuation test: two historical periods closed through the real UI.
// Measurements use original synthetic images and real governed Edge; no API mocking.
import { randomUUID,createHash } from 'node:crypto';
import { readFile } from 'node:fs/promises';
import { expect,test,type APIRequestContext,type Page } from '@playwright/test';
import { getYemenBusinessDate } from '../../src/lib/report-utils';
const root=process.env.MIZAN_CLOSURE_SUPABASE_URL!;
const key=process.env.MIZAN_CLOSURE_SUPABASE_ANON_KEY!;
const project='00000000-0000-4000-8000-000000007803';
const meter='00000000-0000-4000-8000-000000007811';
const pump='00000000-0000-4000-8000-000000007809';
const password='Section6IsolatedOnly#2026';
const day=(d:string,n:number)=>new Date(Date.parse(d)+n*86400000).toISOString().slice(0,10);
async function session(request:APIRequestContext,actor:string){
 const res=await request.post(root+'/auth/v1/token?grant_type=password',{headers:{apikey:key},data:{email:'section6-'+actor+'@test.invalid',password}});
 expect(res.ok(),'isolated sign-in: '+actor).toBe(true);
 return {apikey:key,Authorization:'Bearer '+(await res.json()).access_token};
}
async function login(page:Page,actor:string){
 await page.goto('/');
 await page.locator('input[type="email"]').fill('section6-'+actor+'@test.invalid');
 await page.locator('input[type="password"]').fill(password);
 await page.getByRole('button',{name:'تسجيل الدخول'}).click();
 await page.getByRole('button',{name:'التقارير والتحليلات',exact:true}).click();
}
test('two consecutive UI closures preserve carried debt and work orders and central certified results',async({page,browser,request})=>{
 expect(['127.0.0.1','localhost','[::1]']).toContain(new URL(root).hostname);
 const [manager,reader,collector,central]=await Promise.all(['manager','reader','collector','central'].map(a=>session(request,a)));
 async function rpc(headers:Record<string,string>,name:string,data:Record<string,unknown>){
  const r=await request.post(root+'/rest/v1/rpc/'+name,{headers,data});
  expect(r.ok(),name+' HTTP '+r.status()).toBe(true);return r.json();
 }
 async function get(headers:Record<string,string>,path:string){
  const r=await request.get(root+'/rest/v1/'+path,{headers});expect(r.ok(),path.split('?')[0]+' HTTP '+r.status()).toBe(true);return r.json();
 }
 const today=getYemenBusinessDate(), first=day(today,-2),second=day(today,-1);
 const historical=(start:string)=>rpc(manager,'mizan_get_project_period_closure',{p_project_id:project,p_period_start:start});
 const report=(headers:Record<string,string>,start:string,end:string,name='mizan_governed_report')=>rpc(headers,name,{p_project_id:project,p_period_start:start,p_period_end:end});
 async function capture(date:string,value:number,file:string){
  const [m]=await get(reader,'meters?id=eq.'+meter+'&project_id=eq.'+project+'&select=id,customer_id,subscriber_capture_revision,customers!fk_meters_project_customer!inner(subscriber_capture_revision)');
  const id=randomUUID(),image=await readFile('tests/fixtures/'+file);
  const uploaded=await request.post(root+'/storage/v1/object/meter-readings/'+project+'/'+meter+'/'+id+'.png',{headers:{...reader,'Content-Type':'image/png'},data:image});expect(uploaded.ok()).toBe(true);
  const r=await request.post(root+'/functions/v1/mizan-subscriber-capture',{headers:reader,data:{evidence_sha256:createHash('sha256').update(image).digest('hex'),capture:{capture_id:id,project_id:project,meter_id:meter,customer_id:m.customer_id,meter_revision:m.subscriber_capture_revision,customer_revision:m.customers.subscriber_capture_revision,extension:'png',reading_value:value,reading_date:date+'T16:00:00+03:00',reading_method:'photo',ai_extracted_value:value,ai_confidence:98,ai_model:'isolated-fixture',detected_serial:'SEC6SERIAL'}}});
  expect(r.status(),'governed capture').toBe(200);
  const receipt=await r.json();expect(receipt).toMatchObject({status:'accepted',capture_id:id,project_id:project,meter_id:meter});
  const [reading]=await get(manager,'meter_readings?id=eq.'+receipt.reading_id+'&select=id,reading_value,consumption,quality_review_status');
  expect(Number(reading.reading_value)).toBe(value);expect(reading.quality_review_status).toBe('not_required');
  const invoices=await get(manager,'invoices?source_reading_id=eq.'+reading.id+'&select=id,balance,grand_total');
  expect(invoices).toHaveLength(1);return {reading,invoice:invoices[0]};
 }
 async function selectPeriod(target:Page,d:string){
  await target.getByLabel('بداية الفترة').fill(d);
  await target.getByLabel('نهاية الفترة').fill(d);
 }
 async function closeUi(d:string){
  await selectPeriod(page,d);
  const button=page.getByRole('button',{name:'إقفال الفترة وتثبيت النتيجة'});
  await expect(button).toBeEnabled();await button.click();
  await page.getByRole('button',{name:'تأكيد الإقفال'}).click();
  await expect(page.getByRole('heading',{name:'اللقطة التاريخية المثبتة'})).toBeVisible();
  const result=(await historical(d)).closure;
  expect(result).toMatchObject({period_start:d,period_end:day(d,1),snapshot_version:2});
  return result;
 }
 const firstReading=await capture(first,100,'governed-subscriber.png');
 const order=await rpc(manager,'mizan_create_work_order',{p_project_id:project,p_description:'Synthetic carried work order',p_pump_id:pump});
 await login(page,'manager');
 const frozen1=await closeUi(first);
 expect(frozen1.closing_result.recorded_consumption_m3).toBe(100);
 expect(frozen1.carry_forward.work_orders).toEqual(expect.arrayContaining([expect.objectContaining({source_work_order_id:order.id})]));
 expect(frozen1.carry_forward.receivables).toEqual(expect.arrayContaining([expect.objectContaining({source_invoice_id:firstReading.invoice.id})]));
 expect((await historical(second)).opening).toEqual({previous_closure_id:frozen1.id,period_start:second,state:frozen1.carry_forward});
 // Actual second measurement is made after closure 1, using a historical business date in period 2.
 const secondReading=await capture(second,200,'governed-subscriber-next.png');
 expect(Number(secondReading.reading.consumption)).toBe(100);
 const payment=await rpc(collector,'mizan_record_payment',{p_invoice_id:secondReading.invoice.id,p_amount:10,p_client_payment_id:randomUUID()});
 expect(payment.approval_status).toBe('pending');
 expect((await rpc(manager,'mizan_review_payment',{p_payment_id:payment.id,p_decision:'approved'})).approval_status).toBe('approved');
 // Payment is recorded at actual runner time, not falsely backdated into period 2.
 const expectedCurrent=await rpc(manager,'mizan_operational_report',{p_project_id:project,p_period_start:second,p_period_end:today});
 const frozen2=await closeUi(second);
 expect(frozen2.previous_closure_id).toBe(frozen1.id);
 expect(frozen2.closing_result.recorded_consumption_m3).toBe(100);
 expect(frozen2.closing_result.closure_observed_receivables).toBeCloseTo(expectedCurrent.current_outstanding_amount,2);
 expect(frozen2.carry_forward.work_orders).toEqual(expect.arrayContaining([expect.objectContaining({source_work_order_id:order.id})]));
 expect((await historical(first)).closure).toEqual(frozen1);
 expect((await historical(today)).opening).toEqual({previous_closure_id:frozen2.id,period_start:today,state:frozen2.carry_forward});
 const ctx=await browser.newContext();const centralPage=await ctx.newPage();await login(centralPage,'central');
 for(const [d,frozen] of [[first,frozen1],[second,frozen2]] as const){
  const end=day(d,1), local=await report(manager,d,end);
  const rows=await report(central,d,end,'mizan_central_supervisory_report');
  expect(rows).toHaveLength(1);
  expect(rows[0]).toMatchObject({project_id:project,report_source:'closed',closure_id:frozen.id,operation:local.report_snapshot.operation});
  await selectPeriod(centralPage,d);
  const table=centralPage.getByRole('table');
  await expect(table).toContainText('Closure Water Project');await expect(table).toContainText(frozen.id);await expect(table).toContainText('دورة مغلقة (v2)');
 }
 await ctx.close();
});
