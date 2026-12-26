import { expect, test, type Page, type APIRequestContext } from '@playwright/test';
import { createHash } from 'node:crypto';
import { readFile, writeFile } from 'node:fs/promises';

const root = process.env.MIZAN_CLOSURE_SUPABASE_URL!;
const key = process.env.MIZAN_CLOSURE_SUPABASE_ANON_KEY!;
const project = '00000000-0000-4000-8000-000000007803';
const password = 'Section6IsolatedOnly#2026'; // synthetic fixture only
const scenarios = [
  { name: 'A subscriber pending evidence', actor: 'reader', owner: '00000000-0000-4000-8000-000000007805',
    meter: '00000000-0000-4000-8000-000000007811', image: 'governed-subscriber.png', value: 100,
    db: 'mizan-offline', rows: 'queue', photos: 'blobs', id: 'clientId', table: 'meter_readings', meterCol: 'meter_id' },
  { name: 'B production capture after disconnection', actor: 'operator', owner: '00000000-0000-4000-8000-000000007807',
    meter: '00000000-0000-4000-8000-000000007816', image: 'governed-interruption.png', value: 500,
    db: 'mizan-production-offline', rows: 'captures', photos: 'photos', id: 'client_capture_id', table: 'water_production_readings', meterCol: 'production_meter_id' },
] as const;

async function localQueue(page: Page, s: typeof scenarios[number]) {
  return page.evaluate(async ({db,rows,photos,id}) => {
    const connection = await new Promise<IDBDatabase>((resolve,reject) => {
      const req=indexedDB.open(db);
      req.onsuccess=()=>resolve(req.result); req.onerror=()=>reject(req.error);
      req.onupgradeneeded=()=>req.transaction?.abort();
    });
    try {
      const tx=connection.transaction([rows,photos],'readonly');
      const list=await new Promise<Record<string,unknown>[]>((resolve,reject)=>{
        const req=tx.objectStore(rows).getAll(); req.onsuccess=()=>resolve(req.result); req.onerror=()=>reject(req.error);
      });
      const blobs=await Promise.all(list.map(row=>new Promise<Blob|undefined>((resolve,reject)=>{
        const req=tx.objectStore(photos).get(row[id] as string); req.onsuccess=()=>resolve(req.result);req.onerror=()=>reject(req.error);
      })));
      return await Promise.all(list.map(async (row,index)=>({
        id: row[id], status: row.status, owner: row.ownerUserId ?? row.owner_user_id,
        project: row.projectId ?? row.project_id, meter: row.meterId ?? row.meter_id,
        value: row.current ?? row.reading_value,
        hash: blobs[index] ? Array.from(new Uint8Array(await crypto.subtle.digest('SHA-256', await blobs[index]!.arrayBuffer()))).map(x=>x.toString(16).padStart(2,'0')).join('') : null,
      })));
    } finally { connection.close(); }
  },s);
}
async function headers(request: APIRequestContext,actor:string) {
  const res=await request.post(root+'/auth/v1/token?grant_type=password',{headers:{apikey:key},data:{email:'section6-'+actor+'@test.invalid',password}});
  expect(res.ok(),'synthetic authentication').toBe(true);
  return {apikey:key, Authorization:'Bearer '+(await res.json()).access_token};
}

for (const s of scenarios) {
  test(s.name+' — real UI, IndexedDB, Storage and server receipt',async ({page,context,request})=>{
    expect(['127.0.0.1','localhost','[::1]']).toContain(new URL(root).hostname);
    expect(key).toBeTruthy();
    const h=await headers(request,'manager');
    const getRows=async()=>{
      const res=await request.get(root+'/rest/v1/'+s.table+'?project_id=eq.'+project+'&'+s.meterCol+'=eq.'+s.meter+'&select=id,reading_value,image_url',{headers:h});
      expect(res.ok(),'isolated authoritative read').toBe(true); return await res.json();
    };
    expect(await getRows()).toEqual([]);
    await page.goto('/');
    await page.locator('input[type=email]').fill('section6-'+s.actor+'@test.invalid');
    await page.locator('input[type=password]').fill(password);
    await page.getByRole('button',{name:'تسجيل الدخول'}).click();
    if(s.actor==='reader'){
      await expect(page.getByRole('heading',{name:'قراءة العدادات',exact:true})).toBeVisible();
      await page.getByPlaceholder(/ابحث باسم المشترك/).fill('Closure customer');
      await page.getByRole('button',{name:/Closure customer/}).click();
    }else{
      await page.getByRole('navigation').getByRole('button',{name:'البنية التحتية',exact:true}).click();
      await page.getByRole('button',{name:'عدادات الإنتاج والضخ',exact:true}).click();
      await expect(page.getByTestId('water-production-readiness')).toHaveAttribute('data-readiness','ready');
    }
    const file='tests/fixtures/'+s.image;
    const expectedHash=createHash('sha256').update(await readFile(file)).digest('hex');
    const input=page.locator('input[type=file]').first();
    const value=page.locator('input[inputmode=decimal]').first();
    const save=page.getByRole('button',{name:s.actor==='reader'?'حفظ القراءة':/بدء دورة التشغيل/});
    // Prove the browser fixture serves the pinned worker and language files, not the SPA HTML fallback.
    for (const asset of ['worker.min.js','eng.traineddata','tesseract-core-lstm.wasm']) {
      const res=await page.request.head('/mizan-ocr/'+asset);
      expect(res.ok(),'pinned browser OCR asset '+asset).toBe(true);
      expect(res.headers()['content-type']??'').not.toContain('text/html');
    }
    // Initialize local OCR while online, then verify the actual pending or offline capture path.
    await input.setInputFiles(file);
    try { await expect(value).toHaveValue(String(s.value),{timeout:30_000}); }
    catch(error) {
      const body=await page.locator('body').innerText();
      if(process.env.RUNNER_TEMP) await writeFile(process.env.RUNNER_TEMP+'/mizan-evidence/offline-warmup-'+s.actor+'.json',JSON.stringify({
        deadline:body.includes('5 ثوان'), serial:body.includes('تعذر إثبات')||body.includes('الرقم التسلسلي لعداد الإنتاج'),
        reading:body.includes('تعذر استخراج قراءة'), imageQuality:body.includes('الصورة غير واضحة')||body.includes('الصورة صغيرة'),
        preview:await page.getByAltText('معاينة صورة العداد').count()>0,
        valuePresent: (await value.inputValue()).length>0,
      }));
      throw error;
    }
    if(s.actor==='operator') await page.getByRole('button',{name:'إعادة الالتقاط'}).click();
    await context.setOffline(true);
    try {
      await expect.poll(()=>page.evaluate(()=>navigator.onLine)).toBe(false);
      if(s.actor==='operator'){
        await input.setInputFiles(file);
        await expect(value).toHaveValue(String(s.value),{timeout:90_000});
      }
      await expect(save).toBeEnabled();
      await save.click();
      await expect.poll(()=>localQueue(page,s),{timeout:30_000}).toMatchObject([{status:'pending',owner:s.owner,project,meter:s.meter,value:s.value,hash:expectedHash}]);
      const [queued]=await localQueue(page,s);
      expect(queued.id).toBeTruthy();
      expect(await getRows()).toEqual([]);
      // Real reconnect; no intercepted or fabricated API response.
      await context.setOffline(false);
      await expect.poll(()=>localQueue(page,s),{timeout:90_000}).toMatchObject([{id:queued.id,status:'synced',owner:s.owner,project,meter:s.meter,value:s.value}]);
      const [committed]=await getRows();
      expect(await getRows()).toHaveLength(1);
      expect(Number(committed.reading_value)).toBe(s.value);
      expect(committed.image_url).toContain(String(queued.id));
      const image=await request.get(root+'/storage/v1/object/authenticated/meter-readings/'+committed.image_url,{headers:h});
      expect(image.ok(),'server-side original evidence read').toBe(true);
      expect(createHash('sha256').update(await image.body()).digest('hex')).toBe(expectedHash);
      // Reconnect again with the same durable capture; no duplicate remote record.
      await context.setOffline(true);
      await expect.poll(()=>page.evaluate(()=>navigator.onLine)).toBe(false);
      await context.setOffline(false);
      await expect.poll(()=>page.evaluate(()=>navigator.onLine)).toBe(true);
      await expect.poll(()=>localQueue(page,s)).toMatchObject([{id:queued.id,status:'synced'}]);
      expect(await getRows()).toEqual([committed]);
    }finally{await context.setOffline(false);}
  });
}

// New case only: lose the acknowledgement AFTER a real server commit.
// The first response is deliberately withheld from the browser; no server response is fabricated.
for (const s of scenarios) {
  test('lost acknowledgement '+s.actor+' — reload and retry the same capture',async ({page,context,request})=>{
    expect(['127.0.0.1','localhost','[::1]']).toContain(new URL(root).hostname);
    const h=await headers(request,'manager');
    const getRows=async()=>{
      const res=await request.get(root+'/rest/v1/'+s.table+'?project_id=eq.'+project+'&'+s.meterCol+'=eq.'+s.meter+'&select=id,reading_value,image_url',{headers:h});
      expect(res.ok()).toBe(true); return await res.json();
    };
    expect(await getRows()).toEqual([]);
    async function openCapture(p:Page){
      if(s.actor==='reader'){
        await expect(p.getByRole('heading',{name:'قراءة العدادات',exact:true})).toBeVisible();
      }else{
        await p.getByRole('navigation').getByRole('button',{name:'البنية التحتية',exact:true}).click();
        await p.getByRole('button',{name:'عدادات الإنتاج والضخ',exact:true}).click();
        await expect(p.getByTestId('water-production-readiness')).toHaveAttribute('data-readiness','ready');
      }
    }
    await page.goto('/');
    await page.locator('input[type=email]').fill('section6-'+s.actor+'@test.invalid');
    await page.locator('input[type=password]').fill(password);
    await page.getByRole('button',{name:'تسجيل الدخول'}).click();
    await openCapture(page);
    if(s.actor==='reader'){
      await page.getByPlaceholder(/ابحث باسم المشترك/).fill('Closure customer');
      await page.getByRole('button',{name:/Closure customer/}).click();
    }
    const file='tests/fixtures/'+s.image;
    const hash=createHash('sha256').update(await readFile(file)).digest('hex');
    await page.locator('input[type=file]').first().setInputFiles(file);
    await expect(page.locator('input[inputmode=decimal]').first()).toHaveValue(String(s.value),{timeout:30_000});
    let forwarded=0, firstAccepted=false,firstId: string|undefined, repeatId: string|undefined;
    const exactEndpoint=root+'/functions/v1/mizan-subscriber-capture';
    await context.route(exactEndpoint,async route=>{
      if(route.request().method()!=='POST'){await route.continue();return;}
      const body=route.request().postDataJSON();
      forwarded++;
      if(forwarded===1){
        firstId=body.capture?.capture_id;
        const actual=await route.fetch({maxRedirects:0});
        const receipt=await actual.json().catch(()=>null);
        firstAccepted=actual.ok()&&receipt?.capture_id===firstId;
        await route.abort('failed');
        return;
      }
      repeatId=body.capture?.capture_id;
      await route.continue();
    });
    await page.getByRole('button',{name:s.actor==='reader'?'حفظ القراءة':/بدء دورة التشغيل/}).click();
    await expect.poll(()=>firstAccepted,{timeout:60_000}).toBe(true);
    await expect.poll(()=>localQueue(page,s),{timeout:30_000}).toMatchObject([{
      id:firstId,status:s.actor==='reader'?'failed':'unresolved',owner:s.owner,project,meter:s.meter,value:s.value,hash,
    }]);
    const [committed]=await getRows();
    expect(await getRows()).toHaveLength(1);
    expect(committed.image_url).toContain(firstId!);
    expect(Number(committed.reading_value)).toBe(s.value);
    // Preserve committed row identity and capture ID across a fresh document in the same authenticated context.
    let beforeRelated:unknown[]=[];
    let relatedPath:string;
    if(s.actor==='reader'){
      relatedPath='invoices?source_reading_id=eq.'+committed.id+'&select=id,source_reading_id';
    }else{
      relatedPath='pump_operation_cycles?project_id=eq.'+project+'&select=id,status';
    }
    const getRelated=async()=>{
      const res=await request.get(root+'/rest/v1/'+relatedPath,{headers:h});
      expect(res.ok()).toBe(true);return await res.json();
    };
    beforeRelated=await getRelated();
    expect(beforeRelated.length).toBeLessThanOrEqual(1);
    await page.close();
    const reopened=await context.newPage();
    await reopened.goto('/');
    await openCapture(reopened);
    const retry=reopened.getByRole('button',{name:s.actor==='reader'?'إعادة محاولة المزامنة':'إعادة محاولة مزامنة قراءات الإنتاج'});
    // A subscriber retry may already have occurred automatically on mounting; production unresolved requires explicit retry.
    if((await localQueue(reopened,s))[0]?.status!=='synced'){
      await expect(retry).toBeEnabled({timeout:30_000});
      await retry.click();
    }
    await expect.poll(()=>localQueue(reopened,s),{timeout:90_000}).toMatchObject([{id:firstId,status:'synced',owner:s.owner,project,meter:s.meter,value:s.value}]);
    expect(forwarded).toBeGreaterThanOrEqual(2);
    expect(repeatId).toBe(firstId);
    expect(await getRows()).toEqual([committed]);
    expect(await getRelated()).toEqual(beforeRelated);
    const image=await request.get(root+'/storage/v1/object/authenticated/meter-readings/'+committed.image_url,{headers:h});
    expect(image.ok()).toBe(true);
    expect(createHash('sha256').update(await image.body()).digest('hex')).toBe(hash);
  });
}
